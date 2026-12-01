# Table S4. Provenance, evidence strength, literature ranges, and sensitivity impact of influential model parameters.

| Parameter | Base value (range) | Basis / literature range | Strength | ΔPUE impact |
|---|---|---|---|---|
| IT equipment and workload |  |  |  |  |
| GPU fleet size | 256 nodes / 2,048 GPUs | Scaled from 2,288-GPU Seren cluster | Assumption | Sets scale |
| GPU activity & minute multiplier | Class NNLS; 72.5–700 W | Calibrated/validated on Seren DCGM telemetry | Measured | Fixed (validated) |
| Cold-plate capture (GPU / CPU) | 0.90 / 0.85 (0.85–0.98 / 0.80–0.95) | ~75% whole-node capture (Lenovo 8-GPU spec); component split assumed | Mfr. / Assump. | -0.0032 / +0.0020 |
| Deferrable job rule | Training/eval, ≥60 min | Workload semantics; 74–88% of GPU·h | Assumption | Governs DR headroom |
| Deadline slack multipliers | 2.0 (def.) / 1.1 (non-def.); ≥300 s | Multipliers from DCcluster-Opt; 300 s floor assumed | Literature / Assump. | Governs SLA violations |
| GPU capping floor | 200 W/GPU | H100 power-cap sweep lower bound (Mayr et al., 2026) | Literature | Governs 550 kW cap |
| Capping throughput curve | 200–700 W → 9.7–30.3k tok/s | Measured H100 LLaMA 3 8B pre-training (Mayr et al., 2026, Table 4) | Literature | Governs capping loss |
| Design temperatures and thermal plant |  |  |  |  |
| Design wet-bulb (0.4%) | 27.0°C (31.4°C DB) | Tokyo TMYx 2011–2025 statistical summary | Standard data | Fixed design |
| Warm-water supply/return | 30 / 40°C | Within ASHRAE W32 class (≤32°C) | Guideline | Design choice |
| Chilled-water supply/return | 14 / 20°C | Elevated chilled-water design | Assumption | Design choice |
| Cooling-tower approach | 4 K (3–6 K) | Lei & Masanet (2020): 2.8–6.7°C | Literature | -0.0049 / +0.0113 |
| WSE approach (WW / CHW) | 2 K / 4 K | Lei & Masanet (2020): 1.7–2.8°C; 2 K inside, 4 K above | Assumption | Not tested |
| Tower set-point offset (CHW WSE on) | 4 K (2 K tested) | Platform control choice | Assumption | -0.0015 |
| Data hall / elec. room setpoint | 27°C / 30°C | ASHRAE recommended inlet 18–27°C | Guideline | Design choice |
| Chiller count and margin | 3 duty + 1 standby, 1.10 margin (570.1 kW each) | Platform design choice | Assumption | Not tested |
| Chiller performance map | 4th-order surrogate (compressor power ±10%) | Component-model performance map (construction described in the paper) | Mfr. + physics | ±0.0028 |
| Electrical losses, auxiliaries, and water |  |  |  |  |
| UPS efficiency curve | 94.5–96.8% (±1 pt) | Anchored to ENERGY STAR v2.0; Lei & Masanet (2020): 90–99% | Standard / Assump. | -0.0115 / +0.0119 |
| Distribution loss | 1.0% of IT (0.5–2.0%) | Lei & Masanet (2020): 0–2% | Literature / Assump. | -0.0054 / +0.0109 |
| Pump heads (TCS/WW/CHW/CW) | 250 / 150 / 200 / 150 kPa (±30%) | TCS from DCOPTEST; others assumed | Literature / Assump. | ±0.0096 |
| Pump efficiency | 0.70 (0.60–0.80) | DCOPTEST | Literature | -0.0040 / +0.0053 |
| Tower-fan specific power | 0.0148 kW/kW (±30%) | About 5% more fan power than the ASHRAE 90.1 open-tower limit allows (secondary source; different rating conditions) | Standard check | ±0.0066 |
| Coil-fan specific power | 0.0197 kW/kW (±30%) | Design selection | Assumption | ±0.0013 |
| Tower COC / drift rate | 4 / 0.005% | U.S. FEMP (2–4+) and U.S. EPA WaterSense (≤0.005%) | Guideline | Water only (1.53–1.91 L/kWh) |
| Demand-response rules |  |  |  |  |
| Event duration, notice, cap | 3 h; ≥3 h notice; 1/day, 12/yr | OCCTO FY2026 capacity-market manual | Official rule | Program boundary |
| Settlement baseline | High 4 of 5 + same-day adj. | OCCTO FY2026 manual Section 2.2.2.1; ERAB guideline | Official rule (wording to be rechecked against the final manual) | Governs Δ P_set |
