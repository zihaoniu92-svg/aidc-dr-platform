# Table S7. Workload job tables, mapped source weeks, and SHA-256 checksums of jobs.csv.

| Job table | Period / role | Source Monday of first event week (2023)<sup>a</sup> | SHA-256 checksum (jobs.csv) |
|---|---|---|---|
| Annual base | Typical year (52 wk) | 20 Mar | 89e13114bc8746a2b3831bf0ab0c0256dd55f7bcedc6e868530ddc16ca64b404 |
| A | Heat wave, state A | 26 Jun | 6bd7eef1e6268a875e9e7a91945fba4de982f8e476c090aff1e762ac4ac595f1 |
| B | Heat wave, state B | 24 Jul | 1c5e7e5c556a54e0625b8986dca09cfcbe21f57d131f4cee4cc0c13cd61948a2 |
| C | Heat wave, state C | 3 Apr | e6131557767495be07d439c1166f24fa2bccb5f75b9743f41c5f0a488ecbc1cd |
| D | Heat wave, state D | 1 May | a52413baa887cbcbde4036de865c6fd0d350cafc95d704617ef5333da93d0a80 |
| E | Heat wave, state E | 29 May | c1b39f44837a2480dd5f082b97d3717a05a7962e3e8e3d58b9c7a98e95a47b95 |
| A | Cold snap, state A | 26 Jun | d8ca9d6c03e299500536955af4941d02cf12e10fe71bde5e95692f06c70dc57d |
| B | Cold snap, state B | 24 Jul | 5544f4e64e0d3d3b7ce464170a87a989a49a60a469f8ede82d2454c3e51e7b2b |
| C | Cold snap, state C | 3 Apr | 2e62a0909f03b70de3757a8cdf37630ded3c982b85e3fd4ab7c8e1b7c31a761c |
| D | Cold snap, state D | 1 May | fd139641e6bb736e1264b6c0dfca6642f5940b1f8d0b90d7b8c855a6b06f90b9 |
| E | Cold snap, state E | 29 May | bc19631ed5dc1b80d6055d772ecacab086762f881ce6163d020ed76f30c5860b |

Note: <sup>a</sup>For the annual base table, the source Monday mapped to the first statistics week (the typical year has no events). Each job table includes a two-week (336 h) warm-up period without a power budget preceding the statistics window, which corresponds to the option WarmupDays = 14 of run_platform.m [S1]. The job tables are not included in the repository because of their size; the checksums identify the files used, and the repository provides an example job table in the same format.
