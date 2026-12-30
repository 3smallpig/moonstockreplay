import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const cli = resolve(process.argv[2] ?? '_build/js/debug/build/cmd/replay/replay.js');
const run = (args, input) => {
  const execution = spawnSync(process.execPath, [cli, ...args], {
    input, encoding: 'utf8', maxBuffer: 4 * 1024 * 1024, timeout: 20_000,
  });
  assert.ifError(execution.error);
  return execution;
};
const success = ({ status, stderr, stdout }) => {
  assert.equal(status, 0, stderr);
  assert.equal(stderr, '');
  assert.ok(stdout.endsWith('\n'));
  return JSON.parse(stdout);
};
const failure = (execution, code, path, status = 1) => {
  assert.equal(execution.status, status, execution.stderr);
  assert.equal(execution.stdout, '');
  const result = JSON.parse(execution.stderr);
  assert.equal(result.schema_version, 1);
  assert.equal(result.error.code, code);
  assert.equal(result.error.path, path);
  assert.ok(result.error.message.length);
  return result.error;
};
const compare = input => run(['compare', '-'], input);
const retail = readFileSync(new URL('../examples/retail.json', import.meta.url), 'utf8');
const dir = mkdtempSync(join(tmpdir(), 'stock replay '));
try {
  const file = join(dir, 'retail case.json');
  copyFileSync(new URL('../examples/retail.json', import.meta.url), file);
  const output = success(run(['compare', file]));
  assert.deepEqual(success(compare(retail)), output);
  assert.deepEqual(success(compare('\ufeff' + retail)), output);
  assert.equal(output.schema_version, 1);
  assert.deepEqual(output.feasible_ids, ['B']);
  assert.deepEqual(output.frontier_ids, ['B']);
  assert.deepEqual(output.results.map(r => [r.id, r.totals.fill, r.totals.cost.total, r.failures]), [
    ['A', { immediate: '9', demand: '12' }, '24', ['below_minimum_fill']],
    ['B', { immediate: '10', demand: '12' }, '26', []],
  ]);
  assert.deepEqual(output.pairs, [{ left_id: 'A', right_id: 'B', scenarios: [{
    scenario_id: 'retail', first_order: { period: 1, left: '4', right: '6' },
    first_immediate: { period: 5, left: '0', right: '1' }, cost_delta: '2', immediate_delta: '1',
  }] }]);
  assert.equal(output.results[0].replays[0].periods[1].purchase, null);
  assert.equal(output.results[0].replays[0].terminal.pending.length, 0);
  const fixture = name => success(run(['compare', fileURLToPath(new URL(`../examples/${name}.json`, import.meta.url))]));
  const spares = fixture('spares');
  assert.deepEqual(spares.feasible_ids, ['C']);
  assert.deepEqual(spares.frontier_ids, ['C']);
  assert.equal(spares.results[0].id, 'C');
  const spareReplay = spares.results[0].replays[0];
  assert.deepEqual(spareReplay.totals.fill, { immediate: '7', demand: '12' });
  assert.deepEqual(spareReplay.totals.cost, { holding: '5', ordering: '4', shortage: '14', total: '23' });
  assert.equal(spareReplay.totals.backfilled, '5');
  assert.equal(spareReplay.terminal.owed, '0');
  assert.deepEqual(spareReplay.backfills, [
    { requested: 2, shipped: 3, quantity: '2' },
    { requested: 4, shipped: 6, quantity: '2' },
    { requested: 5, shipped: 6, quantity: '1' },
  ]);
  const multi = fixture('multi-scenario');
  assert.deepEqual(multi.feasible_ids, ['fixed', 'periodic', 'threshold']);
  assert.deepEqual(multi.frontier_ids, ['periodic']);
  assert.deepEqual(multi.results.map(r => [r.id, r.totals.fill.immediate, r.totals.fill.demand, r.totals.cost.total]), [
    ['fixed', '16', '24', '48'], ['periodic', '20', '24', '44'], ['threshold', '16', '24', '49'],
  ]);
  assert.deepEqual(multi.results.map(r => r.replays.map(x => [
    x.scenario_id, x.totals.immediate, x.totals.cost.total, x.terminal.transit,
  ])), [
    [['routine', '9', '23', '0'], ['delays', '7', '25', '4']],
    [['routine', '10', '24', '3'], ['delays', '10', '20', '7']],
    [['routine', '9', '24', '0'], ['delays', '7', '25', '5']],
  ]);
  assert.deepEqual(multi.pairs[0], { left_id: 'fixed', right_id: 'periodic', scenarios: [
    { scenario_id: 'routine', first_order: { period: 1, left: '4', right: '0' },
      first_immediate: { period: 5, left: '0', right: '1' }, cost_delta: '1', immediate_delta: '1' },
    { scenario_id: 'delays', first_order: { period: 1, left: '4', right: '0' },
      first_immediate: { period: 5, left: '0', right: '1' }, cost_delta: '-5', immediate_delta: '3' },
  ] });
  const badLead = JSON.parse(retail);
  badLead.scenarios[0].lead_times[0] = 0;
  failure(compare(JSON.stringify(badLead)), 'invalid', '$.scenarios[0].lead_times[0]');
  const zero = JSON.parse(retail);
  zero.scenarios = [{ id: 'zero', initial_stock: 0, demand: [0], lead_times: [1] }];
  const periodic = { type: 'periodic', interval: 2147483647, target: 5 };
  zero.candidates = [{ id: 'idle', policy: periodic }, zero.candidates[0]];
  zero.constraints = {};
  const noMinimum = success(compare(JSON.stringify(zero)));
  assert.deepEqual(noMinimum.results.map(r => r.totals.fill), [null, null]);
  assert.deepEqual(noMinimum.feasible_ids, ['B', 'idle']);
  assert.deepEqual(noMinimum.frontier_ids, ['idle']);
  zero.constraints = { max_cost: 0 };
  assert.deepEqual(success(compare(JSON.stringify(zero))).feasible_ids, ['idle']);
  zero.constraints = { min_fill_ppm: 0 };
  const withMinimum = success(compare(JSON.stringify(zero)));
  assert.deepEqual(withMinimum.feasible_ids, []);
  assert.deepEqual(withMinimum.results.map(r => r.failures), [['undefined_fill'], ['undefined_fill']]);
  periodic.interval = 2147483648;
  const intervalError = failure(compare(JSON.stringify(zero)), 'overflow', '$.candidates[0].policy.interval');
  assert.doesNotMatch(intervalError.message, /64-bit/);
  assert.match(run(['--help']).stdout, /^Usage:/);
  failure(run(['compare']), 'usage', '$', 2);
  failure(run(['compare', join(dir, 'absent.json')]), 'io', '$');
  const invalid = join(dir, 'bad bytes.json');
  writeFileSync(invalid, Buffer.from([0xc0, 0x80]));
  failure(run(['compare', invalid]), 'invalid', '$');
  failure(compare(Buffer.from([0xc0, 0x80])), 'invalid', '$');
  failure(compare(' '.repeat(2_000_001)), 'limit', '$');
  // Take the byte-limit path from a file so spawnSync need not write to closed stdin.
  writeFileSync(invalid, ' '.repeat(6_000_004));
  failure(run(['compare', invalid]), 'limit', '$');
  failure(compare('{"schema_version":1,"schema_version":1}'), 'invalid', '$');
  const raw = retail.replace('"initial_stock": 3', '"initial_stock": 9007199254740993')
    .replace('"holding": 1', '"holding": 0');
  assert.equal(success(compare(raw)).results[0].replays[0].periods[0].opening_stock, '9007199254740993');
  failure(compare(raw.replace('9007199254740993', '9223372036854775808')),
    'overflow', '$.scenarios[0].initial_stock');
  for (const spelling of ['"999999999999999999999x"', '"999999999999999999999.0"', '999999999999999999999e1']) {
    failure(compare(raw.replace('9007199254740993', spelling)),
      'invalid', '$.scenarios[0].initial_stock');
  }
  failure(compare(raw.replace('"holding": 0', '"holding": 9223372036854775807')),
    'overflow', '$.candidates[0].scenarios[0].periods[0].cost.holding');
  console.log('CLI: fixture, file/stdin/BOM, precise integers, input limits and failure envelopes passed');
} finally {
  rmSync(dir, { recursive: true });
}
