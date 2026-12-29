///|
pub const MAX_PERIODS : Int32 = 10000

///|
pub const MAX_LEAD : Int32 = 1000000

///|
pub const MAX_SCENARIOS : Int32 = 128

///|
pub const MAX_CANDIDATES : Int32 = 32

///|
pub const MAX_REPLAY_CELLS : Int32 = 50000

///|
pub const MAX_PAIR_CELLS : Int32 = 250000

///|
pub const MAX_ID_LENGTH : Int32 = 64

///|
fn nonnegative(n : Int64, path : String) -> Unit raise ReplayError {
  guard n >= 0L else { raise Invalid(path, "must be nonnegative") }
}

///|
fn positive(n : Int64, path : String) -> Unit raise ReplayError {
  guard n > 0L else { raise Invalid(path, "must be positive") }
}

///|
// Restrict identifiers for unambiguous CLI quoting and downstream joins.
fn validate_id(id : String, path : String) -> Unit raise ReplayError {
  guard id.length() > 0 && id.length() <= MAX_ID_LENGTH else {
    raise Invalid(path, "identifier must contain 1 to 64 ASCII characters")
  }
  for ch in id {
    guard (ch >= 'a' && ch <= 'z') ||
      (ch >= 'A' && ch <= 'Z') ||
      (ch >= '0' && ch <= '9') ||
      ch == '_' ||
      ch == '-' ||
      ch == '.' else {
      raise Invalid(
        path, "identifier accepts only ASCII letters, digits, '.', '_' and '-'",
      )
    }
  }
}

///|
fn validate_rates(rates : Rates) -> Unit raise ReplayError {
  nonnegative(rates.holding, "rates.holding")
  nonnegative(rates.order, "rates.order")
  nonnegative(rates.shortage, "rates.shortage")
}

///|
fn validate_policy(policy : Policy, path : String) -> Unit raise ReplayError {
  match policy {
    Threshold(trigger, target) => {
      nonnegative(trigger, path + ".trigger")
      guard target > trigger else {
        raise Invalid(path + ".target", "must be greater than trigger")
      }
    }
    FixedLot(trigger, lot) => {
      nonnegative(trigger, path + ".trigger")
      positive(lot, path + ".lot")
    }
    Periodic(interval, target) => {
      guard interval > 0 else {
        raise Invalid(path + ".interval", "must be positive")
      }
      positive(target, path + ".target")
    }
  }
}

///|
fn validate_candidate(
  candidate : Candidate,
  path : String,
) -> Unit raise ReplayError {
  validate_id(candidate.id, path + ".id")
  validate_policy(candidate.policy, path + ".policy")
}

///|
fn validate_scenario(
  scenario : Scenario,
  path : String,
) -> Unit raise ReplayError {
  validate_id(scenario.id, path + ".id")
  nonnegative(scenario.initial_stock, path + ".initial_stock")
  let length = scenario.demand.length()
  guard length > 0 else {
    raise Invalid(path + ".demand", "at least one period is required")
  }
  guard length <= MAX_PERIODS else {
    raise Limit(path + ".demand", "too many periods in one scenario")
  }
  guard scenario.lead_times.length() == length else {
    raise Invalid(path + ".lead_times", "length must match demand")
  }
  for i in 0..<length {
    nonnegative(scenario.demand[i], "\{path}.demand[\{i}]")
    let lead = scenario.lead_times[i]
    guard lead > 0 && lead <= MAX_LEAD else {
      raise Invalid("\{path}.lead_times[\{i}]", "must be in [1, 1000000]")
    }
  }
}

///|
fn validate_constraints(constraints : Constraints) -> Unit raise ReplayError {
  if constraints.min_fill_ppm is Some(value) {
    guard value >= 0 && value <= 1000000 else {
      raise Invalid("constraints.min_fill_ppm", "must be in [0, 1000000]")
    }
  }
  if constraints.max_cost is Some(value) {
    nonnegative(value, "constraints.max_cost")
  }
}

///|
/// Validate shape, policy parameters, unique IDs and worst-case work before
/// running any policy. Arithmetic validity of a trajectory is checked on replay.
pub fn Study::validate(self : Study) -> Unit raise ReplayError {
  let scenarios = self.scenarios.length()
  let candidates = self.candidates.length()
  guard scenarios > 0 else {
    raise Invalid("scenarios", "at least one scenario is required")
  }
  guard candidates > 0 else {
    raise Invalid("candidates", "at least one candidate is required")
  }
  guard scenarios <= MAX_SCENARIOS else {
    raise Limit("scenarios", "too many scenarios")
  }
  guard candidates <= MAX_CANDIDATES else {
    raise Limit("candidates", "too many candidates")
  }
  validate_rates(self.rates)
  validate_constraints(self.constraints)
  let scenario_ids : Map[String, Unit] = Map([])
  let mut periods = 0
  for i in 0..<scenarios {
    let scenario = self.scenarios[i]
    let path = "scenarios[\{i}]"
    validate_scenario(scenario, path)
    guard !scenario_ids.contains(scenario.id) else {
      raise Invalid(path + ".id", "duplicate scenario identifier")
    }
    scenario_ids[scenario.id] = ()
    periods += scenario.demand.length()
  }
  let candidate_ids : Map[String, Unit] = Map([])
  for i in 0..<candidates {
    let candidate = self.candidates[i]
    let path = "candidates[\{i}]"
    validate_candidate(candidate, path)
    guard !candidate_ids.contains(candidate.id) else {
      raise Invalid(path + ".id", "duplicate candidate identifier")
    }
    candidate_ids[candidate.id] = ()
  }
  guard periods <= MAX_REPLAY_CELLS / candidates else {
    raise Limit("scenarios", "candidate × period replay budget exceeded")
  }
  let pairs = candidates * (candidates - 1) / 2
  guard pairs == 0 || periods <= MAX_PAIR_CELLS / pairs else {
    raise Limit(
      "scenarios", "candidate pair × period comparison budget exceeded",
    )
  }
}
