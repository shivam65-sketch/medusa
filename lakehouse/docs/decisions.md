# Decisions

[← Lakehouse home](../README.md)

Architecture decision records (ADRs): one entry per significant choice. Each says what was
decided, why, and what it costs. An accepted decision isn't edited later; if it changes, a new
entry replaces it and the old one is marked *Superseded*.

| # | Decision | Status |
|---|---|---|
| 001 | [Build the lakehouse inside the MEDUSA repository](#adr-001-build-the-lakehouse-inside-the-medusa-repository) | Accepted |
| 002 | [Databricks Free Edition as the lakehouse](#adr-002-databricks-free-edition-as-the-lakehouse) | Accepted |
| 003 | [Download outside Databricks, with GitHub Actions](#adr-003-download-outside-databricks-with-github-actions) | Accepted |
| 004 | [Use Binance's archive files, not its API](#adr-004-use-binances-archive-files-not-its-api) | Accepted |
| 005 | [Store landing files as gzipped CSV](#adr-005-store-landing-files-as-gzipped-csv) | Accepted |
| 006 | [DDL as numbered, re-runnable files](#adr-006-ddl-as-numbered-re-runnable-files) | Accepted |
| 007 | [Deploy with a Databricks Asset Bundle](#adr-007-deploy-with-a-databricks-asset-bundle) | Accepted |
| 008 | [Personal access tokens for authentication](#adr-008-personal-access-tokens-for-authentication) | Accepted |
| 009 | [Bronze keeps every column as text](#adr-009-bronze-keeps-every-column-as-text) | Accepted |
| 010 | [Lakeflow pipeline for bronze, dbt for silver and gold](#adr-010-lakeflow-pipeline-for-bronze-dbt-for-silver-and-gold) | Accepted |
| 011 | [Keep 1-minute candles for a limited time](#adr-011-keep-1-minute-candles-for-a-limited-time) | Accepted |
| 012 | [Tools left out on purpose](#adr-012-tools-left-out-on-purpose) | Accepted |
| 013 | [Serve the public dashboard from a daily copy](#adr-013-serve-the-public-dashboard-from-a-daily-copy) | Accepted; "public" superseded by ADR-025 |
| 014 | [DOUBLE, not DECIMAL, for prices and volumes](#adr-014-double-not-decimal-for-prices-and-volumes) | Accepted |
| 015 | [Liquid clustering instead of partitions](#adr-015-liquid-clustering-instead-of-partitions) | Accepted |
| 016 | [Coin history from the candles, with a grace period](#adr-016-coin-history-from-the-candles-with-a-grace-period) | Accepted; status rule superseded by ADR-018 |
| 017 | [Orchestrate the daily chain in GitHub Actions](#adr-017-orchestrate-the-daily-chain-in-github-actions) | Accepted |
| 018 | [A coin trades only if it has trades](#adr-018-a-coin-trades-only-if-it-has-trades) | Accepted |
| 019 | [Hourly candles follow the exchange's definition](#adr-019-hourly-candles-follow-the-exchanges-definition) | Accepted |
| 020 | [Long history from Binance's monthly hourly files](#adr-020-long-history-from-binances-monthly-hourly-files) | Accepted |
| 021 | [Load a day only after Binance has finished publishing it](#adr-021-load-a-day-only-after-binance-has-finished-publishing-it) | Accepted; replaces the 06:00 UTC time in ADR-003 |
| 022 | [Judge the evidence by days and on held-back years](#adr-022-judge-the-evidence-by-days-and-on-held-back-years) | Accepted |
| 023 | [Re-check loaded days against Binance for a week](#adr-023-re-check-loaded-days-against-binance-for-a-week) | Accepted; amended 2026-12-08 and 2026-12-16 |
| 024 | [A write-only endpoint for the serving copy](#adr-024-a-write-only-endpoint-for-the-serving-copy) | Accepted; builds ADR-013 |
| 025 | [The scanner is for signed-in accounts](#adr-025-the-scanner-is-for-signed-in-accounts) | Accepted; replaces "public" in ADR-013; caching superseded by ADR-026 |
| 026 | [The scanner's answer is kept ready-made in Workers KV](#adr-026-the-scanners-answer-is-kept-ready-made-in-workers-kv) | Accepted; replaces the caching in ADR-025 |
| 027 | [The live layer runs in each browser](#adr-027-the-live-layer-runs-in-each-browser) | Accepted |
| 028 | [Every number is a SQL query, run in the browser](#adr-028-every-number-is-a-sql-query-run-in-the-browser) | Accepted; where the definitions are kept: ADR-029 |
| 029 | [Metric definitions are kept in Databricks and published with the data](#adr-029-metric-definitions-are-kept-in-databricks-and-published-with-the-data) | Accepted; how edits reach it: ADR-031 |
| 030 | [Each number's calculation runs in its own window, with the filter's values in the SQL](#adr-030-each-numbers-calculation-runs-in-its-own-window-with-the-filters-values-in-the-sql) | Accepted |
| 031 | [Edits are saved to Databricks by MEDUSA's server, as shared or personal versions](#adr-031-edits-are-saved-to-databricks-by-medusas-server-as-shared-or-personal-versions) | Accepted |
| 032 | [One catalog per kind of data, described and tagged in place, no renames](#adr-032-one-catalog-per-kind-of-data-described-and-tagged-in-place-no-renames) | Accepted |
| 033 | [Operations logs: append-only tables in Databricks, filled from GitHub and MEDUSA](#adr-033-operations-logs-append-only-tables-in-databricks-filled-from-github-and-medusa) | Accepted |

---

## ADR-001: Build the lakehouse inside the MEDUSA repository

**Status:** Accepted, 2026-10-20

**Context:** MEDUSA is an existing trading journal and backtesting app on Cloudflare. Its own
trading data is far too small to justify a data pipeline; market data for every coin is not.

**Decision:** The lakehouse lives in `lakehouse/` in the MEDUSA repository, as MEDUSA's market data
platform, instead of in a separate repository.

**Consequences:** One project tells one story (app + data platform). Cloudflare only deploys `src/`
and `public/`, so nothing in `lakehouse/` reaches the website. The lakehouse needs its own
`.gitignore` (MEDUSA tracks a `.zip` file, so a repository-wide `*.zip` rule would be wrong), and
the workflow must sit at the repository root in `.github/workflows/`.

## ADR-002: Databricks Free Edition as the lakehouse

**Status:** Accepted, 2026-10-20

**Context:** The platform needs storage that keeps history, SQL compute, scheduled pipelines and
dashboards, at no cost, with no expiry date (trials of other warehouses end after 30–60 days).

**Decision:** Databricks Free Edition: Unity Catalog, Delta tables, serverless pipelines, jobs, a
SQL warehouse, AI/BI dashboards and Genie.

**Consequences:** Real lakehouse tooling, but inside Free Edition's limits (see
[Architecture](architecture.md#free-edition-limits-that-shaped-the-design)): serverless only, one
small warehouse, one active pipeline per type, a daily fair-use quota, restricted internet access,
non-commercial use.

## ADR-003: Download outside Databricks, with GitHub Actions

**Status:** Accepted, 2026-10-20

**Context:** Free Edition only allows internet access to a limited set of trusted sites, so a
Databricks job can't be relied on to fetch files from Binance. A Cloudflare Worker gets 10 ms of
CPU per request, too little to unzip and move hundreds of files.

**Decision:** A GitHub Actions workflow downloads, checks and uploads the files every day at
06:00 UTC. It's free for public repositories and runs for minutes if needed.

**Consequences:** Two systems take part in each daily run (GitHub, then Databricks). Credentials for
Databricks are stored as GitHub secrets. GitHub pauses scheduled workflows in public repositories
after 60 days without commits, so that needs watching.

## ADR-004: Use Binance's archive files, not its API

**Status:** Accepted, 2026-10-20

**Context:** Binance's futures API refuses requests from some countries, including the US, where
GitHub's servers mostly are. The archive at data.binance.vision is plain file hosting, publishes a
SHA-256 checksum next to every file, and lists its own folders.

**Decision:** All data comes from the archive's daily files. The coin list comes from the archive's
own folder listing.

**Consequences:** No API key and no country blocking. Data arrives once a day, a few hours after
midnight UTC. Funding rates are only published as monthly files, so they will arrive late and be
merged in when each month's file appears.

## ADR-005: Store landing files as gzipped CSV

**Status:** Accepted, 2026-10-20

**Context:** Binance publishes each file as a `.zip`. Databricks' file reader can't read `.zip`,
but reads `.csv.gz` directly.

**Decision:** The downloader verifies the zip's checksum, takes the CSV out and stores it gzipped,
in Hive-style folders: `<dataset>/date=YYYY-MM-DD/<file>.csv.gz`.

**Consequences:** About half the size of plain CSV. The `date=` folder becomes a `date` column, and a
single day can be reloaded or deleted on its own. The original zip isn't kept, but it can always
be downloaded again from Binance.

## ADR-006: DDL as numbered, re-runnable files

**Status:** Accepted, 2026-10-20

**Context:** Typing DDL into the SQL editor leaves no history and can't be repeated reliably.

**Decision:** Catalog, schemas and volume are created by numbered files in `sql/ddl/`
(`001_`, `002_`, `003_`), each using `IF NOT EXISTS`, run in order by a job. A later change gets a
new numbered file; files that have already run are never edited. Tables loaded by pipelines are
defined in the pipeline files instead, because there the pipeline file is the table's DDL.

**Consequences:** The whole structure can be rebuilt from Git at any time, and running it again is
harmless. No `GRANT` statements yet, because there is only one user.

## ADR-007: Deploy with a Databricks Asset Bundle

**Status:** Accepted, 2026-10-20

**Context:** Jobs and pipelines created by clicking in the UI can't be reviewed, versioned or
recreated.

**Decision:** Every Databricks resource is declared in `databricks.yml` and deployed with
`databricks bundle deploy`. The SQL warehouse is found by name (`lookup`), and the workspace address
comes from the CLI profile, so no IDs or addresses are stored in the public repository. One target,
`prod`, because Free Edition has a single workspace.

**Consequences:** The workspace always matches the file after a deploy. A team setup would add `dev`
and `staging` targets.

## ADR-008: Personal access tokens for authentication

**Status:** Accepted, 2026-10-20

**Context:** Databricks recommends OAuth, but a community report says OAuth sign-in isn't supported
on Free Edition hosts.

**Decision:** Personal access tokens, 90-day lifetime: one for the local CLI (stored in
`~/.databrickscfg`, outside the repository) and a separate one for GitHub Actions (stored as an
encrypted GitHub secret), so either can be revoked without breaking the other.

**Consequences:** Tokens expire and must be renewed (see [Operations](operations.md#secrets-and-renewals)).
The professional upgrade is a service principal (a robot account) with OAuth, if Free Edition
allows it.

## ADR-009: Bronze keeps every column as text

**Status:** Accepted, 2026-10-20

**Context:** Bronze should hold exactly what arrived. If bronze converted types, one odd value or a
format change would stop the load and the original value would be lost.

**Decision:** Bronze reads the files with an explicit schema in which every column is `STRING`, and
adds `_rescued_data` for anything that doesn't fit the expected layout. Quality rules in bronze only
count problems; they never drop rows. Converting types is silver's job.

**Consequences:** Bronze never fails because of the data, and a change in Binance's file layout
("schema drift") is visible in `_rescued_data` instead of being lost. Silver has to cast every
column and handle bad values.

## ADR-010: Lakeflow pipeline for bronze, dbt for silver and gold

**Status:** Accepted, 2026-10-20

**Context:** Both Lakeflow pipelines and dbt can transform data on Databricks; using both for the
same job would duplicate work.

**Decision:** Each tool has one job. The Lakeflow pipeline with Auto Loader loads files into bronze,
which is what it's best at (incremental, exactly-once file loading). dbt builds silver and gold:
SQL models, tests, snapshots for history (SCD Type 2), source freshness checks, and generated docs
with lineage.

**Consequences:** A daily job will run the pipeline first, then dbt. Whether Free Edition allows
the job's built-in dbt task is unconfirmed; the fallback is running `dbt build` in GitHub Actions.

## ADR-011: Keep 1-minute candles for a limited time

**Status:** Accepted, 2026-10-20

**Context:** 1-minute candles are the finest detail available (the "atomic grain"): hourly and daily
figures can be built from them, never the other way round. They are also by far the biggest table,
about 460 million rows a year.

**Decision:** Store 1-minute candles, and build hourly and daily tables from them with dbt.
Dashboards only read the hourly and daily tables. Retention: landing files about 30 days (Binance
keeps the originals), 1-minute candles about 12 months, hourly and daily tables forever.

**Consequences:** Analysis that needs minute detail (realised volatility, the biggest 1-minute move
of the day, intraday drawdown) works for the last year; everything older uses the hourly and daily
tables.

## ADR-012: Tools left out on purpose

**Status:** Accepted, 2026-10-20

| Tool | Why it isn't used |
|---|---|
| Airflow | Needs a server running all day, and there's no free host for one. Lakeflow Jobs and GitHub Actions do its job here. |
| PySpark | Spark already runs underneath Databricks SQL; writing PySpark would only add Python, with no benefit for this data. |
| Kafka | The data arrives once a day as files, not as a stream. |
| Great Expectations | dbt tests and pipeline expectations already cover data quality. |
| Terraform | The Asset Bundle manages Databricks, and Wrangler already manages Cloudflare. |
| A second warehouse | One warehouse is enough; a second would only copy the data. |

## ADR-013: Serve the public dashboard from a daily copy

**Status:** Accepted, 2026-10-20. The daily copy stands (built in steps 23 and 24, ADR-024); serving
it on a *public* page was replaced by [ADR-025](#adr-025-the-scanner-is-for-signed-in-accounts).

**Context:** Recruiters can't sign in to a Databricks workspace, so the analysis needs a public page.
A public page that queried Databricks directly would wake the warehouse on every visit, use up the
free quota, and need a Databricks token behind a public website.

**Decision:** After each daily run, a GitHub Action reads the small gold tables through the
Databricks SQL API and loads them into MEDUSA's Cloudflare database. MEDUSA serves a public Markets
page from that copy (a "serving layer", also called reverse ETL).

**Consequences:** The public page is fast and free, and the warehouse stays private. The page is at
most one day behind, which matches the daily data anyway.

## ADR-014: DOUBLE, not DECIMAL, for prices and volumes

**Status:** Accepted, 2026-10-20

**Context:** Silver has to turn bronze's text into numbers. Money is often stored as DECIMAL for
exactness, but the analysis here is returns, volatility and averages over millions of rows.

**Decision:** Prices and volumes are DOUBLE; trade counts are BIGINT.

**Consequences:** Binance publishes at most 8 decimal places, and DOUBLE keeps 15–17 significant
digits, so no published value is changed. Calculations stay fast and avoid Spark's DECIMAL rules,
where multiplying two wide DECIMALs can round away precision. DOUBLE isn't suitable for exact
accounting (adding up money to the cent); nothing in this platform does that.

## ADR-015: Liquid clustering instead of partitions

**Status:** Accepted, 2026-10-20

**Context:** Large tables are queried by coin and by day. The older approach is to partition by
date (one folder per day) and Z-order by coin, which creates many small files for small days and
has to be maintained.

**Decision:** Silver tables use Delta liquid clustering on (`symbol`, date) through dbt's
`liquid_clustered_by`.

**Consequences:** Databricks keeps the files organised by coin and day as data arrives, works with
incremental MERGE, and the clustering keys can be changed later without rewriting the table by hand.

## ADR-016: Coin history from the candles, with a grace period

**Status:** Accepted, 2026-10-20

**Context:** A coin dimension needs each coin's description and whether it trades, with history.
Binance's archive has no listing or delisting dates; the exchange's own instrument list comes from
its API, which this platform doesn't use ([ADR-004](#adr-004-use-binances-archive-files-not-its-api)).

**Decision:** Work the description out from the data already loaded: base asset and multiplier from
the symbol, first day from the earliest candle, and status from the latest candle, with a coin
counted as *not trading* only after 3 days without candles. A dbt snapshot (`strategy: check`) keeps
every change (SCD Type 2).

**Consequences:** No extra source to maintain. A delisting appears in the history up to 3 days
late, and `valid_from` times are when the snapshot ran, not the exchange's exact listing moment.
Loading older history would move `first_candle_date` earlier and record that as a new version.

## ADR-017: Orchestrate the daily chain in GitHub Actions

**Status:** Accepted, 2026-10-20

**Context:** After each upload, bronze, a freshness check and dbt must run in order. A Lakeflow Job
could chain the pipeline and a dbt task, but whether Free Edition allows the dbt task type is
unconfirmed ([ADR-010](#adr-010-lakeflow-pipeline-for-bronze-dbt-for-silver-and-gold)), and a
job-side dbt profile would need the workspace address and warehouse id in the repository.

**Decision:** A reusable workflow, `lakehouse-transform.yml`, runs `databricks bundle run bronze`,
then `dbt source freshness` and `dbt build`. The daily load and the backfill call it after their
uploads succeed; it can also be started by hand. The warehouse's HTTP path is looked up by name on
every run and masked in the log.

**Consequences:** The whole chain lives in one place, with one set of secrets and one failure email.
dbt is installed on every run (pip's cache keeps that quick). Everything depends on GitHub's
schedule; if a Databricks-side dbt task becomes possible, the transform can move there.

## ADR-018: A coin trades only if it has trades

**Status:** Accepted, 2026-10-20. Supersedes the status rule of
[ADR-016](#adr-016-coin-history-from-the-candles-with-a-grace-period).

**Context:** ADR-016 counted a coin as trading while it had candles. Binance keeps publishing flat,
zero-volume candles for contracts it has delisted ("settling"): 132 of the 873 coins on 2026-10-19,
confirmed against Binance's own contract list. They were counted as trading, added about 130
"unchanged" coins to every day and pulled the median return to exactly 0.

**Decision:** A coin is *trading* while it has had at least one trade in the last 3 days, and *not
trading* after that. Market-wide measures (`market_daily`) count only coin-days with trades; coin-days
with candles but no trades are counted separately as `coins_inactive`. Candles are still kept and
loaded: they are what the source publishes.

**Consequences:** `dim_coin` recorded 132 corrections as new versions, dated when the warehouse
learned of them, not when the coins stopped trading. Market medians and counts are now real. A test
checks the status against the last 3 days of trades in `coin_daily`.

## ADR-019: Hourly candles follow the exchange's definition

**Status:** Accepted, 2026-10-21

**Context:** Binance fills a minute without trades with a flat candle at the previous price.
Rolling minutes up into hours counted those flat candles, so about 10,600 hours opened at the
previous hour's close and about 2,200 had a slightly wider range than Binance's own hourly candle,
mostly TradFi perpetuals that pause between sessions. The difference only showed when the
minute-built hours were reconciled with Binance's hourly files.

**Decision:** Hourly (and daily) open, high and low come from the minutes (hours) that traded: open
is the first trade, high and low are traded prices. A period with no trades at all keeps its flat
price. A test compares the minute-built hours with Binance's hourly files wherever both exist.

**Consequences:** Every overlapping hour matches the exchange exactly (266,031 of 266,031).
`fct_candle_1h` and `coin_daily` were rebuilt once with a full refresh so the rule applies to all
past days.

## ADR-020: Long history from Binance's monthly hourly files

**Status:** Accepted, 2026-10-21

**Context:** The scanner's evidence needs many past examples; 32 days of 1-minute data gave 296.
Loading years of 1-minute candles would be about 460 million rows a year. Binance also publishes
monthly 1-hour files for every USDT perpetual since January 2020, delisted coins included: 22,221
files, 651 MB zipped, about 16 million rows.

**Decision:** Load the monthly hourly files once (a history workflow, one job per year) into
`bronze.klines_1h` and `silver.fct_candle_1h_archive`, and serve one continuous hourly series,
`int_candle_1h_all`: archive hours before the first minute-built day, minute-built hours after.
Long-horizon analysis reads hours; minute detail stays limited to the recent period (ADR-011).

**Consequences:** Six years of survivorship-free history at hourly grain for a small cost. Files
before 2022 have no header row, so bronze reads every file without a header and silver drops the
header lines. The archive stops at the last published month; the daily 1-minute load extends the
series from there, so the history workflow doesn't need to run again.

## ADR-021: Load a day only after Binance has finished publishing it

**Status:** Accepted, 2026-10-22. Replaces the 06:00 UTC run time of ADR-003.

**Context:** The first scheduled daily load (2026-10-21, for 2026-10-20) failed when one download
lost its connection ("Connection reset by peer"). Looking into it showed a bigger problem. Binance
publishes a day's metrics files around 06:40–07:40 UTC the next day and its 1-minute candles
around 08:00–12:00 UTC (measured 14–20 October), all after the 06:00 schedule. GitHub had started
that run late, at 11:19, when 88 coins' candle files were still missing; they appeared at 11:55.
The downloader counts an unpublished file as *missing*, which is normal for delisted coins, so
without the network error the run would have loaded the day without those 88 coins. The next
run only fetches its own day, so they would never have been loaded.

**Decision:**
- The daily load runs at 13:00 UTC.
- A daily run over every coin refuses a day that isn't fully published, and nothing is uploaded.
  It counts as unpublished when a dataset has no files at all, or when a coin has a metrics file
  but no candle file. That pattern was checked on 14–20 October and never occurs on a complete
  day; the reverse (candles but no metrics, about 120 coins a day) is normal.
- The downloader retries a connection that drops in the middle of a download, as well as one
  that fails to open: 4 tries, 5, 10 and 15 seconds apart.

**Consequences:** Yesterday's data arrives in the afternoon (18:30 India time), not the morning.
A late day fails loudly, with a failure email, instead of loading part of the day; re-running the
failed job later loads it. Binance's publishing time isn't guaranteed, so this can still happen
occasionally.

## ADR-022: Judge the evidence by days and on held-back years

**Status:** Accepted, 2026-10-22

**Context:** The live scanner will show what moves like today's did next. Measured naively,
almost anything looks significant. Coins move together, so events bunch on a few days: in 2021, 552
down events fell on 25 days. Counting them as 552 independent observations overstates the
evidence many times over. And 60 kinds of move and horizon are tested at once, so some will look
good by luck. A pattern also has to pay for trading.

**Decision:**
- Events use exactly the scanner's rule (`coin_baseline`'s 30-day normal, |z| ≥ 3), from the
  continuous hourly series with delisted coins, entering at the close of the hour the move crossed
  the line.
- Statistics are clustered by day: each day's events are averaged first; the average, spread and
  t-statistic are taken over days.
- 2020–2024 chooses the side (follow or fade); 2025 onward only checks it. *Held up* needs
  in-sample |t| ≥ 2, held-back t ≥ 2 on the same side, and a profit after a 0.10% round trip in both
  periods. Fewer than 20 days in either period is *too few* (30 since
  [ADR-040](#adr-040-a-verdict-needs-30-days-in-each-period)).
- The thresholds and the cost are dbt variables, and the evidence table shows every number behind
  each verdict, not just the verdict.

**Consequences:** Most kinds of move get *no pattern* or *did not hold* (56 of 60 on 2026-10-22),
which is the honest answer. The four that held up all fade the move. The 0.10% cost is optimistic
for small coins and funding isn't counted, so the scanner presents the evidence alongside each flag,
not as a trading signal. The held-back years stay useful only while they aren't used to tune the
rules; changing a threshold after looking at them would turn them into in-sample data.

## ADR-023: Re-check loaded days against Binance for a week

**Status:** Accepted, 2026-10-23; amended 2026-12-08 (the manifest goes up last, and gold rebuilds a
day that got only metrics) and 2026-12-16 (the recheck runs even when the load fails)

**Context:** Binance can rewrite a day's files after first publishing them: on 2026-10-21 it rewrote
every 1-minute candle file of 2026-10-20 at 11:55, after some of them had been published earlier.
The checksum check proves a file wasn't damaged in transfer, not that Binance won't replace it
later. A day loaded before such a rewrite would keep the old version, and a file that appears late
(for a coin whose candles exist but whose metrics came later) would never be loaded. Two more facts
shape the fix: bronze's Auto Loader never re-reads a file name it has already loaded, and the
landing files are gzipped CSV, so their original fingerprint can't be recomputed later.

**Decision:**
- Every complete daily load writes a manifest next to its files
  (`manifests/date=YYYY-MM-DD/manifest.csv`): for each coin and dataset, saved or missing, the file
  name, and Binance's SHA-256 fingerprint.
- After each daily load, a `recheck` job compares the manifests of the 7 days before yesterday with
  Binance's current `.CHECKSUM` files. A file that changed is downloaded, checked, and saved under a
  new name ending in the start of its new fingerprint (`BTCUSDT-1m-2026-10-20.r3f9a1c2e.csv.gz`), so
  Auto Loader loads it as a new file. A file that appeared is loaded under its usual name. The day's
  manifest is updated, and a warning appears on the run's page. A file that disappeared is only
  reported.
- Silver already keeps the newest row for each coin and minute (or 5 minutes), so corrected values
  replace the old ones, and the incremental hourly and daily models rebuild the days touched.
- **Amended 2026-12-08** ([issue 48](../../docs/issue-log.md#issue-48)). Two gaps showed when uploads
  failed halfway:
  - A manifest is the recheck's sign that a day finished, but `databricks fs cp -r` uploaded it
    second (klines_1m, manifests, metrics). Four uploads that broke during the metrics left it behind,
    so the recheck skipped those days and about 300 to 670 coins' metrics were never loaded. Now
    `ingest/upload_landing.sh` uploads the manifests only after every other file is in, in all four
    workflows that upload.
  - `gold.coin_daily` rebuilt only days that got new candles, so metrics that arrived on their own
    (filled in later, or a file that appeared late) reached silver but not gold. It now also rebuilds
    the days that got new metrics.
- **Amended 2026-12-16** ([issue 49](../../docs/issue-log.md#issue-49)). The recheck ran only after a
  good load, so from 8 to 15 December, when every load failed (GitHub started the runs after midnight
  UTC and they asked for a day not yet published), nothing caught up and a week went missing. The
  recheck now runs even when the load fails, and the transform runs when either of them uploaded
  something. A scheduled run that starts before 13:23 UTC loads the day before yesterday, the day it was
  scheduled for, so a late start no longer asks for a day Binance hasn't published.

**Consequences:** A rewrite within a week is picked up automatically on the next daily run, at the
cost of about 12,700 small checksum requests a day (one to two minutes). Older days are not
re-checked. Rows that a rewrite removes would stay in silver (MERGE adds and updates, it doesn't
delete); none have been seen. A failed recheck fails the run (failure email) but doesn't hold back
the new day's transform. Days loaded before 2026-10-23 have no manifest and are skipped.

## ADR-024: A write-only endpoint for the serving copy

**Status:** Accepted, 2026-10-23. How ADR-013's daily copy is built.

**Context:** The live scanner needs `coin_baseline` and `event_evidence` in MEDUSA's database (D1).
The publish job runs in GitHub Actions. It could write to D1 with a Cloudflare API token, but a token
that can write D1 can read and change every table: accounts, password hashes, encrypted exchange
keys. Such a token stored outside Cloudflare would be the most valuable secret in the project.

**Decision:**
- MEDUSA exposes `POST /api/market/ingest`, protected by its own secret (`MARKET_INGEST_TOKEN`,
  compared in constant time). It can only replace the tables in its own list (`market_baseline`,
  `market_evidence`); table and column names never come from the request.
- Every row is validated (columns, types, required values, unique keys, size) before anything is
  written. Each table is replaced in one D1 batch, a single transaction, together with a
  `market_publish` row (day, rows, time).
- The publish job runs after `dbt build` and fails unless MEDUSA reports exactly gold's row count.

**Consequences:** A leaked ingest token could overwrite public market numbers until the next daily
publish, and nothing else; rotating it means saving a new value in Cloudflare and GitHub. The
endpoint is public, so it is a little more attack surface than a private database API, which the
token and validation cover. The payload is limited to 2 MB and the request to Cloudflare's free CPU
budget, so a much larger table would need to be sent in parts.


## ADR-025: The scanner is for signed-in accounts

**Status:** Accepted, 2026-10-23. Replaces the "public page" in ADR-013; the daily copy stays. The
caching described below was replaced by [ADR-026](#adr-026-the-scanners-answer-is-kept-ready-made-in-workers-kv)
on 2026-10-25: Cloudflare's cache does nothing on a `workers.dev` address.

**Context:** ADR-013 planned a public Markets page, so that anyone, recruiters included, could see
the analysis without an account. When the scanner was built (step 25), the owner decided against a
public page: MEDUSA is an app for its account holders, and every other page and API needs a sign-in.

**Decision:** The scanner is a page inside MEDUSA, and its data, `GET /api/market/scanner`, is
behind the same session check as the journal. The answer holds no one's own data, so it is the same
for every account: Cloudflare's cache keeps one copy for everyone (under an internal key no outside
request can reach, and only after the session is checked) and each browser its own
(`Cache-Control: private`, never a shared proxy), each for 5 minutes. Live prices still come straight
from Binance to the browser.

**Consequences:** There is no anonymous traffic on the market tables or the Worker, and no public
address to protect besides the sign-in. Seeing the scanner needs an account (anyone can create one),
so the README shows it with screenshots instead of a public link.

## ADR-026: The scanner's answer is kept ready-made in Workers KV

**Status:** Accepted, 2026-10-25. Replaces the caching in ADR-025.

**Context:** ADR-025 kept one copy of the scanner's answer in Cloudflare's cache for 5 minutes. In
production every answer said `x-cache: MISS`: Cloudflare's Cache API works for Workers on a custom
domain, and MEDUSA runs on a `workers.dev` address. So every page load read both tables from D1,
about 810 rows. The free plan allows 5 million rows read a day, shared with the journal: about 6,000
page loads. Locks were not the issue: D1 runs one query at a time, the read takes about a millisecond,
and the only write is the daily publish, one transaction per table.

**Decision:**
- The ingest rebuilds the answer after every publish and saves it in Workers KV, under
  `market/scanner.json` in the Lab's namespace. The Lab finds its own keys through D1 and never lists
  the namespace, so the two don't meet.
- `GET /api/market/scanner` returns the KV value. When it is missing (before the first publish, or
  after a failed rebuild, which deletes the old value instead of leaving it stale), it reads D1 and
  keeps that answer for 10 minutes. `x-cache` says `KV` or `D1`; the publish job's summary shows
  whether MEDUSA rebuilt the answer.

**Consequences:** Page loads read no D1 rows; KV allows 100,000 reads and 1,000 writes a day, and a
publish uses 2 writes. The answer changes when the data is published (write-through) instead of up
to 5 minutes later. KV can take up to a minute to show a new value everywhere and remembers a missing
key for up to a minute. A failed rebuild costs D1 reads until the next publish, not stale data; a
fallback copy that raced a publish lasts at most 10 minutes. It works the same on a custom domain.

## ADR-027: The live layer runs in each browser

**Status:** Accepted, 2026-10-25. Records how the live layer was built in step 25.

**Context:** Day trading needs today's prices, about once a second, for about 740 markets. A server
could subscribe to Binance and pass prices on, but that needs a process that stays running (Kafka, a
streaming service, or Cloudflare Durable Objects), and keeping live prices in D1 would mean about 64
million row writes a day against a free allowance of 100,000. Binance publishes the same stream to
anyone, without a key.

**Decision:** While the Markets page is open, each browser holds one WebSocket to Binance's public
stream (`wss://fstream.binance.com/market/ws/!miniTicker@arr`), after one REST snapshot of every price
(messages carry only the markets that changed). Prices live only in the tab's memory. MEDUSA's server
never sees them. Until the lakehouse publishes yesterday (about 13:30 UTC), yesterday's closes come
from Binance's daily candles, once a day per browser.

**Consequences:** No server and no cost, and it scales with users: each browser is its own consumer.
Live numbers are unchecked and belong to each browser (two people can see prices a second apart);
nothing live is stored, so there is no live history and no alert while the page is closed. Both
would need a server-side stream (for example Kafka) later. Binance refuses some regions; the page then
shows only the daily numbers.

## ADR-028: Every number is a SQL query, run in the browser

**Status:** Accepted, 2026-10-25. Since step 27 the definitions are kept in Databricks and
`public/markets-metrics.js` is their built-in copy ([ADR-029](#adr-029-metric-definitions-are-kept-in-databricks-and-published-with-the-data)).

**Context:** Release 1.6.0 showed every number on the Markets page as a SQL query, but JavaScript
did the calculating and wrote the query to match, with the prices on screen pasted in. The rule
lived in two places, and editing the query would have changed nothing. The owner wants the SQL to
build the numbers, and the definitions to be stored in Databricks and editable on the page (steps 27
and 28). The queries can't run in D1 (no live prices there, and edited SQL on the shared database
could read the accounts) or in Databricks (seconds per query, quota, and a token the browser can't
hold).

**Decision:**
- SQLite runs in the browser: sql.js 1.14.2 (WebAssembly, MIT), kept in the repository under
  `public/vendor/`, in a background worker that alone may run WebAssembly and reaches only MEDUSA.
- It holds `market_baseline` and `market_evidence` with D1's schema, and two browser-only tables:
  `live_prices` (upserted from the stream) and `binance_markets` (type and Binance's close).
- Every Today number is defined once in `public/markets-metrics.js`: shared steps (`market_now` →
  `today` → `flagged`, and `verdicts`) put in front of a query as `WITH ... AS (...)`, and one query
  per card or table, with parameters `:kind`, `:yesterday` and `:symbol`.
- About once a second the page writes the changed prices and runs the queries in read-only mode; a
  run longer than 15 seconds restarts the engine.
- Copies add the browser-only tables as `VALUES`, as they were for the result on screen, and fill in
  the parameters, so they run in D1, or in Databricks with its table names, and return that result.

**Consequences:** Each rule is written once (the 3σ line only in `flagged`), and the SQL on screen
is the SQL that ran. Every query matched the previous JavaScript rule, and 34 copies gave the same
answers in SQLite and Databricks. It costs a 700 KB download the first time (cached for a year) and
about 50 ms of work a second. Queries must stay portable between SQLite and Databricks: no
SQLite-only functions, `CAST` where SQLite divides whole numbers, `NULLIF` against division by zero.
Search, sorting and pages in Every market stay in the page: they don't change any number.

## ADR-029: Metric definitions are kept in Databricks and published with the data

**Status:** Accepted, 2026-10-25. Where ADR-028's definitions are kept.

**Context:** After step 26 every number on the Markets page was a SQL query, but the queries lived in
`public/markets-metrics.js`: changing a definition meant changing code and deploying MEDUSA, and
nothing recorded what a number meant last week. The owner wants the definitions (name, meaning, SQL)
stored in Databricks, changed from the page (step 28), and the page to follow the change. The page
can't read Databricks itself: a warehouse query takes seconds, wakes the warehouse, uses the daily
quota and needs a token a browser can't hold.

**Decision:**
- A table, `market.semantic.metric_definitions`, is the master copy: one row per definition and
  version (`metric_id`, `version`, `kind`, `name`, `description`, `sql_text`, `display`), with
  SCD Type 2 columns (`valid_from`, `valid_to`, `is_current`) and who changed it and why. A change
  adds a version and closes the old one; nothing is overwritten or deleted.
- The primary key is declared (informational in Unity Catalog), and dbt tests are the contract: one
  current version per id, versions without gaps, plain ids, one read-only statement per query, valid
  JSON for the display. They run in every `dbt build`, before the publish.
- The daily publish copies the current version of each to MEDUSA's D1 (`market_metrics`, replaced
  as a whole) through the same write-only endpoint (ADR-024), and the scanner's answer in KV carries
  it to the page (ADR-026). The history stays in Databricks.
- The page runs the published definitions. `public/markets-metrics.js` stays as the built-in copy,
  used until definitions are published, and the page says which one it is using.

**Consequences:** A definition changes without a deploy, every version is kept with its author and
reason, and a broken definition stops at the tests instead of reaching the page. A change made in
Databricks reaches the page with the next publish, not at once; step 28 publishes on save. Two copies
of version 1 exist (the table and the built-in file), so the built-in copy can fall behind; it only
matters before the first publish. The ingest token can now also replace `market_metrics`: a leak could
change the queries the page runs, but they run read-only in each browser's own database, which holds
only public market data.

## ADR-030: Each number's calculation runs in its own window, with the filter's values in the SQL

**Status:** Accepted, 2026-10-25 (step 28).

**Context:** Until step 28 each number's query opened in a panel inside the Markets page. The owner
wanted to edit the SQL and see the result next to the number, which needs room for an editor, a preview
and the current result side by side, and asked for the calculation to open in a window of its own that
stays useful while the page is used for something else. A second problem: the query on screen kept
`:kind` and `:yesterday` as names, so it didn't show what actually ran for the type chosen.

**Decision:**
- Each ‹› button opens `/markets-window?panel=…` in a window of its own. The window runs the page's
  own code (`renderWindow()` in `markets.js`) with its own copy of the data, its own SQL engine and its
  own live prices, but only the queries of the number it shows, so it stays live when the page is
  hidden or closed. An open window is brought to the front, not reloaded. Windows and the page tell
  each other about saves through a `BroadcastChannel`.
- The editor lives in that window. **Preview** runs the edited queries on that screen only, after the
  same checks as the dbt tests (one statement, starting with `SELECT` or `WITH`, no `;`, only the
  page's parameters) and a check that no shared step reads itself, with a 5-second limit that restarts
  the engine.
- Before a query runs, its parameters are written in as values (`fill()`): `:kind IN ('all', col)`
  becomes `col = 'crypto'`, or `TRUE` for All; `:yesterday` a date and `:symbol` a market. The values
  come only from the page's own lists (5 types, a date, Binance's markets) and are quoted with `'`
  doubled. The definitions keep the parameters; the editor shows them as stored.

**Alternatives:** A bigger panel inside the page (no room beside the numbers, and it disappears with
the page). One window that only mirrors the page's results (it would stop when the page is closed or
hidden, and couldn't run a preview without changing the page). Real bound parameters instead of
written-in values (the query on screen would still not be the one that runs, and the D1 and Databricks
copies need literal values anyway).

**Consequences:** Every open window is a second copy of the data, a second engine and a second
connection to Binance; that is fine for a few windows, not for dozens. A browser that blocks pop-ups
blocks the window, so the page says so. The SQL on screen and in the copies is exactly what ran, and
changing the filter visibly changes the query. Because the values are written in, the query text
changes with the filter, so the engine prepares a new statement per choice (the worker keeps at most
64).

## ADR-031: Edits are saved to Databricks by MEDUSA's server, as shared or personal versions

**Status:** Accepted, 2026-10-25 (step 28). How edits reach the table of [ADR-029](#adr-029-metric-definitions-are-kept-in-databricks-and-published-with-the-data).

**Context:** The owner wants an edited query, saved on the Markets page, to be stored in Databricks'
definitions table, with the information about it (who, when, why) updated. A browser can't write to
Databricks: it would need a token that every visitor could read. MEDUSA has several accounts, so a save
by any account could change what everyone sees. Free Edition has a daily compute quota, and every
statement wakes the SQL warehouse.

**Decision:**
- **Who saves what.** The owner's account (Cloudflare secret `MARKET_OWNER_ID`) saves the shared
  definition in `market.semantic.metric_definitions`. Every other account saves a personal version in
  `market.semantic.user_metric_definitions`, which only its own page uses, and can go back to the
  shared one. The owner chose this over owner-only saving and over every account changing the shared
  definition.
- **How the server writes.** MEDUSA's Worker calls the Databricks SQL Statement API as a service
  principal, `medusa-markets-writer`, signed in with OAuth client credentials and the `sql` scope.
  Its grants are the minimum: **Can use** on the warehouse, `USE CATALOG`/`USE SCHEMA`, and
  `SELECT, MODIFY` on the two definitions tables only.
- **What it runs.** One `MERGE` per save that closes the current version and adds the next, with
  every value (the SQL text included) as a named parameter, so the text is stored as data and never
  run by Databricks. The save carries the version it edited (`:base`); if that is no longer the version
  in use, the `MERGE` changes nothing and the server answers 409 (optimistic concurrency).
- **Checks before Databricks.** The server applies the page's rules again (one read-only statement,
  only the page's parameters, at most 20,000 characters), rejects unknown definitions from D1, and
  counts the save against a daily limit (20 per account, 300 in all; reads of the history 60 and 600).
- **MEDUSA's copy.** After Databricks accepts a save, the Worker reads the new version back and
  writes it into D1 (`market_user_metrics`, or `market_metrics` and the scanner's answer in KV). The
  daily publish replaces both copies from Databricks, so they always end up equal. The owner's
  **Reload** does the same on demand, for changes made in Databricks itself.
- **Going back.** History reads every version from Databricks. **Use this version again** saves an
  old version as the next one; nothing is updated in place or deleted. Deleting a MEDUSA account
  deletes its personal versions from Databricks and D1.

**Alternatives:**
- *A person's access token as a Cloudflare secret.* Simpler, but it carries everything that person
  can do in the workspace, and it expires every 90 days.
- *Save to D1 and copy to Databricks every night.* Databricks would no longer be the master copy, and
  two places would be edited.
- *Revert by updating or deleting rows.* It loses the history that ADR-029 keeps on purpose.
- *Let the browser call Databricks.* Impossible without handing every visitor a credential.

**Consequences:** A save takes a few seconds, or up to about a minute when the warehouse is asleep, and
uses the free quota, hence the limits. The owner's shared save reaches everyone at once, with no review
step; the checks, the preview and the full history are the safety net. A personal version is checked by
the page and the server when saved, and by the dbt tests at the next build. The service principal's
OAuth secret is a new credential to keep and renew. A save that Databricks accepted but MEDUSA failed to
copy reaches MEDUSA with the next publish or reload, and the window says so.

## ADR-032: One catalog per kind of data, described and tagged in place, no renames

**Status:** Accepted, 2026-10-25 (step 30).

**Context:** Everything lived in one catalog, `market`, whose schemas Catalog Explorer lists
alphabetically (`bronze`, `default`, `gold`, `landing`, `semantic`, `silver`), so the flow couldn't be
read from it. 15 of the 20 tables and views had no description in Databricks and none had tags. Two new
kinds of data were coming: logs of every pipeline and of MEDUSA (step 31), and each account's private
trades (step 32). The owner asked for an order and grouping that make sense.

**Decision:**
- **A catalog per kind of data**, each its own permission boundary: `market` (public market data, as
  it is), `journal` (each account's trades, personal data) and `ops` (logs, schema `logs`). Inside a
  catalog, schemas are layers. The empty `default` schema Databricks makes in every catalog is dropped.
- **Order through descriptions, not names.** Each `market` schema's description starts with its place
  in the flow ("1 of 5 · Landing" to "5 of 5 · Semantic"). Nothing is renamed.
- **Every table and column described in Databricks.** dbt writes its YAML descriptions as comments on
  every build (`persist_docs`); the bronze pipeline declares each column with its comment; the semantic
  tables keep theirs from their DDL.
- **Three tags on every table:** `domain`, `layer` and `personal_data`, set by dbt for what it builds and
  by a governance SQL file (`sql/governance/001_table_tags.sql`, job `tag_tables`) for the rest.
- **Naming rules written down** (step 30 page): source names in bronze, `fct_`/`dim_`/`int_` in silver,
  business names in gold, units in column names.

**Alternatives:**
- *Rename the schemas `01_landing` … `05_semantic`, or the catalog.* It would order the list, but it
  would break dbt, the pipeline, the publish job, the grants, the page's copies and the docs at once, and
  every query would carry the number.
- *Put logs and trades in new schemas of `market`.* A single grant on `market` would then open personal
  data, and the catalog's description ("no personal data") would stop being true.
- *One catalog per environment (`dev`, `prod`) with domains as schemas.* The usual layout in a company
  with several environments. Free Edition runs one environment, so it would add a level that means
  nothing here; if a second environment comes, the domain catalogs can take an environment suffix.

**Consequences:** A reader sees the flow, every table's meaning and which tables hold personal data
without opening the code. Access can be granted per domain: a future reader of market data needs
nothing in `journal`. Descriptions now live in two places for bronze (the pipeline file) and one for
silver and gold (dbt YAML), and a new column without a description shows up as an empty comment, so the
YAML-against-columns comparison of step 30 is worth repeating. Tags on the bronze and semantic tables
are set by a job, not by the code that creates the tables, so a re-created table needs `tag_tables` run
again.

## ADR-033: Operations logs: append-only tables in Databricks, filled from GitHub and MEDUSA

**Status:** Accepted, 2026-10-25 and 26 (step 31).

**Context:** The owner asked for a log table in Databricks for every build or ETL failure and another for
failures of the dashboard (the Markets page), then for the ETL logs to say more (was a run started by
hand?) and to be structured: runs, the jobs of each run, the steps of each job, and the errors. Failures
were only in GitHub's run history (90 days, one run at a time) and each MEDUSA account's Logs tab. The
lakehouse runs on GitHub Actions; MEDUSA runs on Cloudflare, with no Databricks access of its own beyond
saving definitions.

**Decision:**
- **Tables in `ops.logs`** (ADR-032): `etl_runs` → `etl_jobs` → `etl_steps`, and `etl_errors` linked
  to all three; `app_events` for MEDUSA. Views: `daily_etl_status` (one row per day, a missing day
  shown), `recent_failures` and `bronze_loads` (the bronze pipeline's own event log).
- **Append-only, kept for good.** `delta.appendOnly = true` on every table: nothing is updated or deleted,
  by anyone. Unity Catalog has no insert-only grant, so the table enforces it. A few thousand rows a
  year need no clean-up.
- **Keys from the source.** `gh:<run>:<attempt>:<job>:<step>` and `browser:<id>` / `server:<id>`,
  declared as informational primary and foreign keys. Every write is one `INSERT ... SELECT ... WHERE NOT
  EXISTS`, with the rows as one JSON parameter, so repeating a write adds nothing.
- **ETL runs from GitHub's API, after the fact.** The last job of each lakehouse workflow (`if: always()`)
  reads its own run, jobs, steps and a failed job's log from GitHub, and dbt's result files from an
  artifact the transform keeps. No logging code inside the jobs that do the work. Started by hand, the
  same workflow fills the tables from GitHub's history. Logging never fails a run.
- **The schedule as it was.** A scheduled run's planned time is read from the workflow file at the
  commit the run used, so a delay is measured against the schedule of the time.
- **MEDUSA's errors pulled once a day.** The page logs a failed query once; the server keeps its own
  errors in D1 (`server_events`). The daily run reads both through `GET /api/ops/events` with a
  read-only token, after the highest ids already copied (a high-water mark on insert order). MEDUSA
  gets no Databricks write access, and no account is ever copied.
- **No personal data.** A manual run is "manual", not a username; app events carry no account, and
  email addresses are replaced before they leave MEDUSA.

**Alternatives:**
- *One wide table for everything* (the first version, `pipeline_events`). Simple to write, but a run, a
  job and a dbt test are different things; counting runs per day or steps per job meant filtering one
  table by kind. Replaced in 31.4, before it held anything that mattered.
- *Logging code inside every job.* Each job would need a step that writes its own row, and a job that
  crashes early writes nothing. Reading the run afterwards from GitHub sees every job, including those
  that never started.
- *Databricks system tables or a SQL alert.* Free Edition's system tables don't cover GitHub Actions,
  which run the chain; an alert can be added later on these tables.
- *MEDUSA pushing every error to Databricks.* Fresher, but it would need a Databricks credential that
  can write, and every error would wake the warehouse.
- *Keeping 90 days.* Deleting old rows means the table can't be append-only, and the volume doesn't
  need it.

**Consequences:** A failure is a row that SQL can count and join: which steps fail most, how late
GitHub starts the schedule, which days are missing. A wrong row can't be corrected in place: it stays, and
a better writer fixes the next ones (three early `etl_errors` rows keep GitHub's generic line). MEDUSA's
errors reach Databricks a day late; the Logs tab shows them at once. The export token is one more secret
to keep, in Cloudflare and GitHub. Without a token, GitHub's API allows 60 calls an hour, so history is
filled from Actions, not from a computer.

## ADR-034: The Insights history goes to MEDUSA as one gzip file, kept as it is

**Status:** Accepted, 2026-10-30 (step 32.1).

**Context:** The Insights graphs need every unusual move since 2020 (`gold.intraday_events`, about
21,000 rows, growing by a few a day) and the market by hour (`gold.hour_drift`, 672 rows) in the
browser's SQL engine, so their SQL can be edited and drilled. MEDUSA's ingest (ADR-024) checks every row
and replaces a D1 table in one transaction; it takes 2 MB a request, and the free plan gives a Worker
10 ms of CPU, which parsing and checking 2.8 MB of JSON would exceed. Replacing 21,000 D1 rows a day
would also use a fifth of the free plan's daily writes, for data the server never queries.

**Decision:**
- **One file, checked by the job.** `publish_to_medusa.py` reads both tables, checks every column's
  type and that no key repeats, and sends them as gzip-packed JSON (rows as lists, numbers rounded to
  what a graph shows): 0.6 MB.
- **Kept as it is.** `PUT /api/market/insights` (the ingest token) checks the headers and that the body is
  gzip, stores it in KV with its day, row counts and SHA-256, and records the publish in `market_publish`.
  It never unpacks it. The job reconciles by the SHA-256 MEDUSA returns.
- **Versioned for the browser.** The scanner answer carries the publish record; a page asks for
  `/api/market/insights?v=<publish time>`, which the browser keeps a day. Any other version (no version,
  or a KV copy that hasn't caught up) is sent but not kept, so a new file is never hidden.
- **Unpacked in the browser.** The SQL engine unpacks it in its own thread into `market_events` and
  `market_hours`, with the lakehouse's column names, so the same SQL runs in Databricks.

**Alternatives:**
- *Rows in D1 through the ingest.* Over the request and CPU limits, and 21,000 writes a day for data only
  browsers read. Splitting it into chunks would lose the one-transaction replace.
- *Aggregates only (a few hundred rows).* Fits the ingest, but every graph's grouping would be fixed in
  the lakehouse: no editing the SQL by year, hour or market, and no drill to the moves themselves.
- *The browser reading Databricks.* Needs a credential in every browser and wakes the warehouse.

**Consequences:** One KV read per page that opens Insights (none while the browser keeps the file). The
server trusts the job's checks for this file; the browser's engine takes only the columns it knows, and
every value is escaped when drawn, so a bad file can only show wrong numbers, as a bad row could. The
Insights tables exist in the browser and in Databricks, not in D1, so their queries have no D1 copy.

## ADR-035: A graph is a definition: SQL plus a chart spec, drawn as SVG by the page

**Status:** Accepted, 2026-10-30 (step 32.1).

**Context:** The owner wanted graphs made from SQL, that change with the values, whose SQL can be edited,
and that drill into pages of their own. Every number on the Markets page is already a versioned
definition (ADR-028 to ADR-031): SQL in `market.semantic.metric_definitions` plus a display (a card or a
table's columns), with its own window to preview and save.

**Decision:**
- **A graph is a metric whose display has a `chart`:** its type (bar, line, scatter, heatmap), which
  columns go where, how marks are coloured, what the hover shows and what a click opens (`drill`: a window
  and the parameters taken from the row clicked). No new kind of definition and no table change: the
  editor, preview, save, history and the copy for Databricks work for graphs as they are.
- **Drawn by the page, no chart library.** `markets-charts.js` turns a result into SVG text, the same
  way tables are drawn: the part is redrawn only when the text changes, so a graph follows its query's
  result. Four types are about 250 lines; a library would add 200 KB to 1 MB to every load and its own
  ideas of hover and click.
- **Drill through parameters.** A click opens a window (`markets-window`) whose address carries what
  was picked: `:year`, `:hour`, `:bucket`, `:z_band`, `:liquidity`, `:symbol`, each checked against what
  it may be. A shared step (`moves_picked`) filters with `(:x IS NULL OR column = :x)`, so one query
  serves every combination; a click inside a window narrows it further.
- **Colours checked** for colour blindness and contrast on MEDUSA's dark cards (blue, orange, aqua;
  blue against red for above and below zero). Every graph can also be read as a table under it.

**Alternatives:**
- *A chart library (Chart.js, ECharts, Vega-Lite).* Vega-Lite's idea (a spec next to the data) is the same;
  the library's size, styling and event model are not needed for four types.
- *Images made in the lakehouse (matplotlib).* Not live, not editable on the page, no drill.
- *A separate graph table.* A second place for SQL to live, outside the versioning and the editor.

**Consequences:** Graphs inherit everything definitions have: versions, own versions per account,
preview beside the current one, the daily publish. A new graph type needs code in `markets-charts.js`;
a new graph of an existing type needs only SQL and a spec. The SQL is written for both engines (SQLite and
Databricks), which rules out some functions (no `percentile_cont`, `MEDIAN` instead).

## ADR-036: A missing day is found against the calendar, shown on the page and tried again for a week

**Status:** Accepted, 2026-10-31 (step 32a).

**Context:** Binance's archive left out the candles of 2026-10-28. The run of 29 October stopped at the
download check, as designed (ADR-021), and the next day's run loaded the 29th. From then on everything
looked healthy: all 139 tests passed, the next run succeeded, and the Markets page gave the newest day,
which was recent. The hole was found by a person running a query. Three things let it through: a test
looks at rows that exist, and a day that never arrived has none; a daily load only fetches its own day;
and the recheck (ADR-023) only covers days that have a manifest, which a skipped day doesn't.

**Decision:**
- **Compare with the calendar.** `gold.missing_days` builds every day from the first in `coin_daily` to
  yesterday and keeps those with no data. It is rebuilt every run, so a day leaves by itself when it
  arrives. `status` says who is dealing with the day: `waiting` (yesterday), `retrying` (2 to 8 days old)
  or `manual` (older).
- **A warning, not a failure.** `assert_no_missing_days` has severity `warn`: the run stays green, and the
  warning reaches `ops.logs.etl_errors`.
- **Say so where the numbers are read.** The table is published as `market_missing_days`, a shared table
  in the scanner's answer, and the page shows it at the top of the status box, `waiting` left out.
- **The page also checks for itself.** When a load fails, the transform doesn't run and nothing is
  published, so no table can report it. The page compares the newest lakehouse day with yesterday, and two
  days or more apart says the lakehouse is behind.
- **Try again for a week.** A step in the `recheck` job runs the normal download for each of the last 7
  days with no manifest, the same days the recheck covers. A complete day gets its manifest and is never
  tried again. A day still not ready leaves nothing behind (ADR-021). No change was needed downstream:
  silver loads late files as new rows, `coin_daily` rebuilds a day and the day after it, and the tables
  above it are rebuilt in full.

**Alternatives:**
- *Fail the run when a day is missing.* It would hold back the days that did arrive, every day until the
  hole is filled, for something nobody here can fix.
- *Fill a missing day from the live API automatically.* A different source, with no checksum and a run
  from GitHub's servers that Binance may refuse, would quietly change what a checked day means. It stays a
  last resort, by hand, compared against a day we have first.
- *Read it from the run log.* `daily_etl_status` is about runs, not data: the runs around the hole
  succeeded, so it would show the wrong thing.
- *Extend `data_health`.* It has a row for each day that exists, so it can't have one for a day that doesn't.
- *Try forever.* The window needs an end to keep the run short, and a week matches the recheck. An older
  day shows `manual` and stays on the page until someone loads it.

**Consequences:** A missing day now shows up the next run, on the page and in the logs, and most fill
themselves. A day Binance never publishes stays on the page: it can only be filled by hand. The page's
warning depends on one more D1 table (migration 006), though the scanner's answer works without it. The
catch-up can add a few minutes to a run for each day it tries, so the `recheck` job's limit went from 30
to 45 minutes.

## ADR-037: Market type comes from a reference list, and only tested markets get a verdict

**Status:** Accepted, 2026-11-01

**Context:** Binance listed its first stock and commodity perpetuals in December 2025. The Insights history had no
market type, and the page showed verdicts chosen on 2020 to 2024 on these markets too. On real data they behave
differently: from December 2025, crypto's up moves had a median of −0.87% over the next 4 hours, stocks' +0.04%. Binance's
daily archive doesn't say what a market is. Only its live contract list does, and that API can't be relied on from
GitHub's servers.

**Decision:**
- **A dbt seed, `dim_market_type`,** refreshed by a script on a person's computer and committed. A warning test says
  when a trading market is missing, and a market that is missing counts as `unknown`, which keeps it out of the evidence.
- **The type depends on the date.** A stock or commodity contract's moves before its listing day are crypto, because a
  ticker can change hands: `MDTUSDT` was a token and is now Medtronic.
- **`event_evidence` covers crypto and other markets only.** Stocks and commodities have no in-sample years, so
  removing them cannot change a chosen side.
- **The page shows *not tested*** for them instead of a verdict from other markets.

**Alternatives:**
- *Join the type in the browser only.* The page already has the contract list. But the lakehouse's evidence couldn't use
  it, and `binance_markets` is a live table, so every graph would run again each second.
- *Fetch the contract list in the daily run.* That API is not known to work from GitHub's servers, and a failure would
  stop the run for a label that rarely changes. It can be added later if it proves reliable.
- *Add market type to the key of `event_evidence`.* Every stock row would be *too few*, for years: the in-sample period
  has no stocks and never will.
- *Remove every market that isn't crypto.* Tested on real data: it shifted the in-sample numbers of index markets and
  flipped a borderline verdict. `other` stays, so only the held-back years change.
- *Leave the warning text and keep showing the verdicts.* The numbers above show the verdict is likely wrong on those
  markets, and a warning under a verdict is easy to miss.

**Consequences:** The verdicts now describe the markets they were tested on. On 2026-10-31 no verdict or side changed,
and the five patterns that held up improved slightly. Stocks and commodities have no verdict at all, and can't get one
from this rule. The list needs a person to refresh it, which the warning prompts.

**Added the same day: the filter reaches everything.** `hour_drift` gained `market_type`, with `all` rows that match the
table before it exactly. *Every kind of move at a glance* is built from the moves of the type chosen, and takes only its
verdicts from the evidence. The Bitcoin card stays unfiltered on purpose. A filter that shows but does nothing is worse
than no filter, so an open page now asks for a new publish every 5 minutes, and a browser keeps the answer for 1 minute
instead of 5 (it was 30 and 5). That is 12 small requests an hour per open page, and a page reloads its tables only when
the publish records changed.

## ADR-038: How far moves went is a gold table, not a query on the page

**Status:** Accepted, 2026-11-01

**Context:** The playbook shows, for each unusual market, what past moves of the same kind did and how far the worst 5%
went. Every Insights graph so far is a query on `market_events` in the browser, and that was the first version here too.
On the real moves it took 1.6 seconds, because each percentile sorts every move for every horizon and period. The page
runs its live queries every second, and this one reads the live prices, so it can't be kept like a graph's result.

**Decision:**
- **`gold.move_outcomes` calculates the percentiles once a day,** in about 3.6 seconds. One row per type of market, kind
  of move, horizon and period.
- **It reaches the browser in the Insights file,** as a third table, `market_outcomes`, so D1, the ingest rules and the
  scanner's answer don't change.
- **The page's query only joins finished numbers to the live markets** and stays a definition: versioned, editable and
  runnable in Databricks. What the playbook shows is decided on the page. What a percentile is, is decided in gold.
- **The rule for how much evidence is enough stays in the query** (20 days, as in the verdicts then; a verdict needs 30
  since [ADR-040](#adr-040-a-verdict-needs-30-days-in-each-period)). Gold keeps the facts.
- **Moves, not days, are the unit here,** unlike `event_evidence`. How far one trade can go is a question about moves. So
  the table carries `days` beside `moves`, and the page shows both.
- **A market is compared with its own type.** `event_evidence` pools crypto and other. This table describes rather than
  judges, so each type stays apart, and the verdict still comes from `event_evidence`.

**Alternatives:**
- *Keep it on the page and run it every 30 seconds.* It works, but it costs about 5% of a core on a query whose answer
  changes once a day, and a change of **Over** would wait 1.6 seconds more. The percentile would also be editable on the
  page, which is the one thing this gives up.
- *Add the percentiles to `event_evidence`.* The fewest new objects, but it has no stocks or commodities, and it counts
  days. Mixing a table that decides with one that describes would blur what its `days` and its averages mean.
- *A new D1 table.* The playbook could then be on Today without the Insights file. That needs a migration, ingest rules and
  a larger scanner answer on every page load, and Today already shows the verdicts. It can move later.

**Consequences:** The playbook costs the page about 20 ms a second. To change the 5% you edit a dbt model, not a query in a
window. A publish before this table exists still works: MEDUSA accepts the file and the page says the numbers are coming.

## ADR-039: A day Binance never published is repaired by hand, from the month's file or its trades, after a check

**Status:** Accepted, 2026-11-04 (step 32b).

**Context:** Binance never published the candles of 2026-10-28. The fill from October's monthly file,
added in step 32a, failed on 4 November: the monthly 1-minute and 1-hour files skip that day as well, for
every coin (43,200 rows instead of 44,640). Binance's archive does hold that day's metrics and its raw
trades. The fill was a checkbox on the daily load, and when it found nothing it said Binance hadn't
finished publishing, which wasn't true.

**Decision:**
- **One workflow for repairs, started by hand only.** *Lakehouse repair day* takes a date and a method,
  and never runs on a schedule, so each repair is a deliberate run that is easy to follow. The checkbox
  on the daily load went.
- **Three sources, in order.** For each coin: Binance's daily file if it has appeared since, else the
  day cut out of the month's file, else the day rebuilt from Binance's trades (`auto`). `monthly` waits
  for Binance's own file; `trades` uses only the trades.
- **Rebuilt the way Binance builds candles.** First and last trade price, highest and lowest, quantities
  and USDT values added up, the number of trades, and the same for trades where the buyer took the price.
  A minute with no trades stays at the last close with zero volume. A coin with no trades all day, a
  delisted contract Binance still publishes, gets the flat day Binance itself writes for it: 1,440
  minutes at its last price, every volume 0.
- **Check before anything is saved.** The run first rebuilds a day Binance did publish from its trades
  and compares it with Binance's candles on 16 coins, every number of every minute. Any difference stops
  the repair before anything is written.
- **Say how each file was made.** The day's manifest marks each candle file `saved`, `cut_from_month`,
  `rebuilt_from_trades` or `flat_no_trades`, with no fingerprint. If Binance publishes the real daily file later, the
  recheck loads it under a new name and it replaces the repair.
- **Same names, same path.** Repaired files land under the usual names, so bronze, silver and gold treat
  the day like any other, and the run ends with the usual transform and log.

**Alternatives:**
- *Run the repair inside the daily load.* The owner wants repairs started by hand, for ease and for
  troubleshooting; a repair that ran itself could also quietly change what a loaded day means.
- *Binance's live API.* It answers with candles directly, but Binance refuses requests from the US, where
  GitHub's servers mostly are, and it has no checksum. The archive's trades have one.
- *Aggregate trades (`aggTrades`).* Binance didn't publish them for 28 October either, and they merge
  trades, so a candle's trade count can't be rebuilt from them.
- *Leave the hole.* Every market's 30-day normal and the history would miss a day for good when the data
  to fill it exists.

**Consequences:** A missing day can be filled with candles that match Binance's own, number for number,
as long as Binance published the day's trades. The trades files are much bigger than candles (BTC 19 MB,
PEPE 41 MB for one day), so a repair of every coin downloads a few GB and takes longer than a daily load;
the job's limit is 150 minutes. A day with no trades file either can't be repaired, and stays on the
Markets page as missing.

## ADR-040: A verdict needs 30 days in each period

**Status:** Accepted, 2026-11-05 (issue 46). Changes the day rule of
[ADR-022](#adr-022-judge-the-evidence-by-days-and-on-held-back-years).

**Context:** The playbook showed CLANKER, listed in November 2025, beside *no pattern* for its group: up 6σ or
more on small markets. The verdict is about the group, pooled over every market since 2020, and 2020–2024 had
only 28 such moves, on 26 days. That passed the 20-day rule, so the group read *no pattern*, as if the years
had been looked at and nothing found, when they hardly had the moves to say anything. From 2025 the same group
has 313 moves on 218 days. Moves this big have fat tails: with a couple of dozen days, one or two extreme days
can decide the average.

**Decision:**
- **`evidence_min_days` is 30.** A kind of move with fewer than 30 days in 2020–2024 or from 2025 is *too few*:
  no side is chosen and nothing is checked. 30 is the usual rule of thumb before trusting an average.
- **The playbook's own numbers keep 20.** Its medians and worst 5% describe what happened, and are not a test.
  Its description now says the two rules apart (seed 014).
- **The other rules stay:** |t| ≥ 2, the 0.10% cost and the 2025 split are unchanged, and nothing was tuned on
  the result. The change moves verdicts only from *no pattern* to *too few*.

**Alternatives:**
- *Count moves instead of days.* Days are the unit of the test (ADR-022), because markets move together.
- *Move the split to a later year, so new kinds of move get in-sample years.* It would change every verdict,
  after looking at them. That is a new test, to be decided on its own.
- *Leave it.* *No pattern* would keep saying the years were judged when they hardly had the moves.

**Consequences:** 6 of the 60 verdicts change, all from *no pattern* to *too few*: up 6σ or more on small
markets (26 days in 2020–2024) and down 4–6σ on small markets (22 days), each at 1, 4 and 24 hours. The 5
*held up* and 5 *did not hold* stay. Counts before the change: 35 *no pattern*, 15 *too few*; after, live from
transform run 17 on 2026-11-04: 29 and 21.

## ADR-041: The Breakout watch joins a daily range from the lakehouse with the live price

**Status:** Accepted, 2026-11-05 (step 32.4).

**Context:** The owner wants to see a market as it starts to break out, like CLANKER on 3 November 2026, and decide
for themselves whether to trade it. A breakout is the price leaving a range, so the page needs each market's range and
its usual width. The live stream gives only the last 24 hours. Asking Binance for every market's hourly candles would be
about 750 requests a page load. A test of buying such breakouts found no edge, so this is a description, not a signal.

**Decision:**
- **The range is the last 3 days with trades,** in UTC days: the highest high and lowest low. `gold.coin_baseline` keeps
  them, the same over the last 2 days, and the usual width, the average 3-day range over its 30 days. They reach MEDUSA
  with the rest of the baseline (migration 007).
- **Yesterday comes from Binance until the lakehouse has it.** For most of the day the lakehouse's newest day is the day
  before yesterday. The page already fetches yesterday's daily candle from Binance for its close, so it keeps the high and
  low too, and the range is the lakehouse's last 2 days and that candle.
- **Two lists, two rules.** *Setting up*: a range at most half as wide as usual, with the price within 3% under its top.
  *Breaking out*: the price above the top, the ones just above it first. A market needs 20 days of history for a usual
  width. Both lists show how wide the range is against usual and the last 24 hours' volume against a usual day.
- **Queries like every other number:** a shared step, `ranges`, and the two lists, versioned in the lakehouse (seed 015)
  and editable on the page, so the 3% and the half can be changed without a deploy.

**Alternatives:**
- *Hourly candles from Binance for every market.* An exact 72-hour range, but about 750 requests a load, the kind of
  load Binance answers by blocking the browser for a while.
- *Today's move and z only.* They exist already, but a large move isn't a breakout: a market can move 3σ inside a wide
  range, or break a quiet range on a small move.
- *An alert.* A browser notification only works while the tab is open, and phones often block it. The list comes first.

**Consequences:** The lists update every second with the price, and the range once a day. A range is in whole UTC days,
so a breakout that started late yesterday is in yesterday's range. If the lakehouse is two or more days behind, the
range is its last 2 days and yesterday, without the days between. Nothing here says what happens next.
