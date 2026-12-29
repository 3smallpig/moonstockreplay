///|
fn example_study() -> Study {
  {
    shortage: LostSales,
    rates: { holding: 1L, order: 2L, shortage: 4L, },
    scenarios: [
      {
        id: "store",
        initial_stock: 3L,
        demand: [2L, 3L, 0L, 4L, 1L, 2L],
        lead_times: [2, 2, 2, 2, 2, 2],
      },
    ],
    candidates: [
      { id: "A", policy: Threshold(1L, 5L), },
      { id: "B", policy: Threshold(3L, 7L), },
    ],
    constraints: Constraints::none(),
  }
}

///|
fn assert_ledger(run : Replay, expected : Array[Array[Int64]]) -> Unit raise {
  assert_eq(run.periods.length(), expected.length())
  for i in 0..<expected.length() {
    let p = run.periods[i]
    let actual = [
      p.demand,
      p.arrivals,
      p.backfilled,
      p.immediate,
      p.lost,
      p.owed,
      p.stock,
      p.transit_before_order,
      p.position,
      p.order_quantity(),
      p.cost.total,
    ]
    assert_true(actual == expected[i])
  }
}

///|
test "hand ledger: lost demand, all twelve period rows and costs" {
  let result = compare(example_study())
  let a = result.results[0].replays[0]
  let b = result.results[1].replays[0]
  assert_ledger(a, [
    [2, 0, 0, 2, 0, 0, 1, 0, 1, 4, 3],
    [3, 0, 0, 1, 2, 0, 0, 4, 4, 0, 8],
    [0, 4, 0, 0, 0, 0, 4, 0, 4, 0, 4],
    [4, 0, 0, 4, 0, 0, 0, 0, 0, 5, 2],
    [1, 0, 0, 0, 1, 0, 0, 5, 5, 0, 4],
    [2, 5, 0, 2, 0, 0, 3, 0, 3, 0, 3],
  ])
  assert_ledger(b, [
    [2, 0, 0, 2, 0, 0, 1, 0, 1, 6, 3],
    [3, 0, 0, 1, 2, 0, 0, 6, 6, 0, 8],
    [0, 6, 0, 0, 0, 0, 6, 0, 6, 0, 6],
    [4, 0, 0, 4, 0, 0, 2, 0, 2, 5, 4],
    [1, 0, 0, 1, 0, 0, 1, 5, 6, 0, 1],
    [2, 5, 0, 2, 0, 0, 4, 0, 4, 0, 4],
  ])
  assert_eq(a.totals.immediate, 9L)
  assert_eq(b.totals.immediate, 10L)
  assert_eq(a.totals.stock_periods, 8L)
  assert_eq(b.totals.stock_periods, 14L)
  assert_eq(a.totals.cost.total, 24L)
  assert_eq(b.totals.cost.total, 26L)
  assert_eq(a.totals.order_count, 2L)
  assert_eq(b.totals.order_count, 2L)
}

///|
test "hand ledger: backlog charges accrue on closing balances" {
  let study = example_study()
  let c = replay(study.scenarios[0], study.candidates[0], Backorder, {
    ..study.rates,
    shortage: 2L,
  })
  assert_ledger(c, [
    [2, 0, 0, 2, 0, 0, 1, 0, 1, 4, 3],
    [3, 0, 0, 1, 0, 2, 0, 4, 2, 0, 4],
    [0, 4, 2, 0, 0, 0, 2, 0, 2, 0, 2],
    [4, 0, 0, 2, 0, 2, 0, 0, -2, 7, 6],
    [1, 0, 0, 0, 0, 3, 0, 7, 4, 0, 6],
    [2, 7, 3, 2, 0, 0, 2, 0, 2, 0, 2],
  ])
  assert_eq(c.totals.immediate, 7L)
  assert_eq(c.totals.backfilled, 5L)
  assert_eq(c.totals.owed_periods, 7L)
  assert_eq(c.totals.stock_periods, 5L)
  assert_eq(c.totals.cost.total, 23L)
  assert_eq(c.terminal.owed, 0L)
}

///|
test "same-day receipts coalesce after an order overtakes an earlier purchase" {
  let scenario : Scenario = {
    id: "overlap",
    initial_stock: 0L,
    demand: [2L, 4L, 7L, 2L, 3L],
    lead_times: [4, 1, 2, 10, 1],
  }
  let run = replay(
    scenario,
    { id: "batch", policy: FixedLot(20L, 5L), },
    Backorder,
    { holding: 0L, order: 0L, shortage: 0L, },
  )
  assert_eq(run.periods.map(row => row.arrivals), [0L, 0L, 5L, 0L, 10L])
  assert_eq(run.periods.map(row => row.immediate), [0L, 0L, 0L, 0L, 0L])
  assert_eq(run.backfills, [
    { requested: 1, shipped: 3, quantity: 2L, },
    { requested: 2, shipped: 3, quantity: 3L, },
    { requested: 2, shipped: 5, quantity: 1L, },
    { requested: 3, shipped: 5, quantity: 7L, },
    { requested: 4, shipped: 5, quantity: 2L, },
  ])
  assert_eq(run.terminal.open_requests, [{ requested: 5, quantity: 3L, }])
  assert_eq(run.terminal.pending, [
    { placed: 4, due: 14, quantity: 5L, },
    { placed: 5, due: 6, quantity: 5L, },
  ])
}
