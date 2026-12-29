///|
/// Quote an order from the current decision information only. The period is
/// one-based; position includes existing pipeline minus outstanding requests.
pub fn Policy::order_quantity(
  self : Policy,
  period : Int32,
  position : Int64,
) -> Int64 raise ReplayError {
  validate_policy(self, "policy")
  guard period >= 1 else {
    raise Invalid("period", "must be one-based and positive")
  }
  self.decide(period, position, "order_quantity")
}

///|
fn Policy::decide(
  self : Policy,
  period : Int32,
  position : Int64,
  path : String,
) -> Int64 raise ReplayError {
  match self {
    Threshold(trigger, target) if position <= trigger =>
      replenish_to(target, position, path)
    FixedLot(trigger, lot) if position <= trigger => lot
    Periodic(interval, target) if period % interval == 0 && position < target =>
      replenish_to(target, position, path)
    _ => 0L
  }
}

///|
fn replenish_to(
  target : Int64,
  position : Int64,
  path : String,
) -> Int64 raise ReplayError {
  // target is positive on every call. Subtracting MIN directly is unsafe.
  guard position >= target - MAX_I64 else { raise Overflow(path) }
  target - position
}
