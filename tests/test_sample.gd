extends GutTest


func test_sample_passes() -> void:
	assert_eq(1 + 1, 2)


func test_money_format() -> void:
	assert_eq(Texts.money(25000, "vi"), "25.000đ")
	assert_eq(Texts.money(25000, "en"), "25,000 VND")
	assert_eq(Texts.money(-1500000, "vi"), "-1.500.000đ")
