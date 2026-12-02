# Model reference

This document explains how the Simulink/Simscape model `model/dc_platform_liquid.slx` is built, what each
part computes and how the parts work together. Numbers are those of the Tokyo reference plant in the model.

## 1 What the model represents

An AI data centre in Tokyo with 256 GPU nodes (2,048 GPUs) and 426 CPU servers (IT nameplate 2,406 kW, all-idle
730 kW). Cold plates capture 90 % of the GPU heat and 85 % of the host-CPU heat. The captured heat goes through a
coolant loop and a coolant distribution unit (CDU) into a 30 °C warm-water loop, which rejects it to the cooling
tower through a water-side economiser (WSE). Air-side heat is removed by fan coils on 14/20 °C chilled water.
Chilled water is produced by a second WSE when the tower water is cold enough and by four 570 kW chillers
(three duty, one standby). When the tower water is too warm for the warm-water loop, chilled water is mixed into
it (trim mixing). A job scheduler turns a job table into IT power, and a demand-response (DR) controller can
limit the IT power during grid events.

| Item | Value |
|---|---|
| Design wet bulb (0.4 %) / coincident dry bulb | 27.0 °C / 31.4 °C |
| Cold-plate coolant (25 % propylene glycol) supply / return | 33 / 43 °C |
| Warm water supply / return | 30 / 40 °C |
| Chilled water supply / return | 14 / 20 °C |
| Cooling tower | 3,001 kW, 36 → 31 °C, 44.5 kW fan |
| Data hall / electrical room set point | 27 / 30 °C |

## 2 Structure

The top level has nine virtual subsystems and four physical connections (chilled-water supply and return,
cooling-water supply and return between the loops and the chiller plant). All other links use global
Goto/From tags (406 tags): a signal is written once by a Goto and read by any number of From blocks anywhere
in the model.

| Subsystem | Content |
|---|---|
| IT cluster | `ITCluster` scheduler (MATLAB System, 60 s), minute ramp of power and heat, statistics |
| TCS loop | cold-plate coolant loop: chip thermal mass, cold plates, CDU side 1 |
| Warm-water loop | CDU side 2, warm-water WSE side, trim mixing volume, buffer tank |
| Chilled-water loop | supply header, three parallel branches (hall coil, electrical-room coil, trim), buffer, chilled-water WSE side, header bypass |
| Chiller plant | four chillers (water volumes, regression surrogate, capacity control), isolation valves, condenser pumps |
| Cooling-water loop | cooling tower, WSE cooling-water sides, riser |
| Controls | twelve groups: liquid side, warm-water WSE, trim, chilled-water WSE, chiller staging and flow split, plant totals, cooling tower, pumps, electrical losses and PUE, two room nodes, DR controller |
| Weather group | five lookup tables on the model workspace variable `WX` |
| Logging | 227 signals every 60 s into `plantlog` |

There are three layers:

- **Physical layer**: four Simscape thermal-liquid networks (cold-plate coolant, warm water, chilled water,
  cooling water) solve mass and energy balances. The chilled-water and cooling-water networks extend into the
  Chiller plant subsystem through connection ports.
- **Signal layer**: controllers, heat-exchanger heat rates, power accounting, room air nodes, the scheduler and
  the weather input.
- **Logging layer**: `plantlog` (structure with time), written to `plantlog.csv` by `run_platform.m`.

Simulink-PS converters bring signals into the networks (first-order input filter 1 s by default, 10 s for
flows that change in 60 s steps, none for the chip heat); PS-Simulink converters read temperatures back.

Solver: `daessc`, maximum step 60 s, relative tolerance 1e-3. The four MATLAB System blocks (`ITCluster`,
`ChillerStaging`, `WSEEnable`, `DRController`) run in interpreted execution with a 60 s sample time.

## 3 Recurring block patterns

| Pattern | Blocks | Meaning |
|---|---|---|
| Expression chain | From × n → Mux → Fcn → Goto | `u(i)` in the Fcn is the i-th From in Mux order; the Goto names the result |
| Measure subsystem | sensor → PS-Simulink → Goto `X_raw`; From → Sum → Gain 1/10 → Integrator → Goto `X` | node temperature and its 10 s first-order lag; controllers read the lagged value, which also breaks algebraic loops |
| First-order lag | Sum → Gain 1/τ → Integrator | actuators (fan 30 s, valve 20 s, pump 10 s), set-point filter (60 s) |
| PI controller | Fcn `v`, Fcn `sat`, Fcn `dI`, Integrator `I` | v = Kp e + I; u = smooth saturation of v on [lo, hi]; dI/dt = Ki e + (Ki/Kp)(u − v) (back-calculation anti-windup) |
| Paired heat sources | heat-flow source + thermal reference + S2PS + From | heat computed in Controls is removed from one network and added to another with the same value, so energy is conserved while the networks stay separate |
| ε-NTU heat exchanger | Fcn `UA …`, Fcn `Q …` | UA(m1, m2) = 1/(1/(hA1 (m1/m1n)^n) + 1/(hA2 (m2/m2n)^n)); counterflow effectiveness written to stay continuous when both capacity rates are equal |

Fcn blocks have no `max`/`min`; the model uses (a + b ± |a − b|)/2 for exact limits and
(a + b ± √((a − b)² + w²))/2 for smooth limits (w = transition width), which keeps the variable-step solver
from stalling at corners.

## 4 Physical networks

All flows are imposed by flow-rate sources (labelled Pump or Valve) whose set points come from Controls;
`power_spec = none`, so pump heat enters only through explicit heat sources. Flow resistances (5 kPa at the
design flow of each branch) set the pressure distribution. Constant-volume chambers give the thermal inertia
(residence time ρV/ṁ). Reservoirs fix the pressure of the cold-plate, warm-water and chilled-water networks; their
temperature follows the local loop temperature (1 s filter) because the imposed flows balance exactly and the
reservoir port flow is close to zero. The cooling-water network has no reservoir: the tower basin is its
pressure reference.

| Network | Path | Key volumes |
|---|---|---|
| Cold-plate coolant (PG25) | pump 36.58 kg/s → cold plates → resistance → CDU side 1 | cold plates 1.98 m³, CDU side 0.5 m³ |
| Warm water | pump 34.13 kg/s → CDU side 2 → WSE side 1 → trim mixing volume → buffer | buffer 10.88 m³, each HX side 0.5 m³ |
| Chilled water | chiller evaporators → supply header → {hall coil, electrical-room coil, trim branch} → buffer → chilled-water WSE side → return header → evaporators; signed bypass between the headers | header 1.30 m³, hall coil 1.49 m³, buffer 21.09 m³, evaporator 0.117 m³ per chiller |
| Cooling water | tower basin → {chiller condensers, warm-water WSE, chilled-water WSE} → riser (4 m) → tower | WSE sides 0.5 m³, condenser 0.096 m³ per chiller |

The chip and cold plates are lumped: chip heat capacity 1.0752 MJ/K (450 J/K per GPU, 300 J/K per CPU, entered
as "mass" 1,075.2 kg × 1,000 J/(kg K)) and chip-to-coolant conductance 66.6 kW/K, giving a chip time constant of
about 16 s.

## 5 Heat exchange between networks

| Heat rate | Computed in | Removed from | Added to | Rating |
|---|---|---|---|---|
| `Q_cdu_kW` | Controls / Liquid side (ε-NTU) | cold-plate CDU side 1 | warm-water CDU side 2 | 1,427 kW, ε 0.769, UA 466 kW/K |
| `Q_wse_fw_kW` | Controls / Warm-water WSE | warm-water WSE side | cooling-water WSE side | 999 kW, ε 0.778, UA 346 kW/K |
| `Q_wse_chw_kW` | Controls / Chilled-water WSE | chilled-water WSE side | cooling-water WSE side | 1,127 kW, ε 0.600, UA 282 kW/K |
| `Q_mix_kW` | Controls / Trim mixing | warm-water mixing volume | chilled-water mixing volume | 4.186 m_trim max(T_fw_wse_out − T_chws, 0) |
| `Q_evap_k`, `Q_cond_k` | Chiller k surrogate | evaporator water | condenser water (= Q_evap + 0.975 P_comp) | 570 kW per unit |

One-way sources: `Q_cp_kW` (cold-plate heat from the scheduler) into the chip mass; `Q_leak_kW` =
1.0 kW/K × (T_tcs_r − T_zone) from the cold plates to the hall air; `Q_CRAH_kW`, `Q_CRAH_elec_kW` (coil heat,
removed from the room air nodes) into the coil volumes; pump heat (85 % of pump power) into the cold-plate,
warm-water and chilled-water loops. The cooling tower block computes its own heat rejection from water flow,
inlet temperature, outdoor air and fan power.

## 6 Controls

| Controlled variable | Set point | Actuator | Controller | Parameters |
|---|---|---|---|---|
| Chiller k leaving water | `T_chws_set` (14 °C) | capacity share | PI + soft load (300 s from minimum to full) + 3 s lag | Kp 0.05, Ki 0.002 |
| Number of chillers | residual load after the WSE | isolation valve, condenser pump, compressor | `ChillerStaging` | residual load Q_res = 4.18 m_ev max(T_ev_in − T_chws_set, 0); add units when ⌈Q_res/(0.90 × 570 kW)⌉ exceeds the running units for 120 s, remove one when ⌈Q_res/(0.75 × 570 kW)⌉ is below them for 900 s; minimum run 1,800 s, lockout 1,200 s, start delay 120 s |
| Warm-water supply | `T_fws_set` (30 °C) | trim flow `m_trim` (0–16.14 kg/s) | PI | Kp 1.0, Ti 120 s |
| Warm-water supply low limit | 29 °C | warm-water WSE bypass share | PI | Kp 0.2, Ti 600 s |
| Chilled-water WSE on/off | predicted ΔT ≥ 1 K / actual ΔT < 0.3 K | WSE valve and pump | `WSEEnable` | 600 s persistence, 1,200 s minimum on/off, 300 s valve ramp |
| Chilled-water WSE outlet low limit | 13.5 °C | WSE bypass share | PI | Kp 0.2, Ti 600 s |
| Tower leaving water | `T_cw_set` (lowest need of the users) | tower fan speed | PI + 30 s VFD lag | Kp 0.1, Ti 600 s |
| Supply air | 18 °C (electrical room 21 °C) | coil valve | PI | Kp 0.2, Ti 60 s |
| Room air | 27 °C (electrical room 30 °C) | CRAH fan | load feed-forward + PI | Kp 0.05, Ti 900 s |
| Meter power during events | DR target | IT power budget | `DRController` | margin 2 % of the commitment, energy-error gain 1 |

Chilled-water flow split: the load-side flow (`m_crah` + `m_crah_elec` + `m_trim`) is shared among running
chillers by start weights that rise over the soft-load time; a stopped chiller keeps 1 % leakage; the header
bypass carries the difference (`m_bypass` > 0 means return water mixes into the supply).

Tower set point: the smooth minimum of the chiller need (wet bulb + 4 K, clamped to 22–31 °C, only while a
chiller runs), the warm-water WSE need (`T_fws_set` − 2.0 K) and the chilled-water WSE need
(`T_chws_set` − 4.0 K, weighted by the WSE ramp), bounded by 5 °C and 31 °C and filtered (60 s). The chillers see
the condenser water through a smooth 22 °C floor (`T_cd_map`).

## 7 IT cluster and DR controller

`ITCluster` runs every 60 s: completions, arrivals, starts (non-deferrable jobs first in, first out;
deferrable jobs earliest deadline first, admitted only while the projected IT power stays within the budget),
then power capping of running deferrable GPU jobs if the budget is still exceeded (GPU floor 200 W). Server
power follows linear idle-to-maximum curves with load-dependent power-supply efficiency. Its 60 s values are
ramped linearly over the following minute before they reach the plant.

`DRController` records the meter into 30 min settlement slots, computes the "High 4 of 5 + same-day
adjustment" baseline at the start of each event's ramp-down, sets the target (baseline minus commitment, 15 min
ramps), and sends the IT budget = target − non-IT power − margin − energy-error correction, floored at the
all-idle IT power. Strategies: R0 no response (records only), R1 IT budget, R2 R1 plus warm-water set point 32 °C
and chilled-water set point +1 K during the event (with temperature safety limits), R3 R2 plus backlog release
and node reservation after the event. Without events the budget is 1e9 kW and the set points stay at 14 and
30 °C. The paper uses R0, R1 and R2. The class also contains an exploratory strategy `colangelo` that limits
GPU-board power instead of meter power (described in the header of `src/DRController.m`); it was not used in the
paper and `run_platform` does not offer it.

## 8 Chillers

Each chiller has water volumes and heat sources on its own canvas and five signal groups:

1. **Capacity control**: error = (Tchw_out − T_chws_set) × compressor on; PI with reset on stop, output share
   in [0.179, 1]; soft-load rate limit; 3 s compressor lag → `S_ramped_k`.
2. **Operating point**: load ratio u = max(0.8946 × S_ramped, 0.16); normalised and softly clipped surrogate
   inputs (load ratio, evaporator inlet 12–24 °C, condenser inlet 22–36 °C, evaporator flow ratio 0.6–1.8).
3. **Surrogate capacity, power, condenser heat**: fourth-order polynomials of the four inputs; condenser heat =
   capacity + 0.975 × compressor power.
4. **Surrogate refrigerant temperatures**: evaporating, condensing and discharge temperatures (reported only).
5. **Validity flags**: `at_ulo_k` (at the lowest load ratio), `out_env_k` (an input outside the fitted range).

## 9 Rooms

Each room (data hall, electrical room) is a well-mixed air node C_air dT/dt = source + fan heat + envelope +
equipment exchange − coil heat, with C_air = 1.031 MJ/K for the hall (189.8 m² × 4.5 m) and 0.309 MJ/K for the
electrical room. Equipment thermal mass: 30.35 MJ/K (hall) and 5 MJ/K (electrical room), exchanging heat with the
air with a 900 s time constant. Envelope: steady conduction to outdoor air and ground plus constant lighting. The
coil is a dry counterflow ε-NTU exchanger between room air (fan flow) and chilled water (valve flow).

## 10 Changing parameters

There is no separate parameter file: values are in the block dialogs and Fcn expressions. Typical places:

| To change | Where |
|---|---|
| Set points (14 °C, 30 °C) without DR | DR controller block parameters `Tchws0`, `Tfws0` |
| PI gains and limits | the `… v`, `… sat` and `… dI` Fcn blocks of the controller (Kp in `v`, Ki and Ki/Kp in `dI`, limits in `sat`) |
| Constant loop flows | `Controls / Liquid side / C m_tcs`, `C m_fw` |
| Volumes, resistances, initial temperatures | Simscape block dialogs in the loop subsystems |
| Heat-exchanger ratings | `UA …` Fcn expressions (hA values and design flows) |
| Pump heads and efficiency | `Controls / Pump heat and power / F P_pump` and `F Q_pump_*` |
| Staging rules | `Chiller sequencer` block parameters |
| DR options | `DR controller` block parameters, or the `Strategy` and `EventsFile` options of `run_platform` |
| IT fleet and server power | `data/it_hardware.json` |

After editing, run `examples/example_smoke.m`: it reports the deviation from the reference log, which tells
you whether a change has an effect at all.

## 11 Logged signals

`docs/plantlog_columns.csv` lists the 228 columns of `plantlog.csv` (time and 227 signals) with units and
meanings. The Logging subsystem groups the From blocks in the same order.
