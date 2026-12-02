# Table S10. Extended demand-response performance and service-level metrics by period and variant.

| Period | Variant | Events (×5 tbl) | Slot share | Fac./IT ratio | New def. viol. (%) | New non-def. viol. (%) | Min on-time GPU·h (%) | Max def. delay (h) | Max backlog clear (h) | Net energy saved (kWh) |
|---|---|---|---|---|---|---|---|---|---|---|
| Heat wave | R1 236 | 20 | 0.92 | 1.099 | 79 (4.30) | 3 (0.002) | 97.4 | 3.35 | 0.27 | 1,414 |
|  | R1 393 | 20 | 0.78 | 1.093 | 84 (4.57) | 3 (0.002) | 97.4 | 3.43 | 0.35 | 1,322 |
|  | R1 550 | 20 | 0.53 | 1.092 | 88 (4.79) | 74 (0.049) | 97.4 | 3.47 | 0.35 | 1,429 |
|  | R2 236 | 20 | 0.92 | 1.241 | 69 (3.75) | 0 (0.000) | 97.4 | 3.33 | 0.25 | 1,584 |
| Cold snap | R1 236 | 35 | 0.89 | 1.054 | 65 (1.70) | 228 (0.103) | 98.0 | 3.37 | 0.25 | 1,944 |
|  | R1 393 | 35 | 0.74 | 1.051 | 104 (2.72) | 251 (0.113) | 97.4 | 3.37 | 0.25 | 2,579 |
|  | R1 550 | 35 | 0.50 | 1.041 | 141 (3.69) | 220 (0.099) | 97.4 | 4.82 | 0.85 | 2,019 |
|  | R2 236 | 35 | 0.89 | 1.056 | 65 (1.70) | 228 (0.103) | 98.0 | 3.37 | 0.25 | 1,951 |

Note: Slot share: total compliant 30 min slots divided by total event slots (120 heat wave; 210 cold snap). Fac./IT ratio: median over all event × table cases (20 / 35); net energy saved: median over the five job tables of per-run sums across all events; both from the minute logs of the runs (plantlog.csv). Violation totals and shares (percentage of event-day arrivals: 1,839 deferrable / 152,318 non-deferrable in heat wave; 3,819 / 222,197 in cold snap), minimum on-time deferrable GPU·h share, maximum deferrable start delay, and maximum backlog clearing time are computed from the job records (job_starts.csv) and minute logs of the runs; all backlogs cleared within 1 h after the event.
