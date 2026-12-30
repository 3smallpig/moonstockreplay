///|
fn comparison_fixture(constraints : Constraints) -> Study {
  {
    shortage: LostSales,
    rates: { holding: 1L, order: 2L, shortage: 4L, },
    scenarios: [
      { id: "small", initial_stock: 1L, demand: [1L], lead_times: [1], },
      { id: "large", initial_stock: 2L, demand: [9L], lead_times: [3], },
    ],
    candidates: [
      { id: "z", policy: FixedLot(0L, 2L), },
      { id: "b", policy: FixedLot(0L, 1L), },
      { id: "a", policy: FixedLot(0L, 1L), },
      { id: "idle", policy: Periodic(2, 1L), },
    ],
    constraints,
  }
}

///|
test "aggregate service uses summed counts and inclusive constraint thresholds" {
  let study = comparison_fixture({
    min_fill_ppm: Some(300000),
    max_cost: Some(28L),
  })
  let result = compare(study)
  assert_eq(result.feasible_ids, ["idle"])
  assert_eq(result.frontier_ids, ["idle"])
  assert_eq(result.results[0].totals.immediate, 3L)
  assert_eq(result.results[0].totals.demand, 10L)
  assert_eq(result.results[0].failures, [AboveMaximumCost])
  assert_eq(result.results[2].totals.cost.total, 28L)
  let too_strict = compare({
    ..study,
    constraints: { min_fill_ppm: Some(300001), max_cost: Some(27L), },
  })
  assert_eq(too_strict.feasible_ids, [])
  assert_eq(too_strict.results[2].failures, [BelowMinimumFill, AboveMaximumCost])
}

///|
test "equal outcomes retain identifiers; cheaper equal-service option dominates" {
  let study = comparison_fixture(Constraints::none())
  let report = compare(study)
  assert_eq(report.frontier_ids, ["idle"])
  let tied = compare({
    ..study,
    candidates: [study.candidates[2], study.candidates[1]],
  })
  assert_eq(tied.frontier_ids, ["a", "b"])
  assert_eq(tied.pairs[0].scenarios.map(row => row.first_order), [None, None])
  assert_eq(tied.pairs[0].scenarios.map(row => row.first_immediate), [
    None,
    None,
  ])
  let permuted = compare({
    ..study,
    candidates: [
      study.candidates[1],
      study.candidates[3],
      study.candidates[2],
      study.candidates[0],
    ],
  })
  assert_eq(report, permuted)
}

///|
test "better service dominates at equal cost but not at higher cost" {
  let study : Study = {
    shortage: LostSales,
    rates: { holding: 0L, order: 0L, shortage: 0L, },
    scenarios: [
      { id: "late", initial_stock: 0L, demand: [0L, 2L], lead_times: [1, 1], },
    ],
    candidates: [
      { id: "A", policy: FixedLot(0L, 2L), },
      { id: "B", policy: Periodic(3, 1L), },
    ],
    constraints: Constraints::none(),
  }
  let free = compare(study)
  assert_eq(free.results.map(r => r.totals.cost.total), [0L, 0L])
  assert_eq(free.results.map(r => r.totals.immediate), [2L, 0L])
  assert_eq(free.feasible_ids, ["A", "B"])
  assert_eq(free.frontier_ids, ["A"])
  let paid = compare({ ..study, rates: { ..study.rates, order: 1L, }, })
  assert_eq(paid.results.map(r => r.totals.cost.total), [2L, 0L])
  assert_eq(paid.frontier_ids, ["A", "B"])
}

///|
test "zero-demand service is undefined even under a zero lower bound" {
  let study = comparison_fixture(Constraints::none())
  let empty = {
    ..study,
    scenarios: [
      { id: "zero", initial_stock: 0L, demand: [0L], lead_times: [1], },
    ],
  }
  let unconstrained = compare(empty)
  assert_eq(unconstrained.frontier_ids, ["idle"])
  assert_eq(unconstrained.results[0].totals.fill(), None)
  let constrained = compare({
    ..empty,
    constraints: { min_fill_ppm: Some(0), max_cost: None, },
  })
  assert_eq(constrained.feasible_ids, [])
  assert_eq(constrained.frontier_ids, [])
  for candidate in constrained.results {
    assert_eq(candidate.failures, [UndefinedFill])
  }
}

///|
test "ratio comparison preserves differences below double precision" {
  let high : Fill = {
    immediate: 9223372036854775805L,
    demand: 9223372036854775806L,
  }
  let low : Fill = {
    immediate: 9223372036854775804L,
    demand: 9223372036854775805L,
  }
  let half : Fill = {
    immediate: 4611686018427387903L,
    demand: 9223372036854775806L,
  }
  let simple : Fill = { immediate: 1L, demand: 2L, }
  assert_eq(high.compare(low), 1)
  assert_eq(low.compare(high), -1)
  assert_eq(half.compare(simple), 0)
  let scenario : Scenario = {
    id: "huge",
    initial_stock: low.immediate,
    demand: [low.demand],
    lead_times: [1],
  }
  let study = comparison_fixture({
    min_fill_ppm: Some(1000000),
    max_cost: None,
  })
  let strict = compare({ ..study, scenarios: [scenario], })
  assert_eq(strict.feasible_ids, [])
  let next = compare({
    ..study,
    scenarios: [scenario],
    constraints: { min_fill_ppm: Some(999999), max_cost: None, },
  })
  assert_eq(next.feasible_ids, ["a", "b", "idle", "z"])
}

///|
test "candidate and pair order is ASCII lexicographic, with prefix first" {
  let study = comparison_fixture(Constraints::none())
  let expected = ["-", ".", "0", "A", "A-", "A00", "_", "a", "aa", "z"]
  let candidates = ["z", "A00", "aa", "a", "_", "A-", "A", "0", ".", "-"].map(id => {
    id,
    policy: Periodic(2, 1L),
  })
  let report = compare({ ..study, candidates, })
  assert_eq(report.results.map(r => r.id), expected)
  assert_eq(report.feasible_ids, expected)
  assert_eq(report.frontier_ids, expected)
  let mut i = 0
  for left in 0..<expected.length() {
    for right in (left + 1)..<expected.length() {
      assert_eq(report.pairs[i].left_id, expected[left])
      assert_eq(report.pairs[i].right_id, expected[right])
      i += 1
    }
  }
  assert_eq(report.pairs.length(), i)
}
