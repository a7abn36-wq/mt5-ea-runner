# What every backtest run leaves behind

`backtest.yml` writes these next to each other, for the run's `tag`, and uploads
them as the run's artifact (`tester-<tag>-<run_id>`):

| file | what it holds |
| --- | --- |
| `rpt_<tag>.htm` | the tester's own report (kept in the runner, not uploaded) |
| `report_<tag>.json` | parsed headline results, settings, by-year and by-side totals |
| `deals_<tag>.csv` | every deal exactly as the report lists it: time, deal, type, direction, volume, price, commission, swap, profit, balance |
| `trades_<tag>.csv` | one row per closed trade: entry and exit time and price, volume, gross profit, commission, swap, net profit, duration |
| `run_<tag>.json` | the run record: configuration, counts, sums, and the check that the trades add up to the report's total net profit |
| `runs/index.jsonl` | one line per run, committed back to this repo by the run itself |

`trades_<tag>.csv` pairs each exit with its entry FIFO within the side, which is
exact on a netting account and the standard reconstruction on a hedging one.
`deals_<tag>.csv` stays the raw ground truth.

A run whose report has trades but whose deals cannot be paired fails the
`Pair every deal into a trade and write the run record` step, so a silent gap
cannot pass as a result.

Artifacts on a public repository are kept 90 days; `runs/index.jsonl` is kept
in git permanently.
