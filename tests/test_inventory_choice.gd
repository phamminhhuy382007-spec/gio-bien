extends GutTest
## Inventory and spoilage; logit shop choice.

var db: Dictionary
var demand: Dictionary


func before_all() -> void:
	db = DataDB.load_all()
	demand = db["balance"]["demand"]


func test_inventory_fifo_by_expiry() -> void:
	var inv := {}
	Inventory.add(inv, "x", 5, 10)
	Inventory.add(inv, "x", 3, 4)
	assert_eq(Inventory.count(inv, "x"), 8)
	assert_true(Inventory.take(inv, "x", 4))
	assert_eq(Inventory.count(inv, "x"), 4)
	# the batch expiring on day 4 is used first, so nothing is left to spoil on day 4
	assert_eq(Inventory.expire(inv, 4), {})
	assert_false(Inventory.take(inv, "x", 5))


func test_spoilage_removes_expired_batches() -> void:
	var inv := {}
	Inventory.add(inv, "bread", 10, Inventory.expires_day_for(3, 0))
	Inventory.add(inv, "milk", 6, Inventory.expires_day_for(3, 2))
	var sp := Inventory.expire(inv, 3)
	assert_eq(int(sp["bread"]), 10, "bread spoils the same evening")
	assert_false(sp.has("milk"))
	assert_eq(int(Inventory.expire(inv, 4)["milk"]), 6)


func test_expires_day_for() -> void:
	assert_eq(Inventory.expires_day_for(5, 0), 5)
	assert_eq(Inventory.expires_day_for(5, 1), 5)
	assert_eq(Inventory.expires_day_for(5, 3), 7)


func _shop(price: int, dist: float = 60.0) -> Dictionary:
	return {"menu": ["ca_phe_den", "banh_mi"], "prices": {"ca_phe_den": price, "banh_mi": 18000}, "quality": 0.4,
		"reputation": {"worker": 45.0}, "distance": dist, "promo": 0.0, "loyalty": 0.0, "modifiers": 0.0}


func test_logit_probabilities_sum_to_one() -> void:
	var worker: Dictionary = db["index"]["segments"]["worker"]
	var u := [ChoiceModel.utility(_shop(15000), worker, demand), ChoiceModel.utility(_shop(12000, 140.0), worker, demand), -0.3]
	var p := ChoiceModel.probabilities(u)
	assert_eq(p.size(), 4, "shops + none")
	var total := 0.0
	for x: float in p:
		total += x
	assert_almost_eq(total, 1.0, 0.000001)


func test_logit_higher_price_lowers_probability() -> void:
	var worker: Dictionary = db["index"]["segments"]["worker"]
	var other := ChoiceModel.utility(_shop(15000, 140.0), worker, demand)
	var p_cheap := ChoiceModel.probabilities([ChoiceModel.utility(_shop(15000), worker, demand), other])[0]
	var p_dear := ChoiceModel.probabilities([ChoiceModel.utility(_shop(22000), worker, demand), other])[0]
	assert_lt(p_dear, p_cheap)


func test_logit_distance_lowers_utility() -> void:
	var worker: Dictionary = db["index"]["segments"]["worker"]
	assert_lt(ChoiceModel.utility(_shop(15000, 180.0), worker, demand), ChoiceModel.utility(_shop(15000, 60.0), worker, demand))


func test_utility_matches_gdd_formula() -> void:
	var worker: Dictionary = db["index"]["segments"]["worker"]
	var budget_mid := (12000.0 + 25000.0) / 2.0
	var expected := 1.2 * 1.0 + 0.8 * 0.4 + 0.45 - 1.6 * 16500.0 / budget_mid - 0.007 * 60.0
	assert_almost_eq(ChoiceModel.utility(_shop(15000), worker, demand), expected, 0.0001)


func test_need_probability_doubles_at_peak() -> void:
	var worker: Dictionary = db["index"]["segments"]["worker"]
	assert_almost_eq(ChoiceModel.need_prob(worker, 12, demand), 0.16, 0.0001)
	assert_almost_eq(ChoiceModel.need_prob(worker, 15, demand), 0.08, 0.0001)
