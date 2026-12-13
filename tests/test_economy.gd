extends GutTest
## Profit, margin, break-even, tax, interest, grandma's debt, loans, restructuring.

var bal: Dictionary


func before_all() -> void:
	bal = DataDB.load_all()["balance"]


func test_profit_is_revenue_minus_costs() -> void:
	assert_eq(Economy.profit(1500000, 900000), 600000)
	assert_eq(Economy.profit(500000, 800000), -300000)


func test_margin() -> void:
	assert_almost_eq(Economy.margin(20000, 8000), 0.6, 0.0001)
	assert_eq(Economy.margin(0, 8000), 0.0)


func test_breakeven_units() -> void:
	assert_eq(Economy.breakeven_units(350000, 20000, 8000), 30)  # 350000 / 12000 = 29.2 -> 30
	assert_eq(Economy.breakeven_units(100000, 8000, 8000), -1)


func test_tax_flat_and_percent() -> void:
	assert_eq(Economy.tax(3000000, false, 100000, 0.045), 100000)
	assert_eq(Economy.tax(3000000, true, 100000, 0.045), 135000)


func test_simple_interest() -> void:
	assert_eq(Economy.simple_interest_total(10000000, 0.01, 7), 10700000)


func test_compound_interest() -> void:
	assert_eq(Economy.compound_interest_total(10000000, 0.008, 7), roundi(10000000 * pow(1.008, 7)))
	assert_gt(Economy.compound_interest_total(10000000, 0.008, 28), Economy.simple_interest_total(10000000, 0.008, 28))


func test_clamp_price_step_and_bounds() -> void:
	assert_eq(Economy.clamp_price(20400, bal), 20000)
	assert_eq(Economy.clamp_price(1000, bal), 5000)
	assert_eq(Economy.clamp_price(150000, bal), 100000)


func test_grandma_debt_interest_is_daily_on_balance() -> void:
	assert_eq(Bank.daily_debt_interest(20000000, 0.001), 20000)
	var debt := 20000000
	for i in 3:
		debt += Bank.daily_debt_interest(debt, 0.001)
	assert_eq(debt, 20060060)


func test_loan_simple_vs_compound_accrual() -> void:
	var packages: Dictionary = bal["bank"]["packages"]
	var a := {"pkg": "A", "principal": 1000000, "balance": 1000000}
	var b := {"pkg": "B", "principal": 1000000, "balance": 1000000}
	for i in 2:
		Bank.accrue_loan(a, packages)
		Bank.accrue_loan(b, packages)
	assert_eq(int(a["balance"]), 1020000)
	assert_eq(int(b["balance"]), 1000000 + 8000 + 8064)


func test_loan_comparison_table_has_7_14_28() -> void:
	var t := Bank.comparison_table(5000000, bal)
	assert_eq(int(t["A"][7]), 5350000)
	assert_true(t["B"].has(28))


func test_can_borrow_limit_and_package_c() -> void:
	assert_true(Bank.can_borrow("A", 10000000, [], bal, false, 0))
	assert_false(Bank.can_borrow("A", 10000001, [], bal, false, 0))
	assert_false(Bank.can_borrow("A", 6000000, [{"principal": 5000000}], bal, false, 0))
	assert_false(Bank.can_borrow("C", 1000000, [], bal, false, 100), "C needs the support policy")
	assert_false(Bank.can_borrow("C", 1000000, [], bal, true, 40), "C needs planQuality >= 60")
	assert_true(Bank.can_borrow("C", 1000000, [], bal, true, 60))


func test_settle_final_paid() -> void:
	var r := Bank.settle_final(21000000, 20500000, false, 30.0, bal)
	assert_eq(r["status"], "paid")
	assert_eq(int(r["paid"]), 20500000)


func test_restructure_needs_q7_60pct_and_vitality() -> void:
	assert_eq(Bank.settle_final(13000000, 20000000, true, 50.0, bal)["status"], "restructured")
	assert_eq(Bank.settle_final(13000000, 20000000, false, 50.0, bal)["status"], "failed", "no Q7")
	assert_eq(Bank.settle_final(11000000, 20000000, true, 50.0, bal)["status"], "failed", "paid < 60%")
	assert_eq(Bank.settle_final(13000000, 20000000, true, 40.0, bal)["status"], "failed", "vitality < 45")
