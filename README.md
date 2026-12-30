# MoonStockReplay · 补货策略回放与比较

MoonStockReplay 是 MoonBit 库和离线命令行工具。把相同的逐期需求和供应提前期交给不同的补货策略，可以比较即时交付、缺货和成本，并从账本中定位首次下单或交付分歧。

- 门店运营：用**原始需求**而非截断后的销量，比较缺货流失与持有费。
- 备件管理：按 FIFO 清理旧欠单，区分当期发货与事后补发，追踪每笔未结申请。
- 系统集成：将多个需求或供应情景交给同一组策略，按服务与成本约束筛选并查看 Pareto 前沿。

## 安装与运行

源码复现使用 `moonc v1.0.0-rc3+59b6157b9`、`moon/moonrun 0.1.20261218`。CLI 另需 Node.js `24.14.0`（已用于验证）。运行 `moon version --all` 可确认本机工具链。

```sh
git clone https://github.com/3smallpig/moonstockreplay.git
cd moonstockreplay
moon build --target js --deny-warn --frozen
node _build/js/debug/build/cmd/replay/replay.js compare examples/retail.json
node _build/js/debug/build/cmd/replay/replay.js compare examples/spares.json
node _build/js/debug/build/cmd/replay/replay.js compare examples/multi-scenario.json
moon run examples/moonbit --target wasm-gc --deny-warn --frozen
```

CLI 接受 UTF-8 文件或 `compare -`（标准输入），成功时 stdout 为一个 JSON 对象，失败时 stderr 为一个 JSON 对象。JSON 字段、整数编码、错误与规模限制见 [JSON v1](docs/json-v1.md)。

已有 MoonBit 项目可用 `moon add 3smallpig/moonstockreplay@0.1.1` 安装已发布的精确版本（以注册表可用性为准）。在调用方 `moon.pkg` 中配置 `import { "3smallpig/moonstockreplay" @stock, }`。可复制 [完整调用示例](examples/moonbit/main.mbt)：它用 `@stock.replay` 获取单条账本；分析多情景时构造 `@stock.Study` 传给 `@stock.compare`，已有原始 JSON 则用 `@stock.compare_json`。这三个入口遇到错误时都会抛出带定位信息的 `ReplayError`，不会悄悄截断结果。

## 三个可复现的算例

| 输入 | 实际可核对的结果 |
|---|---|
| `retail.json` | A 即时 9/12、成本 24；B 即时 10/12、成本 26；80% 门槛下只有 B |
| `spares.json` / MoonBit 示例 | C 即时 7/12、补发 5、期末欠单 0、成本 23 |
| `multi-scenario.json` | fixed 即时 16/24、成本 48；periodic 即时 20/24、成本 44；threshold 即时 16/24、成本 49；都满足上限 60，只有 periodic 在前沿 |

零售例中，B 相比 A 在第 5 期多交付 1 件，多付 6 的持有费，少付 4 的流失损失，净成本增加 2。[手算验收账本](docs/acceptance-vectors.md)可逐期核对，不需要用实现自己生成预期值。

## 回放与计费口径

- 每期严格按**到货 → FIFO 清欠 → 当期发货 → 下单**执行。期号从 1 开始；第 `t` 期下单，在 `t + lead_times[t-1]` 期开始时到货。报告期结束后不虚构到货或补发，在途订单和开放欠单单独列出。
- 库存位置是下单前的现货 + 在途 − 欠单。阈值策略在位置不高于触发点时补至目标；固定批量策略在同类触发时只发一个批量；定期策略在期号为间隔的整数倍且位置低于目标时补至目标。策略不看未来需求。
- 每期用期末现货乘持有费，实际下单加一笔订货费。流失模式用当期流失量乘缺货费；欠单模式用期末欠量乘缺货费，同一件未清欠单可跨期计费。
- 即时满足率只算当期交付；跨情景总率是总即时量除以总需求量，而非各情景百分比的平均。总需求为零时比例无定义，设置服务门槛即不合格。前沿只在达标方案中比较，并列最优方案均保留。

只支持单品单仓、给定离散情景与正提前期。不做销量反推、需求预测、采购执行、多级仓网优化或 MRP；回放是情景结果，不是未来保证。

## 验证与许可

```sh
moon fmt --check
moon check --target wasm-gc --deny-warn --frozen
moon test --target wasm-gc --deny-warn --frozen
moon build --target js --deny-warn --frozen
node scripts/test-cli.mjs
node scripts/test-reference.mjs
```

从 Git 检出目录另可运行 `python scripts/test-package.py`（Python 3.8+，部分系统命令为 `python3`）。脚本核对实际发布 ZIP 的清单与文件内容，再在独立工作区通过解包源码运行调用方，不依赖已发布的同名模块。此项与从 MoonCakes 安装是两项不同的验证。

核心库检查、测试与构建覆盖 wasm、wasm-gc、JS；CLI 只在 Node.js 上运行。参见 [变更记录](CHANGELOG.md)、[查重与相邻实现](docs/competition/duplicate-check.md)、[第三方来源](THIRD_PARTY.md)及 [MIT 许可](LICENSE)。

AI 辅助了资料检索、设计、实现、测试和文档。样例是明确列出的合成需求与提前期，不含真实业务数据；第三方代码、业务数据或资源未随本项目分发。
