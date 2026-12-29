///|
fn min_i64(a : Int64, b : Int64) -> Int64 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// Replay a candidate in isolation. No arrays in the input are edited.
pub fn replay(
  scenario : Scenario,
  candidate : Candidate,
  shortage : Shortage,
  rates : Rates,
) -> Replay raise ReplayError {
  validate_scenario(scenario, "scenario")
  validate_candidate(candidate, "candidate")
  validate_rates(rates)
  run_replay(scenario, candidate, shortage, rates)
}

///|
fn run_replay(
  scenario : Scenario,
  candidate : Candidate,
  shortage : Shortage,
  rates : Rates,
) -> Replay raise ReplayError {
  let pipeline = Pipeline::new()
  let waiting = Waiting::new()
  let periods = []
  let mut stock = scenario.initial_stock
  let mut totals = Totals::zero()
  let horizon = scenario.demand.length()
  for index in 0..<horizon {
    let number = index + 1
    let path = "periods[\{index}]"
    let step = settle_period(
      number,
      scenario.demand[index],
      scenario.lead_times[index],
      stock,
      pipeline,
      waiting,
      candidate.policy,
      shortage,
      rates,
      path,
    )
    totals = totals.add(step.contribution(), path + ".cumulative")
    stock = step.stock
    periods.push(step)
  }
  {
    scenario_id: scenario.id,
    candidate_id: candidate.id,
    periods,
    backfills: waiting.allocations,
    totals,
    terminal: {
      stock,
      owed: waiting.owed,
      transit: pipeline.in_transit,
      pending: pipeline.pending(horizon),
      open_requests: waiting.open_requests(),
    },
  }
}

///|
fn settle_period(
  number : Int32,
  demand : Int64,
  lead : Int32,
  opening_stock : Int64,
  pipeline : Pipeline,
  waiting : Waiting,
  policy : Policy,
  shortage : Shortage,
  rates : Rates,
  path : String,
) -> Period raise ReplayError {
  let opening_owed = waiting.owed
  let opening_transit = pipeline.in_transit
  let arrivals = pipeline.receive(number)
  let available = checked_add(opening_stock, arrivals, path + ".available")
  let backfilled = waiting.fulfill(number, available)
  let after_backfill = available - backfilled
  let immediate = min_i64(demand, after_backfill)
  let stock = after_backfill - immediate
  let unmet = demand - immediate
  let lost = match shortage {
    LostSales => unmet
    Backorder => {
      waiting.enqueue(number, unmet, path + ".owed")
      0L
    }
  }
  let owed = waiting.owed
  let transit_before_order = pipeline.in_transit
  let position = net_position(
    stock,
    transit_before_order,
    owed,
    path + ".position",
  )
  let quantity = policy.decide(number, position, path + ".order_quantity")
  let purchase = if quantity == 0L {
    None
  } else {
    let order : Purchase = { placed: number, due: number + lead, quantity, }
    pipeline.schedule(order, path + ".closing_transit")
    Some(order)
  }
  let shortage_units = match shortage {
    LostSales => lost
    Backorder => owed
  }
  let cost = Cost::compute(
    rates,
    stock,
    quantity,
    shortage_units,
    path + ".cost",
  )
  {
    number,
    opening_stock,
    opening_owed,
    opening_transit,
    demand,
    arrivals,
    backfilled,
    immediate,
    lost,
    stock,
    owed,
    transit_before_order,
    position,
    purchase,
    closing_transit: pipeline.in_transit,
    cost,
  }
}
