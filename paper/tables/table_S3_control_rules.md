# Table S3. Plant supervisory control rules: mode, criterion, and threshold.

| Mode | Criterion | Threshold |
|---|---|---|
| First chiller on | Residual temperature difference after chilled-water WSE, T_ev,in-T_chws,set | >0.3 K for 120 s |
| Add chillers | Required units ⌈ Q_res/(0.90 Q_nom)⌉ exceed running units | For 120 s |
| Remove one chiller | Running units exceed ⌈ Q_res/(0.75 Q_nom)⌉ | For 900 s; min. run 1,800 s, lockout 1,200 s |
| Last chiller off | Residual temperature difference | <0.1 K for 900 s |
| Standby chiller | Duty chiller trip only | Immediate |
| Warm-water WSE | Always enabled; bypass prevents supply below 29°C | PI (K_p=0.2 K^-1, T_i=600 s) |
| Trim mixing | Warm-water supply above setpoint | PI, 0–16.14 kg/s |
| Chilled-water WSE on | T_chw,in-(T_wb+4 K+4 K)≥1 K | For 600 s; 1,200 s since last switch |
| Chilled-water WSE off | T_chw,in-T_cws<0.3 K | For 600 s; 1,200 s since last switch |
| Tower setpoint | Lower of chiller need clamp(T_wb+4 K,22,31)°C and active WSE need | 60 s filter; fan PI |
| Condenser floor | Condenser inlet temperature seen by chiller surrogate | ≥22°C |
| Coil valve and fan | Supply-air and room air temperatures | PI with load feed-forward |
