class_name Economy
extends RefCounted
## Pure business formulas (GDD 9, 16.2).


static func profit(revenue: int, costs: int) -> int:
	return revenue - costs


## Margin as a fraction of price: (price - cost) / price.
static func margin(price: int, unit_cost: int) -> float:
	if price <= 0:
		return 0.0
	return float(price - unit_cost) / float(price)


## Units needed to cover fixed costs; -1 if each unit loses money.
static func breakeven_units(fixed_costs: int, price: int, unit_cost: int) -> int:
	var contrib := price - unit_cost
	if contrib <= 0:
		return -1
	return ceili(float(fixed_costs) / float(contrib))


static func simple_interest_total(principal: int, daily_rate: float, days: int) -> int:
	return roundi(principal * (1.0 + daily_rate * days))


static func compound_interest_total(principal: int, daily_rate: float, days: int) -> int:
	return roundi(principal * pow(1.0 + daily_rate, days))


static func tax(revenue: int, percent_mode: bool, flat: int, rate: float) -> int:
	if percent_mode:
		return roundi(revenue * rate)
	return flat


static func clamp_price(price: int, bal: Dictionary) -> int:
	var c: Dictionary = bal["costs"]
	var step := int(c["price_step"])
	var p := roundi(float(price) / step) * step
	return clampi(p, int(c["price_min"]), int(c["price_max"]))
