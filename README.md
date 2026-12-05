# Node Exporter Lite — Recipe-driven Exporter Framework

> 一个以最小公共框架为基础、以 Collector 为业务单元、以 Recipe 为装配清单的轻量级 Prometheus Exporter 构建项目。

**当前阶段：Minimal Recipe 已实现；amd64 / arm64 T01 已通过，ARMv5 已取得 SandPlug 实机运行证据，正式准入规则进入回归验收。T02–T07 完整验收尚未完成。**

## 1. 项目定位

本项目源自 [twekkel/node_exporter-lite](https://github.com/twekkel/node_exporter-lite)，采用 Nim 语言。

我们看重的是原始程序简单、低耦合、可独立运行且容易裁剪的技术框架，而不是其已有指标数量或通用监控能力。

本项目不以兼容原版或替代完整的 Prometheus Node Exporter 为目标。我们希望为不同设备、不同部署环境和不同业务角色构建各自需要的 Exporter，而不是要求所有设备使用同一个全功能程序。

**一个 Core，多个 Collector，多个 Recipe，多个独立构建产物。**

## 2. 开发原则

| 编号 | 原则 | 约束 |
| --- | --- | --- |
| P01 | Core 最小化 | 公共框架不得直接依赖具体采集业务或设备专有逻辑。 |
| P02 | Collector 原子化 | 每项业务应有清晰边界，能够独立加入、移除、测试；避免 Collector 间不必要的依赖。 |
| P03 | Recipe 独立化 | 每个配方明确声明业务组成、构建目标与验收范围。 |
| P04 | 构建期裁剪 | 以源码模块的选择和组合决定产物能力；未选中的业务不进入该配方的产物。 |
| P05 | 运行期实例化 | 监听地址、端口、数据源路径等环境参数可在运行期配置；不得以运行期配置替代构建期裁剪。 |
| P06 | 需求驱动移植 | 不主动移植原有全部 Collector；实际配方需要一个，再移植和验收一个。 |
| P07 | 最小验收闭环 | 只承担当前配方及其依赖的验收责任；不承担原版全部功能的等价性验收。 |
| P08 | 指标语义一致 | 复用相同业务时，指标名称、单位、类型及标签语义应保持一致；优先采用适用的 Prometheus 既有指标约定。 |
| P09 | 依赖最小化 | 优先直接读取 Linux 系统接口、使用 Nim 标准库；新增外部依赖须有明确业务理由。 |
| P10 | 按需抽象 | 不提前设计复杂插件系统、配方解释器、任务调度器、动态注册机制或空白模块。 |
| P11 | 采集行为可控 | 默认只读、按需采集；避免在 HTTP 请求路径中执行可能长时间阻塞或改变设备状态的操作。采集失败不得伪装为正常零值。 |
| P12 | 来源可追溯 | 保留原始版权、许可证和 Git 历史；新增或移植业务应有可追溯的来源与验收依据。 |

核心理念：**构建期决定能力，运行期决定实例参数。**

## 3. 架构设计

```text
                      Recipe
             (选择业务、定义构建及验收)
                         |
          +--------------+--------------+
          |                             |
     Core 公共框架                 Collector 业务模块
     HTTP / Lifecycle              通用 / 设备专有
     Metrics / Sysread                  |
          |                             |
          +--------------+--------------+
                         |
                  独立二进制产物
```

### 3.1 Core — 公共基础设施

| 模块 | 职责 |
| --- | --- |
| `server.nim` | HTTP Server、监听参数、路由、响应和 Collector 调用入口。 |
| `lifecycle.nim` | 前台进程的启动、退出及信号处理。 |
| `metrics.nim` | Prometheus 文本指标生成、HELP/TYPE 输出与标签处理。 |
| `sysread.nim` | 公共文件读取和路径处理；只在存在实际调用需求时提取。 |

Core 接收配方装配好的采集函数，不反向导入具体 Collector。公共接口保持简单，优先使用普通 Nim 模块及函数，不建立复杂的运行期插件框架。

### 3.2 Collector — 独立业务单元

每个 Collector 只负责指定数据源的读取、解析和指标输出，不负责 HTTP 服务或其他 Collector 的调度。

通用业务放入 `collectors/`；确有必要时，设备或固件专有业务放入 `platform/<platform>/`。允许专有实现，不为了通用性强行抽象。

采集业务的积累应以已确认的数据源和独立验收为基础。

### 3.3 Recipe — 产物装配定义

每个配方定义所需 Collector、编译入口、产物及验收规则。Recipe 决定业务组成；Toolchain 决定目标架构、编译工具及 ABI 约束。两者可以组合复用。

| 文件 | 职责 |
| --- | --- |
| `main.nim` | 导入并组合本配方所需的 Core 和 Collector，作为编译入口。 |
| `recipe.sh` | 定义构建业务及产物输出。 |
| `check.sh` | 定义配方验收业务。 |
| `README.md`（按需） | 说明配方适用环境、运行参数与部署约束。 |

配方本身可以直接使用 Nim 的模块导入和普通函数调用，不需要另行发明配置语言。未导入且不被传递依赖的 Collector 不参与该配方的编译；实际裁剪效果由构建验收确认。

### 3.4 Toolchain — 目标架构

保留 amd64 原生与 arm64 容器内模拟编译通路；ARMv5TE 使用 amd64 容器内的固定 Bootlin musl 交叉工具链。工具链变更需单独验收，不以放宽 ELF 检查替代实机兼容性验证。详见 [ARMv5 准入与 SandPlug 实机基线](docs/armv5-admission.md)。

### 3.5 运行模型

Exporter 以前台 HTTP 服务进程持续运行，由外部进程管理器负责启停和重启。Prometheus 请求 `/metrics` 时触发采集，生成指标文本并返回；无请求时不主动采集。第一阶段不引入内部定时采集器、历史数据库、指标缓存或 daemonize 机制。

HTTP 异步事件循环不等于 Collector 异步执行。涉及慢速硬件查询等业务时，应独立评估阻塞风险，必要时由外部任务生成 Textfile 指标。

## 4. 第一阶段 — Minimal Recipe

### 4.1 范围

第一阶段的目标是以最低成本验证 Core 与 Recipe 的装配关系，以及原生指标和外部指标的发布能力。

**不建立 `original` 配方，不开展原版等价性验收，不一次性拆分原版所有 Collector。**

| 业务 | 第一阶段处理 |
| --- | --- |
| HTTP Server、命令行解析、进程生命周期 | 提取必要实现 |
| Prometheus 指标输出 | 提取必要实现 |
| 公共系统文件读取 | 按实际需要提取，不预建无调用模块 |
| VERSION | 实现；发布构建版本信息 |
| TEXTFILE | 实现；每次 scrape 读取指定目录中的 `*.prom` 文件 |
| Gzip / zippy | 暂不引入 |
| 其余原有 Collector | 暂不移植、不测试 |
| 新设备专有业务 | 不在本阶段范围内 |

VERSION 用于验证程序原生指标生成能力；TEXTFILE 用于验证外部业务接入能力。两者共同构成一个有独立使用价值的极简 HTTP 指标发布器。

### 4.2 目标运行接口

以下为 Minimal Recipe 的运行接口及目标行为；完整功能和边界验收仍以 T02–T07 为准。

| 接口 | 目标行为 |
| --- | --- |
| `--web.listen-address=<address>:<port>` | 默认 `0.0.0.0:9100`，允许指定地址与端口。 |
| `--collector.textfile.directory=<path>` | 默认关闭 Textfile；指定目录后按文件名排序读取普通 `*.prom` 文件。 |
| `--help` | 显示本配方支持的参数。 |
| `/health` | 返回 HTTP 200 与简单健康应答；仅表示服务可应答。 |
| `/metrics` | 发布 VERSION 及已启用的 TEXTFILE 指标。 |
| `/` | 极简索引页面。 |

未选中的业务不暴露对应参数或指标。通用 rootfs 路径等参数在实际配方需要时再引入。

Textfile 生产者宜先写入临时文件，再原子重命名为 `*.prom`。文件读取失败应有明确处理，不把失败数据伪装成正常值。具体错误行为须在实现时明确并验收。第一阶段不提供 TLS 或认证，部署时应限制监听地址和网络访问范围。

### 4.3 目标目录

```text
node_exporter-lite/
├── core/
│   ├── server.nim
│   ├── lifecycle.nim
│   ├── metrics.nim
│   └── sysread.nim        # 有实际调用需求时提取
├── collectors/
│   ├── version.nim
│   └── textfile.nim
├── recipes/
│   └── minimal/
│       ├── main.nim
│       ├── recipe.sh
│       └── check.sh
├── toolchains/           # 按目标架构引入专用工具链及准入检查
├── docs/                 # 实机与构建验收记录
├── .github/workflows/
├── Containerfile
├── LICENSE
└── README.md
```

这是目标布局而不是当前文件树。实现时可根据实际耦合进一步合并或简化；不提前建立尚无业务的目录与空白文件。

## 5. 第一阶段验收

`minimal` 是长期保留的基准配方，而非临时测试程序。

| 编号 | 验收业务 | 验收标准 |
| --- | --- | --- |
| T01 | 构建 | 编译成功，生成可独立部署的二进制；核查目标架构、动态链接依赖和构建依赖，不引入 zippy。 |
| T02 | HTTP | 默认与自定义监听参数有效；/health、/metrics 和首页正常应答。 |
| T03 | VERSION | 版本指标名称、类型、值及标签正确。 |
| T04 | TEXTFILE | 默认关闭；启用后可读取多个文件，顺序确定；更新文件后下次 scrape 可见；验证空文件、读取错误及不可用目录等边界行为。 |
| T05 | 指标格式 | 使用适当的 Prometheus 文本格式校验工具检查合法样本；明确非法 Textfile 输入的处理边界。 |
| T06 | 生命周期 | 前台持续运行；分别测试 SIGTERM、SIGINT 退出以及端口释放。 |
| T07 | 裁剪 | 检查编译输入或依赖图与配方一致，Core 不直接导入具体 Collector；输出不含未选中的内置指标。 |

仅以已纳入配方的功能为验收对象，不测试 CPU、内存、磁盘、网络、PSI 等未移植的业务。静态链接、产物体积与资源占用以实际构建和测试结果为准，不继承上游性能承诺。

## 6. 开发路线与维护策略

| 阶段 | 工作内容 |
| --- | --- |
| S0 | 保留原始技术底本，确定设计及开发边界。 |
| S1 | 提取最小 Core，建立简单的装配接口。 |
| S2 | 实现 VERSION、TEXTFILE 及 Minimal Recipe。 |
| S3 | 完成构建、服务、指标、生命周期和裁剪验收。 |
| S4 | 根据实际设备需求逐项积累 Collector，衍生设备配方。 |

未来可以建立 QNAP、Raspberry Pi、IncusD、Pogoplug 或其他设备的独立配方。它们不是第一阶段的交付内容；具体数据源和业务范围由各自的研究与实机验收确定。

修改 Core 时，首先回归 minimal，并评估对已存在配方的影响；修改单个 Collector 时，重点验收该业务及引用它的配方。

**不是先建立完整业务库再从中裁剪，而是先建立极简框架，让业务库随实际需求自然生长。**

## 7. 上游来源与许可证

- Upstream: [twekkel/node_exporter-lite](https://github.com/twekkel/node_exporter-lite)
- 原始技术底本：`node_exporter.nim` v1.0.4（535 行）。
- 本仓库设计变更前的基线：[a21cf83](https://github.com/SiliCAT/node_exporter-lite/tree/a21cf83cccbd0ffdd6c59976b6c210e7124196d2)。原版 README、构建说明和源码可从该历史版本查阅。
- Original copyright: Copyright (c) 2026 Eddy Vervest.
- License: [MIT License](LICENSE).

本项目作为独立衍生项目进行开发，不承诺原版功能或指标的完整兼容。保留原始版权及完整许可声明，并在包含原始代码的源代码或二进制发行包中随附许可证。其他第三方依赖如有引入，应分别遵守其许可证。
