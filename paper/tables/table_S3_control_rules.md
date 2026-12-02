# Table S3. Plant supervisory control rules and local control loops: mode, criterion, and threshold or controller setting.

| Mode | Criterion | Threshold |
|---|---|---|
| First chiller on | Residual temperature difference after chilled-water WSE, T<sub>ev,in</sub> − T<sub>chws,set</sub> | > 0.3 K for 120 s |
| Add chillers | Required units ⌈Q<sub>res</sub>/(0.90 Q<sub>nom</sub>)⌉ exceed running units | For 120 s |
| Remove one chiller | Running units exceed ⌈Q<sub>res</sub>/(0.75 Q<sub>nom</sub>)⌉ | For 900 s; min. run 1,800 s, lockout 1,200 s |
| Last chiller off | Residual temperature difference | < 0.1 K for 900 s |
| Standby chiller | Duty chiller trip only | Immediate |
| Chiller capacity | Each running chiller holds its outlet at T<sub>chws,set</sub> (14 °C; R2: +1 K) | PI (K<sub>p</sub> = 0.05 K<sup>−1</sup>, K<sub>i</sub> = 0.002 K<sup>−1</sup> s<sup>−1</sup>); 300 s soft loading |
| Warm-water WSE | Always enabled; bypass prevents supply below 29 °C | PI (K<sub>p</sub> = 0.2 K<sup>−1</sup>, T<sub>i</sub> = 600 s) |
| Trim mixing | Warm-water supply above T<sub>fws,set</sub> (30 °C; R2: 32 °C) | PI (K<sub>p</sub> = 1.0 kg s<sup>−1</sup> K<sup>−1</sup>, T<sub>i</sub> = 120 s), 0–16.14 kg/s |
| Chilled-water WSE on | T<sub>chw,in</sub> − (T<sub>wb</sub> + 4 K + 4 K) ≥ 1 K | For 600 s; 1,200 s since last switch |
| Chilled-water WSE off | T<sub>chw,in</sub> − T<sub>cws</sub> < 0.3 K | For 600 s; 1,200 s since last switch |
| Chilled-water WSE floor | Bypass prevents WSE outlet below 13.5 °C | PI (K<sub>p</sub> = 0.2 K<sup>−1</sup>, T<sub>i</sub> = 600 s) |
| Tower setpoint | Lowest requirement of the chillers, clamp(T<sub>wb</sub> + 4 K,22,31) °C (when running); the warm-water WSE, T<sub>fws,set</sub> − 2 K; and the chilled-water WSE, T<sub>chws,set</sub> − 4 K (when on); limited to 5–31 °C | 60 s filter; fan PI (K<sub>p</sub> = 0.1 K<sup>−1</sup>, T<sub>i</sub> = 600 s) |
| Condenser floor | Condenser inlet temperature seen by chiller surrogate | ≥22 °C |
| Coil valve | Supply air at 18 °C (electrical room 21 °C) | PI (K<sub>p</sub> = 0.2 K<sup>−1</sup>, T<sub>i</sub> = 60 s) |
| Coil fan | Room air at 27 °C (electrical room 30 °C) | Load feed-forward + PI (K<sub>p</sub> = 0.05 K<sup>−1</sup>, T<sub>i</sub> = 900 s) |
