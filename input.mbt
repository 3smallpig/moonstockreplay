///|
/// The unmet-demand mode applies to the entire experiment.
#derive(Debug, Eq)
pub(all) enum Shortage {
  LostSales
  Backorder
}

///|
/// Rates are in integer currency units. The shortage rate is per newly lost
/// unit in LostSales, or per outstanding unit per period in Backorder.
#derive(Debug, Eq)
pub(all) struct Rates {
  holding : Int64
  order : Int64
  shortage : Int64
}

///|
#derive(Debug, Eq)
pub(all) enum Policy {
  Threshold(Int64, Int64)
  FixedLot(Int64, Int64)
  Periodic(Int32, Int64)
}

///|
#derive(Debug, Eq)
pub(all) struct Candidate {
  id : String
  policy : Policy
}

///|
/// Position i in both arrays corresponds to period i+1. An order placed
/// in period t uses lead_times[t-1], irrespective of other orders' schedules.
#derive(Debug, Eq)
pub(all) struct Scenario {
  id : String
  initial_stock : Int64
  demand : Array[Int64]
  lead_times : Array[Int32]
}

///|
/// Bounds are inclusive. A minimum of zero still requires defined service.
#derive(Debug, Eq)
pub(all) struct Constraints {
  min_fill_ppm : Int32?
  max_cost : Int64?
}

///|
pub fn Constraints::none() -> Constraints {
  { min_fill_ppm: None, max_cost: None, }
}

///|
#derive(Debug, Eq)
pub(all) struct Study {
  shortage : Shortage
  rates : Rates
  scenarios : Array[Scenario]
  candidates : Array[Candidate]
  constraints : Constraints
}
