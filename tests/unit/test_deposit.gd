extends GutTest
## Deposits lose productivity with extraction but are never exhausted.


func test_richness_declines_but_never_below_floor() -> void:
	var d := Deposit.new(0, "ore", Vector2(10, 10), 3.0, false)
	var r0 := d.richness()
	assert_almost_eq(r0, 1.0, 0.001)
	d.take(9000.0)
	var r1 := d.richness()
	assert_lt(r1, r0)
	d.take(1.0e9)
	assert_gte(d.richness(), Defs.DEPOSIT_FLOOR)
	assert_gt(d.rate(), 0.0, "never exhausted")


func test_rare_earths_decline_faster() -> void:
	var o := Deposit.new(0, "ore", Vector2(10, 10), 3.0, false)
	var r := Deposit.new(1, "rare", Vector2(20, 10), 3.0, true)
	o.take(1500.0)
	r.take(1500.0)
	assert_lt(r.richness(), o.richness())


func test_hidden_deposit_is_unknown_until_revealed() -> void:
	var r := Deposit.new(1, "rare", Vector2(20, 10), 3.0, true)
	assert_false(r.is_known(0))
	r.known[0] = true
	assert_true(r.is_known(0))
	assert_false(r.is_known(1))
