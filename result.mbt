///|
/// A purchase order's due period is `placed + lead_times[placed-1]`.
#derive(Debug, Eq)
pub struct Purchase {
  placed : Int32
  due : Int32
  quantity : Int64
}

///|
/// A shipment allocated against a request from a previous period.
#derive(Debug, Eq)
pub struct Backfill {
  requested : Int32
  shipped : Int32
  quantity : Int64
}

///|
/// Requests not yet fulfilled at the end of the horizon, in FIFO order.
#derive(Debug, Eq)
pub struct OpenRequest {
  requested : Int32
  quantity : Int64
}

///|
#derive(Debug, Eq)
pub struct Cost {
  holding : Int64
  ordering : Int64
  shortage : Int64
  total : Int64
}

///|
/// One observable period. Position and transit_before_order are measured
/// after fulfillment and before quoting an order; stock and owed are closing.
#derive(Debug, Eq)
pub struct Period {
  number : Int32
  opening_stock : Int64
  opening_owed : Int64
  opening_transit : Int64
  demand : Int64
  arrivals : Int64
  backfilled : Int64
  immediate : Int64
  lost : Int64
  stock : Int64
  owed : Int64
  transit_before_order : Int64
  position : Int64
  purchase : Purchase?
  closing_transit : Int64
  cost : Cost
}

///|
/// All quantities and cost components are exact signed-64 values.
#derive(Debug, Eq)
pub struct Totals {
  demand : Int64
  immediate : Int64
  backfilled : Int64
  lost : Int64
  ordered : Int64
  received : Int64
  order_count : Int64
  stock_periods : Int64
  owed_periods : Int64
  cost : Cost
}

///|
/// Terminal commitments are not treated as either receipts or fulfillment.
#derive(Debug, Eq)
pub struct Terminal {
  stock : Int64
  owed : Int64
  transit : Int64
  pending : Array[Purchase]
  open_requests : Array[OpenRequest]
}

///|
#derive(Debug, Eq)
pub struct Replay {
  scenario_id : String
  candidate_id : String
  periods : Array[Period]
  backfills : Array[Backfill]
  totals : Totals
  terminal : Terminal
}

///|
/// Unrounded service ratio. A missing ratio means there was no demand.
#derive(Debug, Eq)
pub struct Fill {
  immediate : Int64
  demand : Int64
}

///|
pub fn Totals::fill(self : Totals) -> Fill? {
  if self.demand == 0L {
    None
  } else {
    Some({ immediate: self.immediate, demand: self.demand, })
  }
}

///|
/// Returns -1, 0, or 1 in increasing order of immediate fill rate.
pub fn Fill::compare(self : Fill, other : Fill) -> Int32 {
  compare_fraction(self.immediate, self.demand, other.immediate, other.demand)
}

///|
pub fn Period::order_quantity(self : Period) -> Int64 {
  match self.purchase {
    None => 0L
    Some(order) => order.quantity
  }
}
