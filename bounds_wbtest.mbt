///|
fn budget_study(periods : Int32, candidates : Int32) -> Study {
  {
    ..example_study(),
    scenarios: [
      {
        id: "budget",
        initial_stock: 0L,
        demand: Array::make(periods, 0L),
        lead_times: Array::make(periods, 1),
      },
    ],
    candidates: Array::makei(candidates, i => {
      id: "c\{i}",
      policy: FixedLot(0L, 1L),
    }),
  }
}

///|
test "work bounds accept exact replay limit and reject its first excess" {
  budget_study(10000, 5).validate()
  let study = { ..budget_study(10000, 5), }
  study.scenarios.push({
    id: "extra",
    initial_stock: 0L,
    demand: [0L],
    lead_times: [1],
  })
  assert_eq(
    capture(() => study.validate()),
    Some(Limit("scenarios", "candidate × period replay budget exceeded")),
  )
}

///|
test "pair work bound applies even below the replay budget" {
  // 32 candidates make 496 pairs: 504 × 496 <= 250000 < 505 × 496.
  budget_study(504, 32).validate()
  assert_eq(
    capture(() => budget_study(505, 32).validate()),
    Some(
      Limit("scenarios", "candidate pair × period comparison budget exceeded"),
    ),
  )
}

///|
test "period count, lead bounds, and scenario IDs are validated" {
  assert_eq(
    capture(() => budget_study(10001, 1).validate()),
    Some(Limit("scenarios[0].demand", "too many periods in one scenario")),
  )
  let study = budget_study(1, 1)
  study.scenarios[0].lead_times[0] = 1000000
  study.validate()
  study.scenarios.push(study.scenarios[0])
  assert_eq(
    capture(() => study.validate()),
    Some(Invalid("scenarios[1].id", "duplicate scenario identifier")),
  )
  study.scenarios[0].lead_times[0] = 1000001
  assert_eq(
    capture(() => study.validate()),
    Some(Invalid("scenarios[0].lead_times[0]", "must be in [1, 1000000]")),
  )
}

///|
test "zero lead time fails at both typed entry points and JSON paths are rooted once" {
  let study = budget_study(1, 1)
  let scenario = study.scenarios[0]
  scenario.lead_times[0] = 0
  assert_true(
    capture(() => compare(study))
    is Some(Invalid("scenarios[0].lead_times[0]", _)),
  )
  let failure = capture(() => {
    replay(scenario, study.candidates[0], study.shortage, study.rates)
  })
  guard failure is Some(error) else { fail("zero lead time was accepted") }
  assert_eq(error.code(), "invalid")
  assert_eq(error.path(), "scenario.lead_times[0]")
  assert_true(
    error_json(error)
    is { "error": { "path": "$.scenario.lead_times[0]", .. }, .. },
  )
  assert_eq(error_json(error), error_json(error.at_root()))
}
