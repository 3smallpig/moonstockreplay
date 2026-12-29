///|
/// Serialize a complete version-1 comparison with exact decimal quantities.
/// Int64 values (including signed deltas) are strings; period numbers are JSON numbers.
pub fn comparison_json(report : Comparison) -> Json {
  {
    "schema_version": 1,
    "results": report.results.map(candidate_result_json),
    "feasible_ids": report.feasible_ids,
    "frontier_ids": report.frontier_ids,
    "pairs": report.pairs.map(pair_json),
  }
}

///|
/// Decode, validate, and compute atomically before creating the output document.
/// Error locations are rooted at `$`, including failures found during replay.
pub fn compare_json(text : String) -> Json raise ReplayError {
  let study = decode_study(text)
  let comparison = compare(study) catch { error => raise error.at_root() }
  comparison_json(comparison)
}

///|
/// Stable failure envelope for adapters; this is never a successful comparison.
pub fn error_json(error : ReplayError) -> Json {
  {
    "schema_version": 1,
    "error": {
      "code": error.code(),
      "path": error.path(),
      "message": error.message(),
    },
  }
}

///|
fn cost_json(cost : Cost) -> Json {
  {
    "holding": cost.holding.to_string(),
    "ordering": cost.ordering.to_string(),
    "shortage": cost.shortage.to_string(),
    "total": cost.total.to_string(),
  }
}

///|
fn purchase_json(order : Purchase) -> Json {
  {
    "placed": order.placed,
    "due": order.due,
    "quantity": order.quantity.to_string(),
  }
}

///|
fn backfill_json(shipment : Backfill) -> Json {
  {
    "requested": shipment.requested,
    "shipped": shipment.shipped,
    "quantity": shipment.quantity.to_string(),
  }
}

///|
fn open_request_json(request : OpenRequest) -> Json {
  { "requested": request.requested, "quantity": request.quantity.to_string() }
}

///|
fn[T] optional_json(value : T?, encode : (T) -> Json) -> Json {
  match value {
    None => Json::null()
    Some(item) => encode(item)
  }
}

///|
fn period_json(row : Period) -> Json {
  {
    "number": row.number,
    "opening_stock": row.opening_stock.to_string(),
    "opening_owed": row.opening_owed.to_string(),
    "opening_transit": row.opening_transit.to_string(),
    "demand": row.demand.to_string(),
    "arrivals": row.arrivals.to_string(),
    "backfilled": row.backfilled.to_string(),
    "immediate": row.immediate.to_string(),
    "lost": row.lost.to_string(),
    "stock": row.stock.to_string(),
    "owed": row.owed.to_string(),
    "transit_before_order": row.transit_before_order.to_string(),
    "position": row.position.to_string(),
    "purchase": optional_json(row.purchase, purchase_json),
    "closing_transit": row.closing_transit.to_string(),
    "cost": cost_json(row.cost),
  }
}

///|
fn fill_json(fill : Fill) -> Json {
  { "immediate": fill.immediate.to_string(), "demand": fill.demand.to_string() }
}

///|
fn totals_json(totals : Totals) -> Json {
  {
    "demand": totals.demand.to_string(),
    "immediate": totals.immediate.to_string(),
    "backfilled": totals.backfilled.to_string(),
    "lost": totals.lost.to_string(),
    "ordered": totals.ordered.to_string(),
    "received": totals.received.to_string(),
    "order_count": totals.order_count.to_string(),
    "stock_periods": totals.stock_periods.to_string(),
    "owed_periods": totals.owed_periods.to_string(),
    "cost": cost_json(totals.cost),
    "fill": optional_json(totals.fill(), fill_json),
  }
}

///|
fn terminal_json(terminal : Terminal) -> Json {
  {
    "stock": terminal.stock.to_string(),
    "owed": terminal.owed.to_string(),
    "transit": terminal.transit.to_string(),
    "pending": terminal.pending.map(purchase_json),
    "open_requests": terminal.open_requests.map(open_request_json),
  }
}

///|
fn replay_json(replay : Replay) -> Json {
  {
    "scenario_id": replay.scenario_id,
    "candidate_id": replay.candidate_id,
    "periods": replay.periods.map(period_json),
    "backfills": replay.backfills.map(backfill_json),
    "totals": totals_json(replay.totals),
    "terminal": terminal_json(replay.terminal),
  }
}

///|
fn failure_json(failure : ConstraintFailure) -> Json {
  Json::string(
    match failure {
      UndefinedFill => "undefined_fill"
      BelowMinimumFill => "below_minimum_fill"
      AboveMaximumCost => "above_maximum_cost"
    },
  )
}

///|
fn candidate_result_json(result : CandidateResult) -> Json {
  {
    "id": result.id,
    "replays": result.replays.map(replay_json),
    "totals": totals_json(result.totals),
    "failures": result.failures.map(failure_json),
  }
}

///|
fn change_json(change : Change) -> Json {
  {
    "period": change.period,
    "left": change.left.to_string(),
    "right": change.right.to_string(),
  }
}

///|
fn scenario_evidence_json(evidence : ScenarioEvidence) -> Json {
  {
    "scenario_id": evidence.scenario_id,
    "first_order": optional_json(evidence.first_order, change_json),
    "first_immediate": optional_json(evidence.first_immediate, change_json),
    "cost_delta": evidence.cost_delta.to_string(),
    "immediate_delta": evidence.immediate_delta.to_string(),
  }
}

///|
fn pair_json(pair : PairEvidence) -> Json {
  {
    "left_id": pair.left_id,
    "right_id": pair.right_id,
    "scenarios": pair.scenarios.map(scenario_evidence_json),
  }
}
