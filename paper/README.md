# Figures and tables of the paper

This folder holds the data figures and tables of the paper as they appear in the submitted manuscript and its supplementary material. Figures are given as PDF with embedded fonts and as PNG at 600 dpi. `figure_data/` holds the values plotted in each figure, and the `*_numbers.json` files hold the numbers quoted in the text and captions; `figS_supp_numbers.json` and `figS_dr_misc_numbers.json` hold further numbers quoted in the supplementary notes. `figures/figures.json` lists the figure number, section and size of each figure.

Figures 1–3 of the paper (platform architecture, cooling-system topology, and workload and IT power model) are drawings and are not included. Tables 2–5, S1–S8 and S10–S12 are given in Markdown; the literature comparison tables (1 and S9) are not included. Numbers in square brackets, such as [31] or [S2], refer to the reference lists of the paper and of its supplementary material.

| Figure | Files | Plotting data |
|---|---|---|
| Fig. 4 | `fig_it_validation.pdf`, `fig_it_validation.png` | `fig_it_validation_hourly.csv`, `fig_it_validation_numbers.json`, `fig_it_validation_steps.csv` |
| Fig. 5 | `fig_typical_year.pdf`, `fig_typical_year.png` | `fig_typical_year_daily.csv`, `fig_typical_year_monthly.csv`, `fig_typical_year_nonit.csv`, `fig_typical_year_numbers.json`, `fig_typical_year_s5_monthly.csv` |
| Fig. 6 | `fig_event_days.pdf`, `fig_event_days.png` | `fig_event_days.csv`, `fig_event_days_numbers.json` |
| Fig. 7 | `fig_headroom_limit.pdf`, `fig_headroom_limit.png` | `fig_headroom_limit_a.csv`, `fig_headroom_limit_b.csv`, `fig_headroom_limit_numbers.json` |
| Fig. 8 | `fig_compute_vs_cooling.pdf`, `fig_compute_vs_cooling.png` | `fig_compute_vs_cooling_a.csv`, `fig_compute_vs_cooling_b.csv`, `fig_compute_vs_cooling_numbers.json` |
| Fig. 9 | `fig_baseline.pdf`, `fig_baseline.png` | `fig_baseline_a.csv`, `fig_baseline_b.csv`, `fig_baseline_numbers.json` |
| Fig. 10 | `fig_service_rebound.pdf`, `fig_service_rebound.png` | `fig_service_rebound_ab.csv`, `fig_service_rebound_c.csv`, `fig_service_rebound_numbers.json`, `fig_service_rebound_sla_grid.csv`, `fig_service_rebound_sla_numbers.json`, `fig_service_rebound_sla_shares.csv` |
| Fig. S1 | `figS_chiller_surrogate.pdf`, `figS_chiller_surrogate.png` | `figS_chiller_surrogate.csv`, `figS_chiller_surrogate_numbers.json` |
| Fig. S2 | `figS_chiller_margin.pdf`, `figS_chiller_margin.png` | `figS_chiller_margin.csv` |
| Fig. S3 | `figS_plant_temps.pdf`, `figS_plant_temps.png` | `figS_plant_temps.csv` |
| Fig. S4 | `figS_r2_temps.pdf`, `figS_r2_temps.png` | `figS_r2_temps.csv` |
| Fig. S5 | `figS_tornado.pdf`, `figS_tornado.png` | `figS_tornado.csv`, `figS_tornado_joint.csv`, `figS_tornado_joint_numbers.json` |
| Fig. S6 | `figS_pue_literature.pdf`, `figS_pue_literature.png` | `figS_pue_literature.csv`, `figS_cooling_ratio_literature.csv` |
| Fig. S7 | `figS_consecutive_events.pdf`, `figS_consecutive_events.png` | `figS_consecutive_events.csv` |
| Fig. S8 | `figS_slot_compliance.pdf`, `figS_slot_compliance.png` | `figS_slot_compliance.csv` |
| Fig. S9 | `figS_service_cost.pdf`, `figS_service_cost.png` | – |

| Table | Title |
|---|---|
| Table 2 | [Design parameters of the Tokyo reference AI data center.](tables/table_2_design.md) |
| Table 3 | [Simulation layers and cases.](tables/table_3_cases.md) |
| Table 4 | [Summary of IT and plant model verification.](tables/table_4_verification.md) |
| Table 5 | [Demand-response results by strategy and commitment (median and range across events × job tables).](tables/table_5_dr_results.md) |
| Table S1 | [Summary of platform sub-models.](tables/table_S1_submodels.md) |
| Table S2 | [Explicit physical scope and modeling boundary exclusions.](tables/table_S2_boundaries.md) |
| Table S3 | [Plant supervisory control rules and local control loops: mode, criterion, and threshold or controller setting.](tables/table_S3_control_rules.md) |
| Table S4 | [Provenance, evidence strength, literature ranges, and sensitivity impact of influential model parameters.](tables/table_S4_parameters.md) |
| Table S5 | [Design-day sizing chain for the Tokyo reference facility (design wet-bulb 27.0 °C).](tables/table_S5_sizing.md) |
| Table S6 | [Tokyo grid-stress events: official records and simulated DR windows.](tables/table_S6_events.md) |
| Table S7 | [Workload job tables, mapped source weeks, and SHA-256 checksums of jobs.csv.](tables/table_S7_job_tables.md) |
| Table S8 | [Sensitivity parameters, evaluation methods, and resulting annual PUE shifts.](tables/table_S8_sensitivity.md) |
| Table S10 | [Extended demand-response performance and service-level metrics by period and variant.](tables/table_S10_dr_extended.md) |
| Table S11 | [Attribution of new deadline violations among deferrable jobs across all 40 DR runs.](tables/table_S11_violation_causes.md) |
| Table S12 | [Decomposition of the settlement baseline error on event days into a response-independent forecast error and the feedback of earlier responses.](tables/table_S12_baseline_feedback.md) |
