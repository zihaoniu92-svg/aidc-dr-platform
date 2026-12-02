# Table S2. Explicit physical scope and modeling boundary exclusions.

| Excluded physical phenomenon | Treatment in platform |
|---|---|
| Pipe-network hydraulics (pressure drops, valve curves) | Mass flows imposed by controlled flow sources; pump power computed from fixed loop heads |
| Moist air and latent cooling | Air-handling coils modeled as dry sensible heat exchangers; indoor humidity not tracked |
| Refrigerant-side transient dynamics | Chillers represented by static polynomial surrogates with a 3 s first-order lag |
| Building envelope thermal mass and solar gain | Steady-state conductive UA model to outdoor dry-bulb and monthly ground temperatures |
| Airflow distribution, hot/cold aisles, local hotspots | One well-mixed air node per room (data hall and electrical room) |
| Individual GPU temperature and thermal throttling | Single lumped chip thermal mass; conservative T<sub>chip,hot</sub> monitored without thermal throttling feedback |
| Grid electricity prices, carbon intensity, voltage | Exogenous to physical plant; DR defined purely by event schedules, commitments, and settlement rules |
| Heat released inside the plant room | Compressor heat share f<sub>loss</sub>, chiller auxiliaries, and pump-motor losses leave the system boundary |
| Other climates and air-cooled topologies | Not modeled; Tokyo and the warm-water liquid-cooled topology only (other sites need re-sizing with the chain of Table S5) |
