///|
#derive(Debug, Eq)
pub enum ConstraintFailure {
  UndefinedFill
  BelowMinimumFill
  AboveMaximumCost
}

///|
#derive(Debug, Eq)
pub struct CandidateResult {
  id : String
  replays : Array[Replay]
  totals : Totals
  failures : Array[ConstraintFailure]
}

///|
/// First observed difference (left/right aligned with PairEvidence).
#derive(Debug, Eq)
pub struct Change {
  period : Int32
  left : Int64
  right : Int64
}

///|
#derive(Debug, Eq)
pub struct ScenarioEvidence {
  scenario_id : String
  first_order : Change?
  first_immediate : Change?
  cost_delta : Int64
  immediate_delta : Int64
}

///|
#derive(Debug, Eq)
pub struct PairEvidence {
  left_id : String
  right_id : String
  scenarios : Array[ScenarioEvidence]
}

///|
/// Candidate and pair order use ASCII lexicographic candidate ID, independent of input
/// order. Replays and each pair's scenario evidence preserve scenario order.
#derive(Debug, Eq)
pub struct Comparison {
  results : Array[CandidateResult]
  feasible_ids : Array[String]
  frontier_ids : Array[String]
  pairs : Array[PairEvidence]
}

///|
/// Compare candidates on identical inputs. No result is returned if any
/// trajectory or cross-scenario aggregate exceeds checked integer bounds.
pub fn compare(study : Study) -> Comparison raise ReplayError {
  study.validate()
  let results : Array[CandidateResult] = []
  for i in 0..<study.candidates.length() {
    results.push(evaluate_candidate(study, i))
  }
  results.sort_by((a, b) => compare_ascii_ids(a.id, b.id))
  let eligible = results.filter(result => result.failures.is_empty())
  let frontier_ids = frontier(eligible)
  let pairs = []
  for i in 0..<results.length() {
    for j in (i + 1)..<results.length() {
      pairs.push(evidence(results[i], results[j]))
    }
  }
  {
    results,
    feasible_ids: eligible.map(result => result.id),
    frontier_ids,
    pairs,
  }
}

///|
// IDs are validated as ASCII before sorting. String's built-in Compare
// compares length first; the public report instead orders by the first
// differing character and puts a shorter prefix before its extensions.
fn compare_ascii_ids(left : String, right : String) -> Int32 {
  let shared = if left.length() < right.length() {
    left.length()
  } else {
    right.length()
  }
  for i in 0..<shared {
    let a = left[i]
    let b = right[i]
    if a != b {
      return a.compare(b)
    }
  }
  left.length().compare(right.length())
}

///|
fn evaluate_candidate(
  study : Study,
  index : Int32,
) -> CandidateResult raise ReplayError {
  let candidate = study.candidates[index]
  let replays = []
  let path = "candidates[\{index}]"
  let mut totals = Totals::zero()
  for i in 0..<study.scenarios.length() {
    let report = run_replay(
      study.scenarios[i],
      candidate,
      study.shortage,
      study.rates,
    ) catch {
      error => raise error.within("\{path}.scenarios[\{i}]")
    }
    totals = totals.add(report.totals, "\{path}.aggregate.scenarios[\{i}]")
    replays.push(report)
  }
  {
    id: candidate.id,
    replays,
    totals,
    failures: constraint_failures(totals, study.constraints),
  }
}

///|
fn constraint_failures(
  totals : Totals,
  constraints : Constraints,
) -> Array[ConstraintFailure] {
  let failures = []
  if constraints.min_fill_ppm is Some(minimum) {
    match totals.fill() {
      None => failures.push(UndefinedFill)
      Some(fill) =>
        if compare_fraction(
            fill.immediate,
            fill.demand,
            minimum.to_int64(),
            1000000L,
          ) <
          0 {
          failures.push(BelowMinimumFill)
        }
    }
  }
  if constraints.max_cost is Some(maximum) {
    if totals.cost.total > maximum {
      failures.push(AboveMaximumCost)
    }
  }
  failures
}

///|
fn frontier(eligible : Array[CandidateResult]) -> Array[String] {
  let ids = []
  for candidate in eligible {
    let mut dominated = false
    for other in eligible {
      if dominates(other.totals, candidate.totals) {
        dominated = true
        break
      }
    }
    if !dominated {
      ids.push(candidate.id)
    }
  }
  ids
}

///|
fn dominates(left : Totals, right : Totals) -> Bool {
  // All candidates in a validated comparison share the same denominator.
  // If it is zero, the immediate counts are both zero; compare cost only.
  left.cost.total <= right.cost.total &&
  left.immediate >= right.immediate &&
  (left.cost.total < right.cost.total || left.immediate > right.immediate)
}

///|
fn evidence(left : CandidateResult, right : CandidateResult) -> PairEvidence {
  let scenarios = []
  for i in 0..<left.replays.length() {
    scenarios.push(scenario_evidence(left.replays[i], right.replays[i]))
  }
  { left_id: left.id, right_id: right.id, scenarios, }
}

///|
fn scenario_evidence(left : Replay, right : Replay) -> ScenarioEvidence {
  let mut first_order = None
  let mut first_immediate = None
  for i in 0..<left.periods.length() {
    let a = left.periods[i]
    let b = right.periods[i]
    if first_order is None && a.order_quantity() != b.order_quantity() {
      first_order = Some({
        period: a.number,
        left: a.order_quantity(),
        right: b.order_quantity(),
      })
    }
    if first_immediate is None && a.immediate != b.immediate {
      first_immediate = Some({
        period: a.number,
        left: a.immediate,
        right: b.immediate,
      })
    }
    if first_order is Some(_) && first_immediate is Some(_) {
      break
    }
  }
  {
    scenario_id: left.scenario_id,
    first_order,
    first_immediate,
    cost_delta: right.totals.cost.total - left.totals.cost.total,
    immediate_delta: right.totals.immediate - left.totals.immediate,
  }
}
