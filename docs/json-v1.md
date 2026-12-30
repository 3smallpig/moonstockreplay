# JSON v1 接口

调用 `compare 文件名` 或 `compare -`，每次处理一个完整 JSON 对象。CLI 接受 UTF-8，可带一个起始 BOM。库的 `decode_study` 与 `compare_json` 直接接收 MoonBit `String`。输入不得有未知字段、重复键、显式 `null`、非规范整数、小数或指数记法；未注明可选的字段均须提供。非负整数接受 `0`、`123` 或 `"123"`，但不接受 `-0`、`"01"`。在 JS 中超过安全整数范围的输入建议用十进制字符串生成，避免在调用前被 JS `Number` 舍入。

## 输入对象

| 字段 | 格式与语义 |
|---|---|
| `schema_version` | 整数 `1` |
| `shortage` | `"lost_sales"`（流失）或 `"backorder"`（欠单） |
| `rates` | `{holding, order, shortage}`；三项是相同货币最小单位下的非负费率 |
| `scenarios` | 非空数组；每项 `{id, initial_stock, demand, lead_times}`。需求和提前期数组均非空且等长，提前期 1–1,000,000，初始无欠单或在途 |
| `candidates` | 非空数组；每项 `{id, policy}` |
| `constraints` | 可省略；包含可选 `min_fill_ppm`（0–1,000,000，含端点）和 `max_cost`（非负） |

策略对象包含 `type` 及对应参数：`threshold` 使用 `{trigger, target}` 且 `target > trigger`；`fixed_lot` 使用 `{trigger, lot}` 且 `lot > 0`；`periodic` 使用 `{interval, target}`，两者均须为正整数，`interval` 最大为 2,147,483,647。情景和候选各自的 ID 不得重复，限 1–64 个 ASCII 字母、数字、`.`、`_` 或 `-`。

文档最多 2,000,000 个 UTF-16 码元和 16 层数组/对象。每情景最多 10,000 期、最多 128 情景、32 候选；总期数乘候选数不超过 50,000，乘无序候选对数不超过 250,000。`schema_version`、`lead_times` 元素、`interval` 和 `min_fill_ppm` 按 `Int32` 解析后再检查各自的业务范围。数量、费用、结果合计均受有符号 `Int64` 范围约束。超限或溢出整次失败，不产生部分报告。完整输入见 [`retail.json`](../examples/retail.json)。

## 成功对象

顶层包括 `schema_version: 1`、`results`、`feasible_ids`、`frontier_ids` 和 `pairs`。数组中候选以 ID 的 ASCII 字典序排列，不按成本重新排序；情景保持输入顺序。数量、库存位置、计数合计、成本及差值输出为十进制字符串（差值和位置可以为负）；期号和版本号是 JSON 数字。

- `results[]` 每项有 `id`、`replays`、跨情景 `totals`、`failures`。失败项可为 `undefined_fill`、`below_minimum_fill`、`above_maximum_cost`；均无才进入 `feasible_ids`。只有一个方案成本不高且即时量不少、并至少有一项严格更好时，才支配另一个达标方案。
- `replays[]` 每项有 `scenario_id`、`candidate_id`、`periods`、`backfills`、单情景 `totals` 和 `terminal`。`periods` 包含期初现货/欠单/在途、需求、到货、补发、即时发货、流失、期末现货/欠单、下单前在途及库存位置、`purchase` 和下单后在途。`purchase` 为 `{placed,due,quantity}` 或 `null`。`backfills` 的 `{requested,shipped,quantity}` 把补发对应到原请求期。`terminal` 含 `{stock,owed,transit,pending,open_requests}`；未结申请为 `{requested,quantity}`。
- `totals` 含 `demand`、`immediate`、`backfilled`、`lost`、`ordered`、`received`、`order_count`、`stock_periods`、`owed_periods`、`cost` 和 `fill`。逐期与总计 `cost` 均为 `{holding,ordering,shortage,total}`。`fill` 为精确分数 `{immediate,demand}`，总需求为 0 时为 `null`。此时若指定 `min_fill_ppm`（即使为 0），所有方案均有 `undefined_fill`；省略该字段时仍可按成本筛选和比较。
- `pairs[]` 每项有 `left_id`、`right_id` 和 `scenarios`。每情景有 `scenario_id`、`first_order`、`first_immediate`、`cost_delta` 和 `immediate_delta`。首次差异为 `{period,left,right}`，无差异为 `null`；差值为右减左，未下单按 0 件比较。

## 失败对象

失败的 JSON 外壳为 `{"schema_version":1,"error":{"code":"invalid","path":"$.shortage","message":"…"}}`。`invalid` 表示输入不符协议；`limit` 表示尺寸或工作量超限；`overflow` 表示整数解析或回放运算溢出。`io` 和 `usage` 仅来自 CLI。`path` 以 `$` 开头，数组索引从 0 开始，即使账本内期号从 1 开始；语法、I/O 等无法定位到字段的错误用 `$`。类型化入口（如 `replay`）的 `ReplayError::path()` 返回相对路径（如 `scenario.lead_times[0]`）。`error_json` 将其转换为 `$.scenario.lead_times[0]`，已带 `$` 的路径保持不变。`message` 供人阅读，不应拿其字面值作协议判断。

成功退出码为 0；输入、I/O 或计算失败为 1；命令用法错误为 2。`--help` / `-h` 是成功的纯文本用法输出，不属于 `compare` 协议。
