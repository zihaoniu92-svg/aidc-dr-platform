# Data

All files needed to run the model and the examples are in this folder. Relative paths in `run_platform.m`
and in the model's block parameters are resolved against the repository root.

| File | Content | Source and licence |
|---|---|---|
| `it_hardware.json` | IT fleet and server parameters read by the scheduler (`ITCluster`, parameter `protoFile`) | This work; CC BY 4.0 |
| `jobs/example/jobs.csv.gz` | Example job table, 393,955 jobs over 32 days plus a 1-day warm-up (unpacked by `setup_platform.m`) | Derived from the AcmeTrace Seren GPU cluster trace (Hu et al., NSDI 2024), CC BY 4.0 |
| `jobs/example/activity_profile.csv` | GPU activity multiplier per 60 s step for the example job table | Derived from the AcmeTrace telemetry, CC BY 4.0 |
| `events/*.json` | Demand-response events: a smoke event and the Tokyo events of June 2022 and January–February 2018 | This work, from public grid records (METI, OCCTO); CC BY 4.0 |
| `holidays/syukujitsu.csv` | Japanese national holidays (Shift_JIS), used by the settlement baseline | Cabinet Office, Government of Japan; Government of Japan standard terms of use (compatible with CC BY 4.0) |
| `weather/tokyo_2022-06-01_2022-07-10.csv` | Minute weather of Tokyo for the 2022 events | Derived from NOAA Integrated Surface Database, station 47662 (Tokyo); see the note below |
| `weather/tokyo_2018-01-01_2018-02-10.csv` | Minute weather of Tokyo for the 2018 events | As above |

## Weather files

Columns: `t_year_s` (seconds from 1 January 00:00 local standard time of that year), `T_db_C` (dry bulb),
`T_wb_C` (wet bulb), `RH_pct` (relative humidity), `p_Pa` (station pressure), `T_ground_C` (ground
temperature, monthly constant). One row per minute. Hourly observations were interpolated linearly to the
minute; the wet bulb is computed from dry bulb, relative humidity and pressure. The monthly ground
temperatures are those of the Tokyo typical-year weather file (Climate.OneBuilding TMYx 2011–2025).

NOAA ISD data are distributed by NOAA without restriction; observations that originate from the Japan
Meteorological Agency are subject to WMO Resolution 40, which asks users not to re-export them for commercial
purposes.

Any other weather file with the same columns can be used (`'WeatherFile'` option of `run_platform`). It must
cover the simulated period plus one hour on both sides.

## Job table

`jobs.csv` has one row per job. The scheduler reads these columns:

| Column | Meaning |
|---|---|
| `uid` | job identifier |
| `arrival_s` | arrival time (s from the simulation start; negative = during the warm-up) |
| `duration_s` | run time at full speed (s) |
| `gpu_eq` | GPUs allocated (0 for CPU jobs) |
| `cores` | CPU cores allocated |
| `pool` | 1 = GPU nodes, 2 = CPU servers |
| `deferrable` | 1 = deferrable (may be delayed or power-capped), 0 = not |
| `deadline_s` | deadline (s from the simulation start) |
| `act_gpu`, `act_cpu` | activity factors that set the power (optional, default 1) |
| `prep_s`, `prep_frac`, `ramp_s` | start delay of GPU jobs (optional) |

The other columns (source job id, state, submission time, class) are kept for traceability and are not used.
The example table covers 32 days; longer runs need a longer table.

`activity_profile.csv` has columns `t_s` and `m` (GPU activity multiplier per 60 s step).

## Events files

JSON with `simOrigin` (the simulation start, midnight JST; must equal the `StartDate` of the run) and a list
`events`, each with `start_s`, `end_s` (s from the origin), `ramp_min` (ramp length before and after the event)
and `commitment_kW`. File names give the period and the commitment tier: `c15`, `c25` and `c35` are 236, 393
and 550 kW (15, 25 and 35 % of the 1,571.6 kW reference meter power); `r0` carries the same windows for the
non-responding reference runs.

| File | Events |
|---|---|
| `smoke_2022-06-08.json` | one event, 8 June 2022 15:00–18:00, 150 kW (functional test only) |
| `tokyo2022_single_*.json` | 27 June 2022, 15:00–18:00 |
| `tokyo2022_consecutive_*.json` | 27–30 June 2022, 15:00–18:00 |
| `tokyo2018_cold_wave_*.json` | 22–26 January and 1–2 February 2018, 17:00–20:00 |
