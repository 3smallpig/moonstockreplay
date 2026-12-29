///|
fn Cost::zero() -> Cost {
  { holding: 0L, ordering: 0L, shortage: 0L, total: 0L, }
}

///|
fn Cost::compute(
  rates : Rates,
  stock : Int64,
  order_quantity : Int64,
  shortage_units : Int64,
  path : String,
) -> Cost raise ReplayError {
  let holding = checked_mul(rates.holding, stock, path + ".holding")
  let ordering = if order_quantity == 0L { 0L } else { rates.order }
  let shortage = checked_mul(rates.shortage, shortage_units, path + ".shortage")
  let subtotal = checked_add(holding, ordering, path + ".total")
  let total = checked_add(subtotal, shortage, path + ".total")
  { holding, ordering, shortage, total, }
}

///|
fn Cost::add(
  self : Cost,
  other : Cost,
  path : String,
) -> Cost raise ReplayError {
  let holding = checked_add(self.holding, other.holding, path + ".holding")
  let ordering = checked_add(self.ordering, other.ordering, path + ".ordering")
  let shortage = checked_add(self.shortage, other.shortage, path + ".shortage")
  let total = checked_add(self.total, other.total, path + ".total")
  { holding, ordering, shortage, total, }
}

///|
fn Totals::zero() -> Totals {
  {
    demand: 0L,
    immediate: 0L,
    backfilled: 0L,
    lost: 0L,
    ordered: 0L,
    received: 0L,
    order_count: 0L,
    stock_periods: 0L,
    owed_periods: 0L,
    cost: Cost::zero(),
  }
}

///|
fn Period::contribution(self : Period) -> Totals {
  {
    demand: self.demand,
    immediate: self.immediate,
    backfilled: self.backfilled,
    lost: self.lost,
    ordered: self.order_quantity(),
    received: self.arrivals,
    order_count: if self.purchase is Some(_) {
      1L
    } else {
      0L
    },
    stock_periods: self.stock,
    owed_periods: self.owed,
    cost: self.cost,
  }
}

///|
fn Totals::add(
  self : Totals,
  other : Totals,
  path : String,
) -> Totals raise ReplayError {
  {
    demand: checked_add(self.demand, other.demand, path + ".demand"),
    immediate: checked_add(self.immediate, other.immediate, path + ".immediate"),
    backfilled: checked_add(
      self.backfilled,
      other.backfilled,
      path + ".backfilled",
    ),
    lost: checked_add(self.lost, other.lost, path + ".lost"),
    ordered: checked_add(self.ordered, other.ordered, path + ".ordered"),
    received: checked_add(self.received, other.received, path + ".received"),
    order_count: checked_add(
      self.order_count,
      other.order_count,
      path + ".order_count",
    ),
    stock_periods: checked_add(
      self.stock_periods,
      other.stock_periods,
      path + ".stock_periods",
    ),
    owed_periods: checked_add(
      self.owed_periods,
      other.owed_periods,
      path + ".owed_periods",
    ),
    cost: self.cost.add(other.cost, path + ".cost"),
  }
}
