class_name Bank
extends RefCounted
## Grandma's debt, extra loans, restructuring (GDD 9.4).
## Loan: {pkg, principal, balance, day_taken}


static func daily_debt_interest(debt: int, rate: float) -> int:
	return roundi(debt * rate)


static func accrue_loan(loan: Dictionary, packages: Dictionary) -> int:
	var pkg: Dictionary = packages[loan["pkg"]]
	var rate := float(pkg["rate"])
	var interest: int
	if bool(pkg["compound"]):
		interest = roundi(int(loan["balance"]) * rate)
	else:
		interest = roundi(int(loan["principal"]) * rate)
	loan["balance"] = int(loan["balance"]) + interest
	return interest


static func total_outstanding_principal(loans: Array) -> int:
	var s := 0
	for l: Dictionary in loans:
		s += int(l["principal"])
	return s


## Can the player take `amount` with package pkg?
static func can_borrow(pkg: String, amount: int, loans: Array, bal: Dictionary, support_active: bool, last_plan_quality: int) -> bool:
	var b: Dictionary = bal["bank"]
	var packages: Dictionary = b["packages"]
	if not packages.has(pkg) or amount <= 0:
		return false
	if total_outstanding_principal(loans) + amount > int(b["loan_limit"]):
		return false
	var p: Dictionary = packages[pkg]
	if bool(p.get("needs_support_policy", false)):
		if not support_active or last_plan_quality < int(p.get("min_plan_quality", 0)):
			return false
	return true


## Total to repay after 7/14/28 days for each package (shown on the loan screen).
static func comparison_table(amount: int, bal: Dictionary) -> Dictionary:
	var packages: Dictionary = bal["bank"]["packages"]
	var out := {}
	for k: String in packages.keys():
		var p: Dictionary = packages[k]
		var row := {}
		for d: int in [7, 14, 28]:
			if bool(p["compound"]):
				row[d] = Economy.compound_interest_total(amount, float(p["rate"]), d)
			else:
				row[d] = Economy.simple_interest_total(amount, float(p["rate"]), d)
		out[k] = row
	return out


## Settles grandma's debt at 21:00 on day 28. Returns {status, paid}.
## status: "paid" | "restructured" | "failed"
static func settle_final(cash: int, debt: int, q7_done: bool, vitality: float, bal: Dictionary) -> Dictionary:
	var b: Dictionary = bal["bank"]
	if debt <= 0:
		return {"status": "paid", "paid": 0}
	if cash >= debt:
		return {"status": "paid", "paid": debt}
	var pay := maxi(0, cash)
	if restructure_eligible(pay, debt, q7_done, vitality, bal):
		return {"status": "restructured", "paid": pay}
	return {"status": "failed", "paid": pay}


static func restructure_eligible(pay: int, debt: int, q7_done: bool, vitality: float, bal: Dictionary) -> bool:
	var b: Dictionary = bal["bank"]
	return q7_done and float(pay) >= float(b["restructure_min_paid"]) * debt and vitality >= float(b["restructure_min_vitality"])
