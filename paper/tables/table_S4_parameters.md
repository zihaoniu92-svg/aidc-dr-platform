# Table S4. Provenance, evidence strength, literature ranges, and sensitivity impact of influential model parameters.

| Parameter | Base value (range) | Basis / literature range | Strength | ΔPUE impact |
|---|---|---|---|---|
| **IT equipment and workload** |  |  |  |  |
| GPU fleet size | 256 nodes / 2,048 GPUs | Scaled from 2,288-GPU Seren cluster [S2] | Assumption | Sets scale |
| GPU activity & minute multiplier | Class activity (NNLS); 72.5–700 W | Calibrated/validated on Seren GPU telemetry [S2] | Measured | Fixed (validated) |
| Cold-plate capture (GPU / CPU) | 0.90 / 0.85 (0.85–0.98 / 0.80–0.95) | Up to 75% of server heat to warm water in an 8-GPU H100 server [S10]; component split assumed | Mfr. / Assump. | −0.0032 / +0.0020 |
| Deferrable job rule | Training/eval, ≥60 min | Workload semantics; 74–88% of GPU·h | Assumption | Governs DR headroom |
| Deadline slack multipliers | 2.0 (def.) / 1.1 (non-def.); ≥300 s | Multipliers from DCcluster-Opt [S3]; 300 s floor assumed | Literature / Assump. | Governs SLA violations |
| GPU capping floor | 200 W/GPU | H100 power-cap sweep lower bound (Mayr et al. [S11]) | Literature | Governs 550 kW cap |
| Capping throughput curve | 200–700 W → 9.7–30.3k tok/s | Measured H100 LLaMA 3 8B pre-training (Mayr et al. [S11], Table 4) | Literature | Governs capping loss |
| **Design temperatures and thermal plant** |  |  |  |  |
| Design wet-bulb (0.4%) | 27.0 °C (31.4 °C DB) | Tokyo TMYx 2011–2025 statistical summary [S12] | Standard data | Fixed design |
| Warm-water supply/return | 30 / 40 °C | Within ASHRAE W32 class (≤32 °C supply) [S13] | Guideline | Design choice |
| Chilled-water supply/return | 14 / 20 °C | Elevated chilled-water design | Assumption | Design choice |
| Cooling-tower approach | 4 K (3–6 K) | Lei & Masanet [S9]: 2.8–6.7 °C | Literature | −0.0049 / +0.0113 |
| WSE approach (WW / CHW) | 2 K / 4 K | Lei & Masanet [S9]: 1.7–2.8 °C; 2 K inside, 4 K above | Assumption | Not tested |
| Tower setpoint offset (CHW WSE on) | 4 K (2 K tested) | Platform control choice | Assumption | −0.0015 |
| Data hall / elec. room setpoint | 27 °C / 30 °C | ASHRAE recommended inlet 18–27 °C [S13] | Guideline | Design choice |
| Chiller count and margin | 3 duty + 1 standby, 1.10 margin (570.1 kW each) | Platform design choice | Assumption | Not tested |
| Chiller performance map | 4th-order surrogate (compressor power ±10%) | Component-model performance map (construction described in the paper) | Mfr. + physics | ±0.0028 |
| **Electrical losses, auxiliaries, and water** |  |  |  |  |
| UPS efficiency curve | 94.5–96.8% (±1 pt) | Shape assumed; 25/50/75% load-weighted mean 96.1%, the ENERGY STAR v2.0 minimum for a 0.4 MW double-conversion UPS (97.1% for a 2.4 MW unit, matched by the +1 pt variant) [S6]; Lei & Masanet [S9]: 90–99% | Standard / Assump. | −0.0115 / +0.0119 |
| Distribution loss | 1.0% of IT (0.5–2.0%) | Lei & Masanet [S9]: 0–2% | Literature / Assump. | −0.0054 / +0.0109 |
| Pump heads (TCS/WW/CHW/CW) | 250 / 150 / 200 / 150 kPa (±30%) | TCS from DCOPTEST [S5]; others assumed | Literature / Assump. | ±0.0096 |
| Pump efficiency | 0.70 (0.60–0.80) | DCOPTEST [S5] | Literature | −0.0040 / +0.0053 |
| Tower-fan specific power | 0.0148 kW/kW (±30%) | About 17% more fan power per kW of heat than the ASHRAE 90.1 minimum for open axial-fan towers implies (40.2 gpm/hp at 35/29.4/23.9 °C; motor nameplate basis) [S16]; rating conditions differ | Standard check | ±0.0066 |
| Coil-fan specific power | 0.0197 kW/kW (±30%) | Design selection | Assumption | ±0.0013 |
| Tower COC / drift rate | 4 / 0.005% | Typically 2–4 cycles; modern drift eliminators  < 0.005% of tower flow (U.S. EPA WaterSense at Work [S17]); the model uses the drift bound | Guideline | Water only (1.53–1.91 L/kWh) |
| **Demand-response rules** |  |  |  |  |
| Event duration, notice, cap | 3 h; ≥3 h notice; weekdays 09:00–20:00; 1/day, 12/yr assessed | OCCTO FY2026 capacity-market manual [S7], Section 1.5 | Official rule | Program boundary |
| Settlement baseline | High 4 of 5 + same-day adj. (5–2 h before the event) | OCCTO FY2026 manual [S7], Section 2.2.2.1; ERAB guideline [S8]; adjustment window [S18] | Official rule | Governs ΔP<sub>set</sub> |

Note: TCS, technology cooling system (cold-plate coolant loop); WW, warm water; CHW, chilled water; CW, cooling-tower water; WSE, water-side economizer; DB, dry bulb; COC, cycles of concentration; NNLS, non-negative least squares.
