///|
const MAX_I64 : Int64 = 9223372036854775807L

///|
// Operands at these two boundaries are nonnegative by construction. Guard
// before evaluating the expression, including on JS and non-trapping Wasm.
fn checked_add(a : Int64, b : Int64, path : String) -> Int64 raise ReplayError {
  guard a <= MAX_I64 - b else { raise Overflow(path) }
  a + b
}

///|
fn checked_mul(a : Int64, b : Int64, path : String) -> Int64 raise ReplayError {
  guard a == 0L || b <= MAX_I64 / a else { raise Overflow(path) }
  a * b
}

///|
// All three entries are nonnegative. Subtract first so an intermediate
// gross sum cannot overflow when the exact net value is representable.
fn net_position(
  stock : Int64,
  transit : Int64,
  owed : Int64,
  path : String,
) -> Int64 raise ReplayError {
  if stock >= owed {
    checked_add(stock - owed, transit, path)
  } else {
    transit - (owed - stock)
  }
}

///|
/// Compare nonnegative fractions without multiplying potentially large
/// numerators/denominators. Each reciprocal reverses the ordering.
fn compare_fraction(a : Int64, b : Int64, c : Int64, d : Int64) -> Int32 {
  let mut n1 = a
  let mut d1 = b
  let mut n2 = c
  let mut d2 = d
  let mut sign = 1
  while true {
    let q1 = n1 / d1
    let q2 = n2 / d2
    if q1 < q2 {
      return -sign
    }
    if q1 > q2 {
      return sign
    }
    let r1 = n1 % d1
    let r2 = n2 % d2
    if r1 == 0L {
      return if r2 == 0L { 0 } else { -sign }
    }
    if r2 == 0L {
      return sign
    }
    n1 = d1
    d1 = r1
    n2 = d2
    d2 = r2
    sign = -sign
  }
  0
}
