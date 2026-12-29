///|
/// Decode a version-1 study. Unknown and duplicate keys, fractional or
/// exponent notation, and values outside the public model are rejected.
pub fn decode_study(text : String) -> Study raise ReplayError {
  let fields = object_fields(parse_input(text), "$", [
    "schema_version", "shortage", "rates", "scenarios", "candidates", "constraints",
  ])
  let version = int32_field(fields, "schema_version", "$")
  guard version == 1 else {
    raise Invalid("$.schema_version", "unsupported input version")
  }
  let shortage = match text_field(fields, "shortage", "$") {
    "lost_sales" => LostSales
    "backorder" => Backorder
    _ => raise Invalid("$.shortage", "expected lost_sales or backorder")
  }
  let rates = decode_rates(field(fields, "rates", "$"))
  let scenarios = []
  let scenario_values = array_at(
    field(fields, "scenarios", "$"),
    "$.scenarios",
    MAX_SCENARIOS,
  )
  for i in 0..<scenario_values.length() {
    scenarios.push(decode_scenario(scenario_values[i], "$.scenarios[\{i}]"))
  }
  let candidates = []
  let candidate_values = array_at(
    field(fields, "candidates", "$"),
    "$.candidates",
    MAX_CANDIDATES,
  )
  for i in 0..<candidate_values.length() {
    candidates.push(decode_candidate(candidate_values[i], "$.candidates[\{i}]"))
  }
  let constraints = match fields.get("constraints") {
    None => Constraints::none()
    Some(value) => decode_constraints(value)
  }
  let study : Study = { shortage, rates, scenarios, candidates, constraints, }
  study.validate() catch {
    error => raise error.at_root()
  }
  study
}

///|
fn decode_rates(value : Json) -> Rates raise ReplayError {
  let path = "$.rates"
  let fields = object_fields(value, path, ["holding", "order", "shortage"])
  {
    holding: quantity_field(fields, "holding", path),
    order: quantity_field(fields, "order", path),
    shortage: quantity_field(fields, "shortage", path),
  }
}

///|
fn decode_scenario(value : Json, path : String) -> Scenario raise ReplayError {
  let fields = object_fields(value, path, [
    "id", "initial_stock", "demand", "lead_times",
  ])
  let demand_path = path + ".demand"
  let lead_path = path + ".lead_times"
  let demand_values = array_at(
    field(fields, "demand", path),
    demand_path,
    MAX_PERIODS,
  )
  let lead_values = array_at(
    field(fields, "lead_times", path),
    lead_path,
    MAX_PERIODS,
  )
  let demand = []
  let lead_times = []
  for i in 0..<demand_values.length() {
    demand.push(quantity_at(demand_values[i], "\{demand_path}[\{i}]"))
  }
  for i in 0..<lead_values.length() {
    lead_times.push(int32_at(lead_values[i], "\{lead_path}[\{i}]"))
  }
  {
    id: text_field(fields, "id", path),
    initial_stock: quantity_field(fields, "initial_stock", path),
    demand,
    lead_times,
  }
}

///|
fn decode_candidate(value : Json, path : String) -> Candidate raise ReplayError {
  let fields = object_fields(value, path, ["id", "policy"])
  let policy_path = path + ".policy"
  let policy_value = field(fields, "policy", path)
  let shape = match policy_value {
    Object(fields) => fields
    _ => raise Invalid(policy_path, "expected object")
  }
  let policy = match text_field(shape, "type", policy_path) {
    "threshold" => {
      let policy = object_fields(policy_value, policy_path, [
        "type", "trigger", "target",
      ])
      Threshold(
        quantity_field(policy, "trigger", policy_path),
        quantity_field(policy, "target", policy_path),
      )
    }
    "fixed_lot" => {
      let policy = object_fields(policy_value, policy_path, [
        "type", "trigger", "lot",
      ])
      FixedLot(
        quantity_field(policy, "trigger", policy_path),
        quantity_field(policy, "lot", policy_path),
      )
    }
    "periodic" => {
      let policy = object_fields(policy_value, policy_path, [
        "type", "interval", "target",
      ])
      Periodic(
        int32_field(policy, "interval", policy_path),
        quantity_field(policy, "target", policy_path),
      )
    }
    _ =>
      raise Invalid(
        policy_path + ".type",
        "expected threshold, fixed_lot, or periodic",
      )
  }
  { id: text_field(fields, "id", path), policy, }
}

///|
fn decode_constraints(value : Json) -> Constraints raise ReplayError {
  let path = "$.constraints"
  let fields = object_fields(value, path, ["min_fill_ppm", "max_cost"])
  let minimum = match fields.get("min_fill_ppm") {
    None => None
    Some(raw) => Some(int32_at(raw, path + ".min_fill_ppm"))
  }
  let maximum = match fields.get("max_cost") {
    None => None
    Some(raw) => Some(quantity_at(raw, path + ".max_cost"))
  }
  { min_fill_ppm: minimum, max_cost: maximum, }
}
