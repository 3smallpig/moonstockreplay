# 参考资料与分发边界

- 本仓库原创内容采用 [MIT](LICENSE)。算例为自行构造的整数账本，不是商户交易记录，也未复制或变换上游数据集。
- 设计参考：[Stockpyl](https://github.com/LarrySnyder/stockpyl)，Copyright (c) 2025 Lawrence V. Snyder，[MIT](https://github.com/LarrySnyder/stockpyl/blob/main/LICENSE)。核对了 `src/stockpyl/policy.py` 的库存位置、触发条件和订货量语义，以及 `src/stockpyl/sim.py` 的在途和费用处理。未复制代码、文档、图表、样例和测试输出，不嵌入 Python 软件。若以后包含上游软件的副本或实质部分，须在仓库与实际分发包中保留其原版权声明及 MIT 许可全文。
- [选题调研](docs/competition/duplicate-check.md) 中的其他项目只用于辨别能力范围。链接、项目名称与接口名不代表引入依赖。未把检索结果原文、源包、外部生成文件或其他项目的测试材料收入本项目。
- AI 辅助检索、实现、测试、文档和合成算例设计。运行库只导入随工具链提供的 MoonBit 标准库；CLI 使用 Node.js 内置模块，归档检查使用 Python 标准库。分发的是本项目源文件，不附带这些工具链、运行时或标准库副本。若新增第三方材料或派生资源，应逐项记录来源、版本、改动、许可、署名与分发要求，并在核对实际安装包前保留分发限制；来源不明的内容不纳入。
