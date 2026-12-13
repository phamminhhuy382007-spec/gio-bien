class_name ChoiceModel
extends RefCounted
## Logit shop choice (GDD 7.3).


## shop: {menu: Array, prices: Dictionary, quality: float, reputation: Dictionary,
##        distance: float, promo: float, loyalty: float, modifiers: float}
static func utility(shop: Dictionary, segment: Dictionary, demand: Dictionary) -> float:
	var likes: Array = segment["likes"]
	var menu: Array = shop["menu"]
	var prices: Dictionary = shop["prices"]
	var liked_on_menu: Array = []
	for p: String in likes:
		if menu.has(p):
			liked_on_menu.append(p)
	var menu_fit := float(liked_on_menu.size()) / maxf(1.0, likes.size())
	var price_items: Array = liked_on_menu if not liked_on_menu.is_empty() else menu
	var avg_price := 0.0
	for p: String in price_items:
		avg_price += float(prices.get(p, 0))
	avg_price /= maxf(1.0, price_items.size())
	var budget: Array = segment["budget"]
	var budget_mid := (float(budget[0]) + float(budget[1])) / 2.0
	var rep: Dictionary = shop["reputation"]
	var u := float(demand["w_menu_fit"]) * menu_fit \
		+ float(demand["w_quality"]) * float(shop["quality"]) \
		+ float(rep.get(segment["id"], 0.0)) / 100.0 \
		- float(segment["sensitivity"]) * avg_price / budget_mid \
		- float(demand["w_distance"]) * float(shop["distance"]) \
		+ float(shop.get("promo", 0.0)) + float(shop.get("loyalty", 0.0)) + float(shop.get("modifiers", 0.0))
	return u


## Returns probabilities for each shop followed by the "none" option (U = 0). Sums to 1.
static func probabilities(utilities: Array) -> Array[float]:
	var exps: Array[float] = []
	var denom := 1.0
	for u: float in utilities:
		var e := exp(u)
		exps.append(e)
		denom += e
	var out: Array[float] = []
	for e in exps:
		out.append(e / denom)
	out.append(1.0 / denom)
	return out


static func is_peak(segment: Dictionary, hour: int) -> bool:
	for pk: Array in segment["peaks"]:
		if hour >= int(pk[0]) and hour < int(pk[1]):
			return true
	return false


static func need_prob(segment: Dictionary, hour: int, demand: Dictionary) -> float:
	var p := float(demand["need_prob"])
	if is_peak(segment, hour):
		p *= float(demand["peak_mult"])
	return p
