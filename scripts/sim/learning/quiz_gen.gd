class_name QuizGen
extends RefCounted
## End-of-day multiple choice questions built from the day's real numbers (GDD 16.2).
## Question: {template, prompt: {vi, en}, choices: Array[int|float], correct: int, unit}

const TEMPLATES: Array[String] = ["profit", "breakeven", "margin", "compound", "ci", "tax", "vitality_shop"]


## ctx keys: revenue, costs, fixed_costs, price, unit_cost, debt, rate, days, n, mean, sd, shop_weight, shop_norm
static func generate(r: RandomNumberGenerator, ctx: Dictionary, template: String = "") -> Dictionary:
	if template == "":
		template = TEMPLATES[r.randi_range(0, TEMPLATES.size() - 1)]
	var correct: float
	var wrongs: Array[float] = []
	var prompt := {}
	var unit := ""
	match template:
		"profit":
			var rev := int(ctx.get("revenue", 1500000))
			var cost := int(ctx.get("costs", 900000))
			correct = rev - cost
			wrongs = [float(rev), float(rev + cost), float(cost - rev) if cost != rev else float(cost)]
			prompt = {"vi": "Hôm nay doanh thu %d, tổng chi phí %d. Lợi nhuận là bao nhiêu?" % [rev, cost],
				"en": "Today's revenue was %d and total costs %d. What is the profit?" % [rev, cost]}
			unit = "money"
		"breakeven":
			var fixed := int(ctx.get("fixed_costs", 300000))
			var price := int(ctx.get("price", 20000))
			var uc := int(ctx.get("unit_cost", 8000))
			correct = Economy.breakeven_units(fixed, price, uc)
			wrongs = [float(ceili(float(fixed) / price)), float(ceili(float(fixed) / maxi(1, uc))), correct * 2.0]
			prompt = {"vi": "Chi phí cố định/ngày %d, giá bán %d, giá vốn %d. Cần bán bao nhiêu ly để hòa vốn?" % [fixed, price, uc],
				"en": "Fixed costs %d/day, price %d, unit cost %d. How many cups to break even?" % [fixed, price, uc]}
			unit = "count"
		"margin":
			var price2 := int(ctx.get("price", 20000))
			var uc2 := int(ctx.get("unit_cost", 8000))
			correct = roundf(Economy.margin(price2, uc2) * 100.0)
			wrongs = [roundf(float(price2 - uc2) / uc2 * 100.0), roundf(float(uc2) / price2 * 100.0), correct + 10.0]
			prompt = {"vi": "Giá bán %d, giá vốn %d. Biên lợi nhuận là bao nhiêu %%?" % [price2, uc2],
				"en": "Price %d, unit cost %d. What is the profit margin in %%?" % [price2, uc2]}
			unit = "percent"
		"compound":
			var debt := int(ctx.get("debt", 10000000))
			var rate := float(ctx.get("rate", 0.008))
			var days := int(ctx.get("days", 7))
			correct = Economy.compound_interest_total(debt, rate, days)
			wrongs = [float(Economy.simple_interest_total(debt, rate, days)), float(debt), float(roundi(debt * (1.0 + rate)))]
			prompt = {"vi": "Vay %d, lãi kép %.1f%%/ngày. Sau %d ngày phải trả bao nhiêu?" % [debt, rate * 100.0, days],
				"en": "Borrow %d at %.1f%%/day compound. How much is owed after %d days?" % [debt, rate * 100.0, days]}
			unit = "money"
		"ci":
			var n := int(ctx.get("n", 25))
			var sd := float(ctx.get("sd", 5000.0))
			correct = roundf(Research.confidence_half_width(sd, n))
			wrongs = [roundf(1.96 * sd), roundf(1.96 * sd / n), roundf(sd / sqrt(float(n)))]
			prompt = {"vi": "Khảo sát %d người, độ lệch chuẩn %.0f. Nửa khoảng tin cậy 95%% là bao nhiêu?" % [n, sd],
				"en": "Survey of %d people, standard deviation %.0f. What is the 95%% confidence half-width?" % [n, sd]}
			unit = "number"
		"tax":
			var rev2 := int(ctx.get("revenue", 1500000))
			correct = roundf(rev2 * 0.045)
			wrongs = [roundf(rev2 * 0.45), 100000.0, roundf(rev2 * 0.0045)]
			prompt = {"vi": "Doanh thu hôm nay %d. Thuế 4,5%% doanh thu là bao nhiêu?" % rev2,
				"en": "Revenue today is %d. What is a 4.5%% revenue tax?" % rev2}
			unit = "money"
		_:
			var w := float(ctx.get("shop_weight", 0.35))
			var norm := float(ctx.get("shop_norm", 16))
			correct = roundf(w * 100.0 / norm * 10.0) / 10.0
			wrongs = [roundf(w * 100.0 / 12.0 * 10.0) / 10.0 + 0.3, roundf(w * 10.0) / 10.0, roundf(100.0 / norm * 10.0) / 10.0]
			prompt = {"vi": "Nếu 1 tiệm đóng cửa, Sức sống thị trấn giảm bao nhiêu điểm?",
				"en": "If one shop closes, how many points does Town Vitality drop?"}
			unit = "number"
			template = "vitality_shop"
	var choices: Array[float] = [correct]
	var bump := 1.0
	for wv in wrongs:
		var v := wv
		while choices.has(v):
			v += maxf(1.0, absf(correct) * 0.1) * bump
			bump += 1.0
		choices.append(v)
	while choices.size() < 4:
		var v2 := correct + maxf(1.0, absf(correct) * 0.15) * bump
		bump += 1.0
		if not choices.has(v2):
			choices.append(v2)
	# shuffle
	for i in range(choices.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp := choices[i]
		choices[i] = choices[j]
		choices[j] = tmp
	return {"template": template, "prompt": prompt, "choices": choices, "correct": choices.find(correct), "unit": unit}
