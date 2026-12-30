///|
test "every truncated horizon reconciles with the full ledger and its unclosed orders" {
  let scenario : Scenario = {
    id: "crossings",
    initial_stock: 1L,
    demand: [6L, 7L, 1L, 0L, 3L, 4L, 2L, 9L],
    lead_times: [3, 2, 6, 1, 8, 1, 1, 4],
  }
  let rates = example_study().rates
  let policies : Array[Policy] = [
    Threshold(1L, 5L),
    FixedLot(3L, 2L),
    Periodic(2, 7L),
  ]
  let modes : Array[Shortage] = [LostSales, Backorder]
  for policy in policies {
    let candidate : Candidate = { id: "p", policy, }
    for mode in modes {
      let full = replay(scenario, candidate, mode, rates)
      for end in 1..<=scenario.demand.length() {
        let prefix = replay(
          {
            ..scenario,
            demand: Array::makei(end, i => scenario.demand[i]),
            lead_times: Array::makei(end, i => scenario.lead_times[i]),
          },
          candidate,
          mode,
          rates,
        )
        let pending = []
        let open_requests = []
        let shipped = full.backfills.filter(item => item.shipped <= end)
        assert_eq(prefix.backfills, shipped)
        for i in 0..<end {
          let period = full.periods[i]
          assert_eq(prefix.periods[i], period)
          if period.purchase is Some(order) && order.due > end {
            pending.push(order)
          }
          let mut remaining = period.demand - period.immediate - period.lost
          for shipment in shipped {
            if shipment.requested == period.number {
              remaining -= shipment.quantity
            }
          }
          assert_true(remaining >= 0L)
          if remaining > 0L {
            open_requests.push(OpenRequest::{
              requested: period.number,
              quantity: remaining,
            })
          }
        }
        assert_eq(prefix.terminal.pending, pending)
        assert_eq(prefix.terminal.open_requests, open_requests)
        let last = full.periods[end - 1]
        assert_eq(prefix.terminal.stock, last.stock)
        assert_eq(prefix.terminal.transit, last.closing_transit)
        assert_eq(prefix.terminal.owed, last.owed)
      }
    }
  }
}
