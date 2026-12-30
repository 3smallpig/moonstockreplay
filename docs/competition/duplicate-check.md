# 选题及语义查重

原调研及注册表预留日期：2026-12-11。沿用 `osc2026-guide` 的 Project Research Guide 调查比赛项目和生态包，按 hackathon-builder 门禁做跨语言、反查和候选比较。比赛时间以该技能的比赛要求为准，不以调研工具的默认活动为准。

## 查询与证据边界

- `moon search --limit 100` 分别检索 `MoonStockReplay`、`库存回放`、`订货点`、`补货`、`库存仿真`、`inventory policy`、`inventory_position`、`inventory simulation`、`lost sales`、`backorder`、`compare_policies`、`replay_policy`、`policy frontier`、`lot sizing`、`MRP` 及其近义词。并查阅 MoonCakes 页面、发布清单、相邻包源码、接口与测试；下载的相邻包与其发布清单校验值核对。
- GitHub 仓库搜索检查首屏至上限 100 项，含 `MoonStockReplay`、`inventory_position OR order_up_to OR simulate_inventory in:readme language:MoonBit`、`lost_sales OR backorder OR newsvendor in:readme language:MoonBit`、`库存回放 OR replay_policy OR compare_policies OR stock_replay in:readme language:MoonBit`、`MoonBit hackathon inventory language:MoonBit in:readme`。缓存对应命中数为 0、1、0、8、7；查阅相邻公开仓库的实现和测试，比较官方 awesome-moonbit 生态清单、比赛仓库和本地注册表的功能指纹。追加检索代码接口词 `reorder_point`、`fill_rate`、`lost_sales`、`replay_policy`、`backorder` 与 `.mbt`，不能将访问受限或未索引的代码视为空结果。
- 其他候选双向检索：`Glicko-2`、`rating_period`、`skillrate`、`covering array`、`pairwise testing`、`caseweave`、`croston_sba`、`fit_tsb`、`lead_time_demand`、`间歇需求`，同时在 MoonCakes 与 GitHub 查阅实现能力。服务清单里晚于原调研日的快照只作补充排除依据，不当作历史可用性证据。检索仅涵盖可访问、已索引内容和所见版本。

## 候选评分与决定

各项 1–5 分；重合一列越高越安全。评分是工程判断，直接替代的硬失败不能用总分抵消。

| 候选 | 广度 | 用户 | 复用 | 重合 | 深度 | 验证 | 工期 | 维护 | 总分 | 决定 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 补货策略反事实回放 | 4 | 5 | 5 | 4 | 4 | 5 | 4 | 4 | 35 | 选中 |
| Glicko-2 竞技评分 | 3 | 3 | 4 | 1 | 3 | 5 | 4 | 4 | 27 | `Lxxbv/skillrate@0.1.0` 已有分期评分与排行榜 |
| 约束组合测试 | 4 | 4 | 4 | 1 | 4 | 5 | 3 | 3 | 28 | `LF-ai-nb/caseweave@0.1.1` 已覆盖约束生成 |
| 间歇需求预测 | 4 | 4 | 4 | 1 | 4 | 4 | 3 | 3 | 27 | `phjphj676/moon-online-models@0.2.3` 已覆盖相关方法 |

## 最相邻实现

| 对照 | 实际核心能力 | 与本项目的交集及区别 |
|---|---|---|
| [sun-zhao12/moon-mrp@0.3.0](https://mooncakes.io/docs/sun-zhao12/moon-mrp) | `planning.mbt` 与 `capability_test.mbt` 展示已知需求计划、订货点、MinMax 和提前期 | 高相邻：有同类算式，但不是同输入下因果策略比较，不提供实际流失与逐笔欠单履约的配对账本 |
| [TIMI0821/lotplan@0.1.0](https://mooncakes.io/docs/TIMI0821/lotplan) | 已知整段需求下求整箱订货计划 | 高相邻：优化的是知道全周期需求的计划，不审计当期策略对未知未来的结果 |
| `pantryflow` / `benchkitmap` / `pantrycalc` | 分配与保质、套件装包、食谱物料缺口 | 同属库存周边，不是多策略回放 |
| `sigma-plan` / `moonsim` | 收发/满足率统计、通用虚拟时间模拟 | 单个指标或抽象设施重合；未见本项目的规则与因果配对比较 |
| `dootask/inventory` / `EngraftMeNew/reservecheck` / `bzf0654-coder/moonshop` / `183600/Azimuth` | 库存警戒、预留审计、订单库存、补货计算 | 操作/计算局部相邻，不是同情景回放 |
| [Stockpyl](https://github.com/LarrySnyder/stockpyl) | Python 多能力库存分析与模拟工具 | 决策语义参考。无上游代码或数据移植；不承诺模拟时序兼容 |

把实际流失、FIFO 清欠和对未来不可见的策略回放塞进 MRP 会改变其已知需求计划的契约；反过来独立的离线小库可接收现有系统产出的情景，不需重写预测或计划模块。决定以逐期账本、共享外生输入、明确终态、成本—服务比较和首次分歧为同一核心工作流。未发现覆盖该组合的成熟直接 MoonBit 替代，仅为有边界的结论。预留已在实现前落入共享注册表；不重新争抢或改写旧项目指纹。

## 2026-12-30 发布前复查

- `moon search --limit 100 --json` 的 `replenishment` 命中 `moon-mrp`；`补货` 命中 `moon-mrp`、`lotplan`、`sigma-plan`。`backorder` 两项是着色语言前端和剪贴板工具，`lost sales` 一项为游戏包；`库存回放` 和 `moonstockreplay` 均为 0 项。相关计划包仍是上表版本。
- GitHub 仓库名检索 `MoonStockReplay` 只得到本仓库。按 MoonBit 语言过滤 README，复查 `replenishment`、`backorder`、`补货策略`、`inventory_position`（每项上限 100，含分词误匹配）。除表中已有项目，再读 [StockSentinel](https://github.com/cybrome/moonbit-stock-sentinel) 的 `rules.mbt`、`rules_wbtest.mbt`。它依据批次盘点做临期分级、低库存预警、建议补货量与 FEFO 排序；`suggest_reorder` 处理单个货品，`reorder_plan` 汇集预警。与本项目共享补货决策主题，但不是在同一外生路径上分别维护订单和欠单队列、比较策略的多期实验。盘点结果可作为后续分析的期初库存，不能用批次临期代替需求路径。
- 结论只适用于检索到的公开版本和上述工作流；未索引代码、私有仓库、搜索服务的分词与结果截断都可能造成遗漏。未将网页搜索无返回当作查重证据。
