// 執行：node --test web/agent.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = f => readFileSync(new URL(f, import.meta.url), 'utf8');
const app = read('./index.html'), agent = read('./agent.html');
const between = (s, a, b) => { const i = s.indexOf(a); assert.ok(i >= 0, a); return s.slice(i, s.indexOf(b, i)); };

const engine = between(agent, '/*ENGINE*/', '</script>'), layer = between(agent, '/*AGENT*/', '/*END AGENT*/');
const { makeTools, localCalc, buildInput } = new Function(engine + layer + ';return{makeTools,localCalc,buildInput}')();

function session() {
  const ctx = { refs: {}, next: 1, steps: [], onStep(s) { this.steps.push(s); } };
  const tools = Object.fromEntries(makeTools(ctx).map(t => [t.name, t]));
  return { ctx, tools, run: (name, input) => tools[name].execute(input) };
}

test('引擎與 index.html 一致', () => {
  assert.ok(agent.includes(between(app, '/*ENGINE*/', '/*END*/')));
  assert.ok(agent.includes(between(app, 'const lb=.4535', 'const num=').trimEnd()));
});

test('算式', () => {
  const { run } = session();
  const cases = { '9550*3/1750': '16.3714285714', 'sqrt(3^2+4^2)': '5', '-2^2': '−4', '2**3**2': '512', 'sin(30)': '0.5', '1/2pi': '0.159154943092',
    '1.5e-3*2': '0.003', '10 C 3': '120', 'logn(2, 8)': '3', 'log10(1000)': '3', '50%': '0.5', '-7 mod 3': '2', 'k:g*2': '19.6133', 'e^0': '1', '5!': '120', 'asin(0.5)': '30' };
  for (const [e, v] of Object.entries(cases)) assert.equal(run('calculate', { expression: e }).value, v, e);
  assert.equal(run('calculate', { expression: 'cos(pi)', angle: 'RAD' }).value, '−1');
});

test('ref 保留完整精度，含負數與極小值', () => {
  const { run } = session();
  run('calculate', { expression: '1/3' });
  assert.equal(run('calculate', { expression: 'r1*3' }).value, '1');
  run('calculate', { expression: '-3' });
  assert.equal(run('calculate', { expression: 'r3^2' }).value, '9');
  run('calculate', { expression: 'k:h' });
  assert.equal(run('calculate', { expression: '2*r5/k:h' }).value, '2');
});

test('錯誤會丟回給模型，並留下紀錄', () => {
  const { ctx, run } = session();
  for (const e of ['1/0', '1,000+1', '(1+2', '1+2)', 'foo(2)', 'r9+1', 'alert(1)', '', '1 2', 'constructor(1)', 'k:Z'])
    assert.throws(() => run('calculate', { expression: e }), Error, e);
  assert.ok(ctx.steps.every(s => s.bad && s.out));
  assert.throws(() => run('convert_unit', { value: '1', from: 'm', to: 'kg' }));
  assert.throws(() => run('convert_unit', { value: '-300', from: '°C', to: 'K' }), /絕對零度/);
});

test('單位換算', () => {
  const { run } = session();
  const c = (value, from, to) => run('convert_unit', { value, from, to }).value;
  assert.equal(c('1', '坪', 'm2'), '3.30578512397');
  assert.equal(c('100', '°C', '°F'), '212');
  assert.equal(c('1', 'kgf/cm²', 'kPa'), '98.0665');
  assert.equal(c('2*3', 'fl oz', '毫升'), '177.441177375');
  assert.equal(c('1', 'kgf·m', 'Nm'), '9.80665');
  assert.equal(c('1', 'um', 'nm'), '1,000');
  assert.throws(() => c('1', 'mPa', 'Pa'), /壓力/);
});

test('方程式', () => {
  const { run } = session();
  assert.deepEqual(run('solve_equation', { kind: 'quadratic', coefficients: ['1', '-5', '6'] }).map(r => r.value), ['3', '2']);
  assert.equal(run('calculate', { expression: 'r1*r2' }).value, '6');
  assert.equal(run('solve_equation', { kind: 'quadratic', coefficients: ['1', '2', '5'] })[0].value, '−1 + 2 i');
  assert.deepEqual(run('solve_equation', { kind: 'linear2', coefficients: ['2', '1', '5', '1', '-1', '1'] }).map(r => r.value), ['2', '1']);
  assert.throws(() => run('solve_equation', { kind: 'linear2', coefficients: ['1', '1', '1', '2', '2', '3'] }), /無解/);
  assert.throws(() => run('solve_equation', { kind: 'cubic', coefficients: ['1'] }), /4 個係數/);
});

test('進位', () => {
  const { run } = session();
  const r = run('integer_base', { a: '255', op: 'NOT' });
  assert.equal(r.hex, 'FFFF FF00'); assert.equal(r.dec, '-256');
  assert.equal(run('integer_base', { a: '32767', op: '+', b: '1', bits: 16 }).overflow, true);
  assert.equal(run('integer_base', { a: '0xF0', op: 'AND', b: '0b00111100', bits: 8, signed: false }).dec, '48');
  assert.throws(() => run('integer_base', { a: '300', op: 'none', bits: 8 }), /範圍/);
  assert.throws(() => run('integer_base', { a: '1', op: '/', b: '0' }), /除以 0/);
});

test('工具定義與對話輸入符合平台限制', () => {
  const { tools } = session(), size = s => Buffer.byteLength(s);
  for (const t of Object.values(tools)) { assert.ok(size(t.description) <= 1024); assert.ok(size(JSON.stringify(t.inputSchema)) <= 4096); }
  const input = buildInput([{ q: 'a', a: 'b' }, { q: '失敗的', a: '' }], { r1: 2 }, 'c');
  assert.deepEqual(input.map(m => m.role), ['user', 'user', 'assistant', 'user']);
  assert.match(input[0].content, /r1 = 2/);
});

test('純算式直接計算，文字描述交給模型', () => {
  const v = (s, refs) => localCalc(s, refs)?.value;
  assert.equal(v('√(3²+4²'), 5);
  assert.equal(v('2×10^3÷4 ='), 500);
  assert.equal(v('sin(30)'), 0.5);
  assert.equal(v('sin⁻¹(0.5)'), 30);
  assert.equal(v('4⁻¹'), 0.25);
  assert.equal(v('r1×2', { r1: 21 }), 42);
  assert.equal(localCalc('1÷0').error, '不能除以 0');
  for (const s of ['3 kW 馬達扭矩', '35 坪', '30 °C', '5 m', '你好', '100 psi', 'x²+2x+1=0']) assert.equal(localCalc(s), null, s);
});
