# Changelog

## 1.0.1 (2026-12-03)

The model, the MATLAB System classes and the results of the model are unchanged; the smoke case still reproduces
the reference log.

- `paper/`: figures, plotting data and tables updated to the submitted manuscript. Data figures are now numbered
  Figs. 4–10 (Figs. 1–3 of the paper are drawings); figure labels use American spelling; Fig. S5 parameter names
  follow Table S8; Fig. S6 labels give the reference numbers of the supplementary material; Table S12 added;
  Tables S3, S4 and S6 follow the corrected manuscript text.
- The example job table moved from `data/jobs/p2_dr/` to `data/jobs/example/` (defaults of `run_platform`, the job
  and activity file parameters of the scheduler block in the model, and the documentation follow).
- `CITATION.cff`: release date and repository address added. README: citation text and this changelog.
- `docs/MODEL_REFERENCE.md`: notes that the paper uses strategies R0–R2 and that the exploratory `colangelo`
  option of `DRController` is not used.
- `run_platform` help: the example runs 26 days, as in the README.

## 1.0.0 (2026-12-01)

First public version.
