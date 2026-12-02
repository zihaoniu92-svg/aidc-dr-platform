# AI data-centre demand-response platform (Simulink/Simscape)

**English** | [简体中文](README.zh-CN.md)

A job-to-cooling-tower simulation model of a liquid-cooled AI data centre in Tokyo. A job scheduler turns a GPU
cluster job table into IT power and heat; cold plates, a coolant distribution unit, a 30 °C warm-water loop,
water-side economisers, chillers and a cooling tower remove the heat; data-hall and electrical-room air nodes with
fan coils handle the air-side heat; and a meter-level demand-response (DR) controller limits the IT power during
grid events. The model was used to quantify how much power such a facility can release during real Tokyo grid
stress events, and at what service-level cost.

The repository contains the model, the MATLAB functions it needs, the input data of the examples, and the figures
and tables of the paper.

## Requirements

- MATLAB **R2026a** or newer with **Simulink**, **Simscape** and **Simscape Fluids**. No other toolbox and no C
  compiler are needed (the MATLAB System blocks run in interpreted execution).
- About 4–7 GB of memory for one simulation.
- Tested on Windows 11 with MATLAB R2026a Update 2.

## Quick start

```matlab
% in MATLAB, from the repository folder
setup_platform            % adds src/ and model/ to the path, checks the toolboxes, unpacks the example job table
run examples/example_smoke.m
```

`example_smoke` simulates 600 s of 6 June 2022 and compares the minute log with
`tests/reference/smoke_600s_plantlog.csv`; it prints `PASS` when the deviation is below 1e-6 (relative).

To look at the model, open `model/dc_platform_liquid.slx` after `setup_platform` (its load callback also puts
`src/` on the path).

## Running scenarios

`run_platform` runs one scenario without modifying the model file (weather and file parameters are passed
through a `Simulink.SimulationInput`):

```matlab
out = run_platform('Name', 'heatwave_R1', 'StartDate', '2022-06-06', 'StopTime', 26*86400, ...
    'EventsFile', 'data/events/tokyo2022_consecutive_c25.json', 'Strategy', 'R1');
plot_run(out.log)
```

| Option | Meaning | Default |
|---|---|---|
| `Name` | case name; outputs go to `results/<Name>/` | `smoke` |
| `StartDate` | simulation origin `yyyy-mm-dd` (t = 0 at 00:00 JST); must equal the origin of the events file | `2022-06-06` |
| `StopTime` | simulation length (s) | 600 |
| `WeatherFile` | minute weather CSV covering the run | `data/weather/tokyo_2022-06-01_2022-07-10.csv` |
| `JobsFile`, `ActivityFile` | job table and GPU activity profile | `data/jobs/example/...` |
| `WarmupDays` | scheduler warm-up before t = 0 | 1 |
| `EventsFile` | DR events (`''` = no events) | `data/events/smoke_2022-06-08.json` |
| `Strategy` | `R0` no response, `R1` IT power budget, `R2` R1 + cooling set-point relaxation, `R3` R2 + post-event backlog release | `R1` |
| `RelTol` | solver relative tolerance | 1e-3 |
| `OutputDir` | output folder | `results/<Name>` |

Outputs in `results/<Name>/`:

- `plantlog.csv`: one row per minute with time and 227 signals (powers, heat flows, temperatures, flows, chiller
  states, scheduler statistics, DR signals); see `docs/plantlog_columns.csv`;
- `job_starts.csv`: start and end time of every job, for service-level analysis;
- `meta.json`: options, MATLAB release and run time.

Run time on a desktop PC (Windows, R2026a): about 35 s for the 600 s smoke case and about 4 min for 3 simulated
days, i.e. roughly 1–1.5 min per simulated day; a 26-day DR case takes about half an hour to an hour.

Examples:

| Script | Content |
|---|---|
| `examples/example_smoke.m` | 600 s functional check against the reference log |
| `examples/example_heatwave_2022.m` | four events of 27–30 June 2022 at 393 kW, strategies R0 and R1, physical reduction per event |
| `examples/example_coldsnap_2018.m` | evening events of 22–26 January 2018 at 393 kW, strategy R1 |

## Repository layout

```
model/dc_platform_liquid.slx   the model (MATLAB R2026a)
model/icons/                   subsystem icons (PNG, SVG sources)
src/                           MATLAB System classes (ITCluster, ChillerStaging, WSEEnable, DRController) and helpers
setup_platform.m, run_platform.m
examples/                      example scenarios
data/                          IT hardware parameters, example job table, DR events, holidays, minute weather
docs/MODEL_REFERENCE.md        how the model is built and how its parts interact
docs/plantlog_columns.csv      names, units and meanings of the logged signals
paper/                         figures (PDF, PNG), their plotting data, and the tables of the paper
tests/reference/               reference log of the smoke case
```

## Model overview

| Subsystem | Content |
|---|---|
| IT cluster | job scheduler (`ITCluster`: FIFO for non-deferrable jobs, earliest deadline first with power-budget admission and power capping for deferrable GPU jobs), server power and heat split, 60 s values ramped over the minute |
| TCS loop | cold-plate coolant loop (25 % propylene glycol) with the lumped chip thermal mass and CDU primary side |
| Warm-water loop | CDU secondary side, warm-water WSE, trim mixing volume, buffer tank |
| Chilled-water loop | supply header, hall coil, electrical-room coil and trim branches, buffer, chilled-water WSE, header bypass |
| Chiller plant | four chillers with water volumes, a fourth-order regression surrogate of a component-model performance map, capacity control with soft loading, isolation valves and condenser pumps |
| Cooling-water loop | counterflow cooling tower with basin, WSE cooling-water sides, riser |
| Controls | flows, heat-exchanger heat rates (ε-NTU), trim and WSE control, chiller staging and flow split, tower set point and fan, pump power and heat, UPS and distribution losses, PUE, room air nodes with fan coils, DR controller |
| Weather group | outdoor dry bulb, wet bulb, humidity, pressure and ground temperature from the minute weather table |
| Logging | 227 signals every 60 s |

The four water networks are separate Simscape networks; heat moves between them through paired controlled heat
sources whose rates are computed in Controls, so energy is conserved exactly. Details, equations and parameter
values are in [docs/MODEL_REFERENCE.md](docs/MODEL_REFERENCE.md).

Parameters are set in the model itself (block dialogs and Fcn expressions); `docs/MODEL_REFERENCE.md`
section 10 lists where the main ones are.

## Reproducibility

- The smoke case reproduces the reference log to the written precision with MATLAB R2026a on Windows. Other
  releases or platforms may differ at round-off level.
- A 3-day DR run of this release agrees with the same case run during model development on Linux with MATLAB
  R2026b to within 0.002 K in the data-hall and warm-water temperatures.
- The initial plant state is the summer design state. Runs that start far from it (for example in winter) may
  print solver step-size messages during the first seconds; the simulation continues. Discard the first simulated
  day when computing statistics, as the paper does.
- The paper's DR campaign used five job tables (states A–E, Table S7) that are not included because of their size;
  the example job table has the same format and can be replaced by any table with the columns described in
  [data/README.md](data/README.md).

## Paper figures and tables

`paper/figures/` holds the data figures of the paper (PDF and 600 dpi PNG; `figures.json` maps file names to
figure numbers), `paper/figure_data/` the plotted values, and `paper/tables/` the tables (Markdown); see
[paper/README.md](paper/README.md). They correspond to the manuscript as submitted, which cites version 1.0.1 of
this repository, and will be updated with the published version.

## Data

The input data are redistributable: the example job table and activity profile are derived from the AcmeTrace
GPU cluster trace (CC BY 4.0), the weather from the NOAA Integrated Surface Database, the holiday list from the
Cabinet Office of Japan, and the DR events from public Japanese grid records. Sources, licences and file formats
are in [data/README.md](data/README.md).

## Citation

If you use this model, please cite the paper (reference to be added on publication) and this repository:

> Z. Niu, AI data-centre demand-response platform: A job-to-cooling-tower Simulink/Simscape model, version 1.0.1
> [software], https://github.com/zihaoniu92-svg/aidc-dr-platform (2026).

The metadata are in `CITATION.cff`; changes between versions are listed in [CHANGELOG.md](CHANGELOG.md).

## Licence

Code (`*.m`, the Simulink model): MIT License, see [LICENSE](LICENSE). Documentation, figures, tables and the data
created in this work: CC BY 4.0. Third-party data keep their own licences (see `data/README.md`).
