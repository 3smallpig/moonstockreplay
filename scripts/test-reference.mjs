import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { resolve } from 'node:path';

const cli = resolve(process.argv[2] ?? '_build/js/debug/build/cmd/replay/replay.js');
const run = study => {
  const { error, status, stdout, stderr } = spawnSync(process.execPath, [cli, 'compare', '-'], {
    input: JSON.stringify(study), encoding: 'utf8', maxBuffer: 16 * 1024 * 1024, timeout: 30_000,
  });
  assert.ifError(error);
  assert.equal(status, 0, stderr);
  assert.equal(stderr, '');
  return JSON.parse(stdout);
};
const sum = (items, take = n => n) => items.reduce((acc, x) => acc + take(x), 0);
const metrics = ['demand', 'immediate', 'backfilled', 'lost', 'ordered', 'received', 'order_count', 'stock_periods', 'owed_periods'];
const fees = ['holding', 'ordering', 'shortage', 'total'];
const fold = (items, keys, get) => Object.fromEntries(keys.map(k => [k, sum(items, r => get(r, k))]));
const fill = ({ immediate, demand }) => demand === 0 ? null : { immediate, demand };
const quantity = row => row.purchase?.quantity ?? 0;

// Deliberately use direct scans: no arrival buckets, cumulative pipeline or
// queue cursor. These simple small-integer samples do not test Int64 overflow.
function referenceReplay(study, scenario, candidate) {
  let stock = scenario.initial_stock;
  let deliveries = [];
  const requests = [];
  const backfills = [];
  const periods = [];
  for (const [index, demand] of scenario.demand.entries()) {
    const number = index + 1;
    const opening_stock = stock;
    const opening_owed = sum(requests, r => r.quantity);
    const opening_transit = sum(deliveries, r => r.quantity);
    const arrivals = sum(deliveries.filter(p => p.due === number), r => r.quantity);
    deliveries = deliveries.filter(p => p.due > number);
    stock += arrivals;
    let backfilled = 0;
    for (const request of requests) {
      const shipped = Math.min(request.quantity, stock);
      if (shipped !== 0) {
        backfills.push({ requested: request.requested, shipped: number, quantity: shipped });
        stock -= shipped;
        request.quantity -= shipped;
        backfilled += shipped;
      }
    }
    const immediate = Math.min(demand, stock);
    stock -= immediate;
    const shortage = demand - immediate;
    const lost = study.shortage === 'lost_sales' ? shortage : 0;
    if (lost === 0 && shortage > 0) requests.push({ requested: number, quantity: shortage });
    const owed = sum(requests, r => r.quantity);
    const transit_before_order = sum(deliveries, r => r.quantity);
    const position = stock + transit_before_order - owed;
    const rule = candidate.policy;
    let order = 0;
    if (rule.type === 'threshold' && position <= rule.trigger) order = rule.target - position;
    if (rule.type === 'fixed_lot' && position <= rule.trigger) order = rule.lot;
    if (rule.type === 'periodic' && number % rule.interval === 0) order = Math.max(0, rule.target - position);
    const purchase = order > 0 ? { placed: number, due: number + scenario.lead_times[index], quantity: order } : null;
    if (purchase) deliveries.push(purchase);
    const cost = {
      holding: stock * study.rates.holding, ordering: purchase ? study.rates.order : 0,
      shortage: (study.shortage === 'lost_sales' ? lost : owed) * study.rates.shortage,
    };
    cost.total = cost.holding + cost.ordering + cost.shortage;
    periods.push({ number, opening_stock, opening_owed, opening_transit, demand, arrivals, backfilled,
      immediate, lost, stock, owed, transit_before_order, position, purchase,
      closing_transit: sum(deliveries, r => r.quantity), cost });
  }
  const source = {
    ordered: quantity, received: r => r.arrivals, order_count: r => Number(r.purchase !== null),
    stock_periods: r => r.stock, owed_periods: r => r.owed,
  };
  const totals = { ...fold(periods, metrics, (r, k) => source[k] ? source[k](r) : r[k]),
    cost: fold(periods, fees, (r, k) => r.cost[k]) };
  totals.fill = fill(totals);
  return {
    scenario_id: scenario.id, candidate_id: candidate.id, periods, backfills, totals,
    terminal: { stock, owed: sum(requests, r => r.quantity), transit: sum(deliveries, r => r.quantity),
      pending: deliveries, open_requests: requests.filter(r => r.quantity > 0) },
  };
}

function referenceStudy(study) {
  const results = study.candidates.map(candidate => {
    const replays = study.scenarios.map(scenario => referenceReplay(study, scenario, candidate));
    const totals = { ...fold(replays, metrics, (r, k) => r.totals[k]),
      cost: fold(replays, fees, (r, k) => r.totals.cost[k]) };
    totals.fill = fill(totals);
    const failures = [];
    const { min_fill_ppm, max_cost } = study.constraints ?? {};
    if (min_fill_ppm !== undefined) {
      if (totals.demand === 0) failures.push('undefined_fill');
      else if (totals.immediate * 1_000_000 < totals.demand * min_fill_ppm) failures.push('below_minimum_fill');
    }
    if (max_cost !== undefined && totals.cost.total > max_cost) failures.push('above_maximum_cost');
    return { id: candidate.id, replays, totals, failures };
  }).sort((a, b) => a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
  const feasible = results.filter(x => !x.failures.length);
  const frontier = feasible.filter(x => !feasible.some(y => {
    const betterCost = y.totals.cost.total - x.totals.cost.total;
    const betterService = y.totals.immediate - x.totals.immediate;
    return betterCost <= 0 && betterService >= 0 && (betterCost !== 0 || betterService !== 0);
  }));
  const first = (a, b, take) => {
    const i = a.findIndex((r, n) => take(r) !== take(b[n]));
    return i < 0 ? null : { period: i + 1, left: take(a[i]), right: take(b[i]) };
  };
  const pairs = results.flatMap((left, i) => results.slice(i + 1).map(right => ({
    left_id: left.id, right_id: right.id, scenarios: left.replays.map((a, j) => {
      const b = right.replays[j];
      return { scenario_id: a.scenario_id, first_order: first(a.periods, b.periods, quantity),
        first_immediate: first(a.periods, b.periods, r => r.immediate),
        cost_delta: b.totals.cost.total - a.totals.cost.total, immediate_delta: b.totals.immediate - a.totals.immediate };
    }),
  })));
  return { schema_version: 1, results, feasible_ids: feasible.map(r => r.id), frontier_ids: frontier.map(r => r.id), pairs };
}

// Version 1 exposes period indexes as numbers and all quantity/cost fields as strings.
const indices = new Set(['schema_version', 'number', 'placed', 'due', 'requested', 'shipped', 'period']);
const wire = data => JSON.parse(JSON.stringify(data, (k, v) => typeof v === 'number' && !indices.has(k) ? String(v) : v));
let seed = 0x8ac11e5;
function random(upper) {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return (seed >>> 16) % upper;
}
const candidates = [
  { id: 'z', policy: { type: 'threshold', trigger: 1, target: 7 } },
  { id: 'fixed', policy: { type: 'fixed_lot', trigger: 3, lot: 2 } },
  { id: 'a', policy: { type: 'periodic', interval: 3, target: 6 } },
  { id: 'fixed2', policy: { type: 'fixed_lot', trigger: 0, lot: 5 } },
  { id: 'delta', policy: { type: 'threshold', trigger: 0, target: 3 } },
  { id: 'a2', policy: { type: 'periodic', interval: 1, target: 4 } },
];
const scenarios = Array.from({ length: 24 }, (_, i) => {
  const length = 1 + random(15);
  return { id: `sample-${i}`, initial_stock: random(12),
    demand: Array.from({ length }, () => random(9)), lead_times: Array.from({ length }, () => 1 + random(7)) };
});
// This lane deliberately puts orders 1 and 2 into period 4, then brings
// order 4 forward ahead of order 3. Some original requests are split.
scenarios.push({ id: 'crossed', initial_stock: 0, demand: [6, 7, 1, 0, 3, 4], lead_times: [3, 2, 6, 1, 8, 1] });
let trajectories = 0;
let rows = 0;
for (const shortage of ['lost_sales', 'backorder']) {
  const study = { schema_version: 1, shortage, rates: { holding: 2, order: 3, shortage: 5 },
    candidates, scenarios, constraints: { min_fill_ppm: 180000, max_cost: 7000 } };
  const got = run(study);
  assert.deepEqual(got, wire(referenceStudy(study)), shortage);
  for (const { replays } of got.results) for (const replay of replays) {
    const { periods, terminal: t, totals: s } = replay;
    const initial = BigInt(periods[0].opening_stock);
    const n = key => BigInt(s[key]);
    assert.equal(initial + n('received'), BigInt(t.stock) + n('immediate') + n('backfilled'));
    assert.equal(n('ordered'), BigInt(t.transit) + n('received'));
    assert.equal(n('demand'), n('immediate') + n('backfilled') + n('lost') + BigInt(t.owed));
    trajectories++;
    rows += periods.length;
  }
  const changed = { ...scenarios.at(-1), demand: [6, 7, 1, 40, 0, 0], lead_times: [3, 2, 6, 20, 1, 1] };
  const alternate = run({ ...study, scenarios: [changed] });
  for (const [i, candidate] of alternate.results.entries()) {
    assert.deepEqual(candidate.replays[0].periods.slice(0, 3), got.results[i].replays.at(-1).periods.slice(0, 3));
  }
}
console.log(`Independent direct-scan oracle: ${trajectories} complete trajectories, ${rows} period rows, plus conservation and causal prefixes`);
