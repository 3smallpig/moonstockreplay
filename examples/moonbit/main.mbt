///|
fn run_example() -> Unit raise @stock.ReplayError {
  let scenario : @stock.Scenario = {
    id: "spares",
    initial_stock: 3L,
    demand: [2L, 3L, 0L, 4L, 1L, 2L],
    lead_times: [2, 2, 2, 2, 2, 2],
  }
  let candidate : @stock.Candidate = {
    id: "C",
    policy: @stock.Policy::Threshold(1L, 5L),
  }
  let rates : @stock.Rates = { holding: 1L, order: 2L, shortage: 2L, }
  let result = @stock.replay(
    scenario,
    candidate,
    @stock.Shortage::Backorder,
    rates,
  )
  println(
    "immediate=\{result.totals.immediate}/\{result.totals.demand} backfilled=\{result.totals.backfilled} owed=\{result.terminal.owed} cost=\{result.totals.cost.total}",
  )
}

///|
fn main {
  run_example() catch {
    error => abort("\{error.path()}: \{error.message()}")
  }
}
