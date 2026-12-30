///|
test "JSON arithmetic fails the whole study even after a successful candidate" {
  // Candidate 0 has no review in this window. Candidate 1 needs MAX+1
  // to restore its target after a backorder. No partial ranking is valid.
  let json =
    #|{"schema_version":1,"shortage":"backorder",
    #| "rates":{"holding":0,"order":0,"shortage":0},
    #| "scenarios":[{"id":"x","initial_stock":0,"demand":[1],"lead_times":[1]}],
    #| "candidates":[{"id":"z","policy":{"type":"periodic","interval":2,"target":1}},
    #| {"id":"a","policy":{"type":"threshold","trigger":0,"target":"9223372036854775807"}}]}
  assert_eq(
    capture(() => compare_json(json)),
    Some(Overflow("$.candidates[1].scenarios[0].periods[0].order_quantity")),
  )
}

///|
test "cumulative and aggregate overflow are attributed to the exact increment" {
  let s : Scenario = {
    id: "first",
    initial_stock: 0L,
    demand: [MAX_I64],
    lead_times: [1],
  }
  let study : Study = {
    shortage: LostSales,
    rates: { holding: 0L, order: 0L, shortage: 1L, },
    scenarios: [s, { ..s, id: "last", demand: [1L], }],
    candidates: [{ id: "idle", policy: Periodic(3, 1L), }],
    constraints: Constraints::none(),
  }
  let exact = compare({ ..study, scenarios: [s], })
  assert_eq(exact.results[0].totals.cost.total, MAX_I64)
  assert_eq(
    capture(() => compare(study)),
    Some(Overflow("candidates[0].aggregate.scenarios[1].demand")),
  )
  let combined = { ..s, demand: [MAX_I64, 1L], lead_times: [1, 1], }
  assert_eq(
    capture(() => {
      replay(combined, study.candidates[0], study.shortage, study.rates)
    }),
    Some(Overflow("periods[1].cumulative.demand")),
  )
  let high_rate = { ..study.rates, shortage: MAX_I64, }
  let small = { ..combined, demand: [1L, 1L], }
  assert_eq(
    capture(() => replay(small, study.candidates[0], study.shortage, high_rate)),
    Some(Overflow("periods[1].cumulative.cost.shortage")),
  )
}
