# AI 数据中心需求响应仿真平台（Simulink/Simscape）

[English](README.md) | **简体中文**

这是一个位于东京的液冷 AI 数据中心的仿真模型，范围从计算作业一直到冷却塔。作业调度器把 GPU 集群的作业表转换为 IT 功率和发热；冷板、冷却液分配单元（CDU）、30 °C 的温水回路、水侧自然冷却换热器（WSE）、冷机和冷却塔把这些热量排到室外；数据大厅和电气室各有一个空气节点，由风机盘管处理空气侧的热量；电表级的需求响应（DR）控制器在电网事件期间限制 IT 功率。论文用这个模型量化了这类设施在东京真实的电网紧张事件中能释放多少功率，以及为此付出多大的服务水平代价。

本仓库包含模型本体、模型需要的 MATLAB 函数、示例的输入数据，以及论文的图和表。

## 运行要求

- MATLAB **R2026a** 或更新版本，并安装 **Simulink**、**Simscape** 和 **Simscape Fluids**。不需要其他工具箱，也不需要 C 编译器，因为模型中的 MATLAB System 块以解释方式执行。
- 一次仿真大约需要 4–7 GB 内存。
- 已在 Windows 11、MATLAB R2026a Update 2 上测试。

## 快速开始

```matlab
% 在 MATLAB 中把当前文件夹设为本仓库的文件夹
setup_platform            % 把 src/ 和 model/ 加入路径，检查工具箱，并解压示例作业表
run examples/example_smoke.m
```

`example_smoke` 仿真 2022 年 6 月 6 日开头的 600 s，并把逐分钟记录与 `tests/reference/smoke_600s_plantlog.csv` 比较；相对偏差小于 1e-6 时打印 `PASS`。

运行 `setup_platform` 之后，可以打开 `model/dc_platform_liquid.slx` 查看模型。模型的加载回调也会把 `src/` 加入路径，所以直接打开模型同样可以仿真。

## 运行场景

`run_platform` 运行一个场景。气象和文件参数通过 `Simulink.SimulationInput` 传入，运行不会修改模型文件：

```matlab
out = run_platform('Name', 'heatwave_R1', 'StartDate', '2022-06-06', 'StopTime', 26*86400, ...
    'EventsFile', 'data/events/tokyo2022_consecutive_c25.json', 'Strategy', 'R1');
plot_run(out.log)
```

| 选项 | 含义 | 默认值 |
|---|---|---|
| `Name` | 算例名称；输出写入 `results/<Name>/` | `smoke` |
| `StartDate` | 仿真起点 `yyyy-mm-dd`，t = 0 对应日本标准时间 00:00；必须与事件文件的起点相同 | `2022-06-06` |
| `StopTime` | 仿真时长（s） | 600 |
| `WeatherFile` | 覆盖整个仿真时段的分钟气象 CSV | `data/weather/tokyo_2022-06-01_2022-07-10.csv` |
| `JobsFile`、`ActivityFile` | 作业表和 GPU 活动系数曲线 | `data/jobs/example/...` |
| `WarmupDays` | t = 0 之前调度器的预热天数 | 1 |
| `EventsFile` | 需求响应事件文件（`''` 表示没有事件） | `data/events/smoke_2022-06-08.json` |
| `Strategy` | `R0` 不响应；`R1` 限制 IT 功率预算；`R2` 在 R1 的基础上放宽冷却设定值；`R3` 在 R2 的基础上于事件结束后释放积压的作业 | `R1` |
| `RelTol` | 求解器的相对容差 | 1e-3 |
| `OutputDir` | 输出文件夹 | `results/<Name>` |

`results/<Name>/` 中的输出：

- `plantlog.csv`：每分钟一行，包含时间和 227 个信号（功率、热流、温度、流量、冷机状态、调度器统计量、需求响应信号），各列的含义和单位见 `docs/plantlog_columns.csv`；
- `job_starts.csv`：每个作业的开始和结束时间，用于服务水平分析；
- `meta.json`：运行选项、MATLAB 版本和运行时间。

在一台台式机（Windows，R2026a）上，600 s 的冒烟算例约需 35 s，3 个仿真日约需 4 min，即每个仿真日约 1–1.5 min；一个 26 天的需求响应算例约需半小时到一小时。

示例：

| 脚本 | 内容 |
|---|---|
| `examples/example_smoke.m` | 600 s 的功能检查，与参照记录比较 |
| `examples/example_heatwave_2022.m` | 2022 年 6 月 27–30 日的四次事件，承诺削减 393 kW，分别用策略 R0 和 R1 运行，并给出每次事件的实际削减量 |
| `examples/example_coldsnap_2018.m` | 2018 年 1 月 22–26 日的傍晚事件，承诺削减 393 kW，策略 R1 |

## 仓库结构

```
model/dc_platform_liquid.slx   模型（MATLAB R2026a）
model/icons/                   子系统图标（PNG，以及 SVG 源文件）
src/                           MATLAB System 类（ITCluster、ChillerStaging、WSEEnable、DRController）和辅助函数
setup_platform.m, run_platform.m
examples/                      示例场景
data/                          IT 硬件参数、示例作业表、需求响应事件、节假日、分钟气象
docs/MODEL_REFERENCE.md        模型的构成和各部分之间的关系（英文）
docs/plantlog_columns.csv      记录信号的名称、单位和含义
paper/                         论文的图（PDF、PNG）、绘图数据和表
tests/reference/               冒烟算例的参照记录
```

## 模型概览

| 子系统 | 内容 |
|---|---|
| IT 集群 | 作业调度器 `ITCluster`：不可延后的作业按先到先服务处理，可延后的 GPU 作业按最早截止时间优先处理，并带有功率预算准入和功率封顶；服务器功率与发热的分配；每 60 s 更新的值在一分钟内按斜坡过渡 |
| TCS 回路 | 技术冷却系统（TCS）即冷板冷却液回路，工质为 25 % 的丙二醇溶液，包含集总的芯片热容和 CDU 一次侧 |
| 温水回路 | CDU 二次侧、温水 WSE、补冷混水容积、缓冲水箱 |
| 冷冻水回路 | 供水总管，大厅盘管、电气室盘管和补冷三条支路，缓冲水箱，冷冻水 WSE，总管旁通 |
| 冷机站 | 四台冷机及其水容积；冷机性能采用部件模型性能图的四阶回归代理模型；带软加载的容量控制、隔离阀和冷却水泵 |
| 冷却水回路 | 带集水盘的逆流冷却塔、各 WSE 的冷却水侧、立管 |
| 控制 | 各回路流量、换热器换热量（ε-NTU 法）、补冷与 WSE 控制、冷机台数控制与流量分配、冷却塔设定值与风机、水泵功率与发热、UPS 与配电损耗、PUE、带风机盘管的房间空气节点、需求响应控制器 |
| 气象组 | 从分钟气象表读取室外干球温度、湿球温度、湿度、气压和地温 |
| 记录 | 每 60 s 记录 227 个信号 |

四个水回路是相互独立的 Simscape 网络。热量在网络之间通过成对的受控热源传递，传热量在“控制”子系统中计算，因此能量严格守恒。详细的构成、方程和参数值见 [docs/MODEL_REFERENCE.md](docs/MODEL_REFERENCE.md)。

参数直接设置在模型中（块的对话框和 Fcn 表达式）；`docs/MODEL_REFERENCE.md` 第 10 节列出了主要参数所在的位置。

## 可重复性

- 在 Windows 上用 MATLAB R2026a 运行时，冒烟算例在写出精度下与参照记录相同。其他版本或平台的结果可能在舍入误差的量级上不同。
- 本版本的一个 3 天需求响应算例，与模型开发期间在 Linux、MATLAB R2026b 上运行的同一算例相比，数据大厅温度和温水温度相差不超过 0.002 K。
- 模型的初始状态是夏季设计工况。起点离这个状态较远的运行（例如冬季）可能在最初几秒打印求解器步长提示，仿真会继续进行。与论文的做法相同，计算统计量时请舍弃第一个仿真日。
- 论文的需求响应计算使用了五张作业表（状态 A–E，见表 S7），因为体积较大没有收入本仓库。示例作业表的格式与它们相同，可以换成任何具有 [data/README.md](data/README.md) 所述各列的作业表。

## 论文的图和表

`paper/figures/` 存放论文的数据图（PDF 和 600 dpi 的 PNG；`figures.json` 给出文件名与图号的对应），`paper/figure_data/` 存放绘图所用的数值，`paper/tables/` 存放论文的表（Markdown 格式），说明见 [paper/README.md](paper/README.md)（英文）。它们对应投稿的稿件，稿件引用的是本仓库的 1.0.1 版；论文正式发表后会更新为发表的版本。

## 数据

输入数据都可以再分发：示例作业表和活动系数曲线由 AcmeTrace GPU 集群作业记录（CC BY 4.0）整理得到，气象数据来自美国国家海洋和大气管理局（NOAA）的综合地面数据库（Integrated Surface Database），节假日表来自日本内阁府，需求响应事件来自日本电网的公开记录。数据的来源、许可和文件格式见 [data/README.md](data/README.md)（英文）。

## 引用

如果使用本模型，请引用论文（发表后补充文献信息）和本仓库：

> Z. Niu, AI data-centre demand-response platform: A job-to-cooling-tower Simulink/Simscape model, version 1.0.1
> [software], https://github.com/zihaoniu92-svg/aidc-dr-platform (2026).

引用信息见 `CITATION.cff`，各版本的改动见 [CHANGELOG.md](CHANGELOG.md)（英文）。

## 许可

代码（`*.m` 文件和 Simulink 模型）采用 MIT 许可证，见 [LICENSE](LICENSE)。文档、图、表以及本研究生成的数据采用 CC BY 4.0 许可。第三方数据保留各自的许可（见 `data/README.md`）。
