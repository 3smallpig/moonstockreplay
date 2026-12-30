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

///|
test "matched decision points for single-node order-up-to and fixed batches" {
  // Independently calculated at IP=-4,0,2,3,7,9. The reorder point is 2;
  // a periodic target applies only at a review, regardless of reorder point.
  let positions = [-4L, 0L, 2L, 3L, 7L, 9L]
  let threshold = Policy::Threshold(2L, 7L)
  let batch = Policy::FixedLot(2L, 3L)
  let periodic = Policy::Periodic(3, 7L)
  let expected_s = [11L, 7L, 5L, 0L, 0L, 0L]
  let expected_q = [3L, 3L, 3L, 0L, 0L, 0L]
  let expected_base = [11L, 7L, 5L, 4L, 0L, 0L]
  for i in 0..<positions.length() {
    let ip = positions[i]
    assert_eq(threshold.order_quantity(1, ip), expected_s[i])
    assert_eq(batch.order_quantity(1, ip), expected_q[i])
    assert_eq(periodic.order_quantity(3, ip), expected_base[i])
    assert_eq(periodic.order_quantity(2, ip), 0L)
  }
}
