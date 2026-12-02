# Table S1. Summary of platform sub-models.

| Sub-model | Modeling approach | Resolution | Parameter provenance and check |
|---|---|---|---|
| Job trace | AcmeTrace Seren [S2] scaled to 2,048 GPUs; weekly cyclic resampling from 20-week pool | Job level | Public dataset (CC BY 4.0); job-table checksums in Table S7 |
| Scheduler | FIFO (non-deferrable), EDF (deferrable), whole GPUs on the best-fitting 8-GPU node, budget admission, and capping | 60 s | Slack multipliers from DCcluster-Opt [S3]; MATLAB–Python agreement ( < 10<sup>−12</sup> kW) |
| IT power | Class activity (non-negative least squares fit to Seren telemetry), warm-up weight, minute multiplier; power-supply efficiency; cold-plate capture | 60 s, linear ramp to plant | Validated against measured cluster (Fig. 4 of main text) |
| Chip and cold plates | Lumped thermal capacitance and conductance | Continuous | Derived from GPU thermal resistance and design ΔT |
| Liquid loops and WSEs | Simscape thermal-liquid networks; inter-network heat as paired heat-flow sources | Continuous | Energy closure ≤0.2% |
| Rooms and coils | Single well-mixed air node + equipment thermal mass per room; dry coils | Continuous | Room heat balance ≤0.03% |
| Chillers | Fourth-order polynomial surrogate of component-model map; start delay, soft loading, 3 s lag | Continuous | Map fit and manufacturer ratings (Table 4 of main text) |
| Cooling tower | Simscape Fluids counterflow tower; variable-frequency drive (VFD) + motor efficiency curve | Continuous | Sizing chain; VFD efficiency from U.S. DOE data [S4], motor assumed |
| Pumps and electrical | Imposed flow sources at fixed head; load-dependent UPS curve; 1% distribution loss | Continuous | Partly DCOPTEST [S5] / ENERGY STAR [S6]; sensitivity (Fig. S5) |
| Plant controls | Continuous anti-windup PI loops and 60 s discrete staging/WSE rules | Continuous / 60 s | Assumed thresholds; verified in 8 soundness tests |
| DR controller | High 4 of 5 + same-day adjustment baseline, meter target, IT power budget | 60 s; 30 min slots | Japanese capacity-market manual (FY2026) [S7] and ERAB guideline [S8]; checked against an independent Python implementation |
