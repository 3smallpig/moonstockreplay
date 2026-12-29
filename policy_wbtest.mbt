///|
fn[T] capture(action : () -> T raise ReplayError) -> ReplayError? {
  try {
    ignore(action())
    None
  } catch {
    error => Some(error)
  }
}

///|
test "threshold and fixed-lot rules trigger inclusively and only quote one lot" {
  inspect(Policy::Threshold(2L, 5L).order_quantity(1, 2L), content="3")
  inspect(Policy::Threshold(2L, 5L).order_quantity(1, 3L), content="0")
  inspect(Policy::FixedLot(2L, 5L).order_quantity(1, -8L), content="5")
  inspect(Policy::FixedLot(2L, 5L).order_quantity(1, 2L), content="5")
}

///|
test "periodic review is one-based and does not order at its target" {
  inspect(Policy::Periodic(2, 5L).order_quantity(1, -3L), content="0")
  inspect(Policy::Periodic(2, 5L).order_quantity(2, -3L), content="8")
  inspect(Policy::Periodic(2, 5L).order_quantity(4, 5L), content="0")
}

///|
test "checked integer boundaries and rational comparisons" {
  assert_eq(checked_add(MAX_I64, 0L, "sum"), MAX_I64)
  assert_true(
    capture(() => checked_add(MAX_I64, 1L, "sum")) is Some(Overflow("sum")),
  )
  assert_true(
    capture(() => checked_mul(MAX_I64, 2L, "product"))
    is Some(Overflow("product")),
  )
  assert_eq(net_position(MAX_I64, 1L, 1L, "position"), MAX_I64)
  assert_eq(
    compare_fraction(MAX_I64 - 1L, MAX_I64, MAX_I64 - 2L, MAX_I64 - 1L),
    1,
  )
  assert_eq(compare_fraction(2L, 6L, 1L, 3L), 0)
  assert_true(
    capture(() => {
      Policy::Threshold(0L, 1L).order_quantity(1, -9223372036854775807L - 1L)
    })
    is Some(Overflow("order_quantity")),
  )
}
