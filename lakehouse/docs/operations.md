# Operations

[← Lakehouse home](../README.md)

How the platform runs day to day, and what to do when something goes wrong.

## The daily run

| What | When | Where to look |
|---|---|---|
| Download + upload (`Lakehouse daily load`, job `load`) | Set for 13:23 UTC (18:53 India time), after Binance has published the previous day ([ADR-021](decisions.md#adr-021-load-a-day-only-after-binance-has-finished-publishing-it)). GitHub starts it hours late: from 23 to 30 October it started 200 to 362 minutes late and finished between 16:50 and 19:36 UTC; in December 2026, 11 to 17 hours late, after midnight. A scheduled run that starts before 13:23 UTC is the previous day's, so it loads the day before yesterday (job `day`, since 2026-12-16; [issue 49](../../docs/issue-log.md#issue-49)). | GitHub → **Actions** → Lakehouse daily load |
| Re-check the previous 7 days (job `recheck`) | Right after the load, even if the load failed (since 2026-12-16) | The same run's `recheck` job: one line per day ("1814 files checked, 0 changed, 0 new, 0 removed"); a yellow warning on the run's page when Binance changed a file ([ADR-023](decisions.md#adr-023-re-check-loaded-days-against-binance-for-a-week)). Its step **Load recent days that never finished** tries again any of those days with no manifest, with a yellow warning for each ([ADR-036](decisions.md#adr-036-a-missing-day-is-found-against-the-calendar-shown-on-the-page-and-tried-again-for-a-week)) |
| Bronze, freshness check, `dbt build` (job `transform`) | Right after a successful upload, in the same run: the load's, or the recheck's when it caught up days the load didn't | The same run's `transform` job; Databricks → **Jobs & Pipelines** → lakehouse-bronze for the pipeline |
| Publish to MEDUSA (last step of `transform`) | Only after every dbt test passed | The run's summary page: a table of lakehouse rows against MEDUSA rows for `market_baseline`, `market_evidence` and `market_metrics`, all "OK" ([ADR-024](decisions.md#adr-024-a-write-only-endpoint-for-the-serving-copy)), and **Scanner answer** `kv` (MEDUSA rebuilt the Markets page's ready-made answer, [ADR-026](decisions.md#adr-026-the-scanners-answer-is-kept-ready-made-in-workers-kv)) |
| Log the run (job `log`) | Last, whatever happened before | The run, its jobs, steps and errors in `ops.logs.etl_runs`, `etl_jobs`, `etl_steps`, `etl_errors`; MEDUSA's errors since the last copy in `ops.logs.app_events` ([step 31](steps/31-ops-log-tables.md)). The run's summary page shows how many MEDUSA errors were copied |
| Check the result | After the run | `SELECT * FROM ops.logs.daily_etl_status` (one row per day: the scheduled run's result, how late GitHub started it, the day loaded); the last line of `dbt build` in the log; `market.gold.data_health` for the new day; `market.gold.missing_days` for the days that didn't come |

A failed scheduled run sends GitHub's failure email.

**Keep the workspace in use:** log in to the Databricks website at least every 3 days. After about 4 days
without a visit, Databricks blocks compute and the daily load fails at bronze (see
[When Databricks blocks compute](#when-databricks-blocks-compute)).

## Common tasks

All `databricks` commands run from the `lakehouse/` folder.

| Task | How |
|---|---|
| Load a range of past days | GitHub → Actions → **Lakehouse backfill** → Run workflow, first and last day (up to 60 days; 4 days at a time). Bronze and `dbt build` run at the end. |
| Run only bronze and dbt (and publish to MEDUSA) | GitHub → Actions → **Lakehouse transform** → Run workflow |
| See what MEDUSA holds | From the `medusa` folder: `npx wrangler@4 d1 execute medusa --remote --command "SELECT * FROM market_publish"` (one row per table: lakehouse day, rows, publish time) |
| See the Markets page's metric definitions | Databricks SQL editor: `SELECT metric_id, version, kind, name, valid_from, changed_by FROM market.semantic.metric_definitions WHERE is_current ORDER BY kind, metric_id` (17 rows); every version: leave out `WHERE is_current`; every change to the table: `DESCRIBE HISTORY market.semantic.metric_definitions`. What MEDUSA runs: `npx wrangler@4 d1 execute medusa --remote --command "SELECT metric_id, version, valid_from FROM market_metrics"` |
| Check the metric definitions | From `lakehouse/dbt/`: `../.venv/Scripts/dbt test --select source:semantic` (20 tests: 11 on the shared definitions, 9 on the accounts' own; `dbt build` runs them every day before the publish) |
| Re-load version 1 of the definitions | `databricks bundle run seed_metric_definitions` (fifteen tasks: `seed_v1` for Today's 14 definitions, `seed_patterns` for the Patterns view's 3, `seed_insights` for the Insights view's 16, then `seed_market_type`, `seed_market_filter`, `seed_moves_and_hours` and `seed_no_hours` for later versions of some of them, `seed_playbook` for the playbook's 3, and `seed_plain_words`, `seed_names_and_clicks`, `seed_value_windows` and `seed_aggregates_only` for the words and the windows, `seed_bad_day` for the bad day, `seed_verdict_days` for the playbook's note on the verdicts' 30 days and `seed_breakout_watch` for the Breakout watch's 3; each a `MERGE` that adds only versions that aren't in the table, so it is harmless to repeat. A new version only reaches the page once **Lakehouse transform** has published it, or after the owner's **Reload**) |
| Refresh the market types | When `assert_market_types_known` warns, or now and then. On your computer, from `lakehouse/ingest`: `python refresh_market_types.py`, then commit `dbt/seeds/dim_market_type.csv` and push. The next `dbt build` loads it. It runs by hand because Binance's contract list refuses many cloud addresses; whether GitHub's servers can reach it hasn't been tried |
| Change a metric definition | On the Markets page: press ‹› on the number, edit its SQL in the window, **Preview**, then **Save** with a note ([step 28](steps/28-editing-the-definitions.md)). The owner's account saves the shared version; any other account its own. A save adds a version (`version + 1`, `is_current = true`) and closes the old one (`valid_to`, `is_current = false`), and MEDUSA uses it at once. Never `UPDATE` or `DELETE` a version by hand |
| See a definition's history | In its window: **History** (every version, who, when, why, its SQL). In Databricks: `SELECT version, is_current, valid_from, valid_to, changed_by, change_note FROM market.semantic.metric_definitions WHERE metric_id = 'breadth' ORDER BY version DESC`; every change to the table: `DESCRIBE HISTORY market.semantic.metric_definitions` (a save shows as a `MERGE` by the service principal) |
| Undo a change to a definition | In its window: **History** → **Use this version again** on the version wanted → **Save**. The old SQL becomes the next version, with the note *Back to … version N*; nothing is deleted |
| See the accounts' own versions | Databricks: `SELECT account_id, metric_id, version, is_current, valid_from, changed_by, change_note FROM market.semantic.user_metric_definitions ORDER BY account_id, metric_id, version`. What MEDUSA runs: `npx wrangler@4 d1 execute medusa --remote --command "SELECT user_id, metric_id, version, valid_from FROM market_user_metrics"` |
| Bring a change made in Databricks to MEDUSA now | The owner's account, in any calculation window: **Reload definitions from the lakehouse** (both tables replaced from Databricks within seconds). Otherwise the next publish does it, or re-run **Lakehouse transform** |
| See the Markets page's ready-made answer | From the `medusa` folder: `npx wrangler@4 kv key get "market/scanner.json" --binding LAB --remote` (the JSON the page loads; its `published` part should match `market_publish`) |
| See the Insights file MEDUSA holds | `SELECT * FROM market_publish WHERE tbl IN ('market_events', 'market_hours', 'market_outcomes')` in D1 (the day, rows and publish time). The file itself: `npx wrangler@4 kv key get "market/insights.json.gz" --binding LAB --remote > insights.json.gz` (gzip; `python -c "import gzip,json; d=json.load(gzip.open('insights.json.gz')); print(d['as_of'], {t: len(v['rows']) for t, v in d['tables'].items()})"`) |
| Build the Insights file without sending it | From `lakehouse/serving/`: `python publish_to_medusa.py --insights-file insights.json.gz` (reads the two gold tables, checks them and packs them; sends nothing). To try it on a local MEDUSA, send it with `PUT /api/market/insights` and the local ingest token |
| Rebuild the market by hour | From `lakehouse/dbt/`: `../.venv/Scripts/dbt build --select hour_drift` (about a minute; it reads every hour since 2020). The daily run does it anyway |
| Make MEDUSA rebuild that answer | Re-run **Lakehouse transform** (the publish rebuilds it), or delete it: `npx wrangler@4 kv key delete "market/scanner.json" --binding LAB --remote` (the next page load reads D1 and keeps that answer for 10 minutes) |
| Check what feeds the Markets page | From `lakehouse/dbt/`: `../.venv/Scripts/dbt ls --select +exposure:markets_page --output name`; before changing a model, `../.venv/Scripts/dbt ls --select <model>+ --resource-type exposure` says whether the change reaches the page |
| Load the hourly history | GitHub → Actions → **Lakehouse history** → Run workflow, first and last year (2020 to 2026 was loaded on 2026-10-20; one job per year, two at a time). Bronze and `dbt build` run at the end. Needed again only if the history must be rebuilt. |
| Load a particular day | GitHub → Actions → Lakehouse daily load → **Run workflow**, type the date (`YYYY-MM-DD`). Safe to repeat: files are re-uploaded identically. |
| Load new files into bronze | `databricks bundle run bronze` (only files not loaded before are read) |
| Rebuild bronze from every file | `databricks bundle run bronze --full-refresh-all`. Use only after changing a bronze definition: it reloads everything. Then `databricks bundle run tag_tables`. |
| Check a bronze change without loading | `databricks bundle run bronze --validate-only` (checks the pipeline's definitions against the tables; reads no files) |
| See what's in the landing volume | `databricks fs ls dbfs:/Volumes/market/landing/binance/klines_1m` |
| Deploy a change to a job or pipeline | `databricks bundle validate`, then `databricks bundle deploy` |
| Re-create the catalogs, schemas, volume, semantic and log tables | `databricks bundle run setup_ddl` (8 tasks, harmless if they already exist: `create_layout` writes the schema descriptions and tags and creates `ops`, `ops.logs` and `journal`; `create_ops_logs` and `create_etl_logs` the log tables and views) |
| Re-create the view over the bronze pipeline's log | `databricks bundle run ops_views` (`ops.logs.bronze_loads`; needs the bronze tables) |
| See what the lakehouse runs did | `SELECT * FROM ops.logs.daily_etl_status` (by day); `SELECT run_number, workflow, run_type, status, message FROM ops.logs.etl_runs ORDER BY started_at DESC` (by run). A run's jobs and steps: join `etl_jobs` on `run_key` and `etl_steps` on `job_key` |
| See what went wrong | `SELECT * FROM ops.logs.recent_failures` (ETL and MEDUSA, last 30 days); `SELECT message, details FROM ops.logs.etl_errors ORDER BY event_time DESC` (with the failed step's output) |
| See which steps are slowest | `SELECT step_name, AVG(duration_seconds), MAX(duration_seconds) FROM ops.logs.etl_steps WHERE status = 'success' GROUP BY step_name ORDER BY 2 DESC` |
| See MEDUSA's errors | `SELECT source, area, message, event_time FROM ops.logs.app_events ORDER BY event_time DESC` (copied daily); today's: the account's Logs tab, or from the `medusa` folder `npx wrangler@4 d1 execute medusa --remote --command "SELECT * FROM server_events ORDER BY id DESC LIMIT 20"` |
| See every bronze load and its data quality | `SELECT * FROM ops.logs.bronze_loads ORDER BY event_time DESC` |
| Fill the log tables from GitHub's history | GitHub → Actions → **Lakehouse log run** → Run workflow, with the first day (GitHub keeps runs for 90 days). Runs already in the tables are left as they are |
| Tag the bronze and semantic tables | `databricks bundle run tag_tables` (after setup_ddl and the first bronze run, and again after a bronze full refresh or a re-created semantic table; dbt tags silver and gold itself on every build) |
| See a table's descriptions and tags | Catalog Explorer, or the SQL editor: `DESCRIBE TABLE EXTENDED market.gold.coin_daily`; every tag: `SELECT * FROM market.information_schema.table_tags ORDER BY schema_name, table_name, tag_name` |
| Add a column to a dbt model | Describe it in the model's YAML in the same change: `persist_docs` writes the description into Databricks on the next build; a column left out shows with an empty comment ([step 30](steps/30-catalog-layout.md)) |
| Add a column to a bronze table | Declare it in the pipeline file with its type and `COMMENT`, in the table's column order |
| Check the dbt connection | From `lakehouse/dbt/`: `../.venv/Scripts/dbt debug` |
| Check bronze is fresh | From `lakehouse/dbt/`: `../.venv/Scripts/dbt source freshness` (warns after 36 h, errors after 72 h) |
| Build silver and run its tests | From `lakehouse/dbt/`: `../.venv/Scripts/dbt build` (incremental: only new bronze rows) |
| Rebuild a silver table from scratch | `../.venv/Scripts/dbt build --select <model> --full-refresh` |
| Rebuild the scanner's evidence | From `lakehouse/dbt/`: `../.venv/Scripts/dbt build --select intraday_events+` (about 1.5 minutes). Its settings (the 3σ line, the 0.10% cost, the held-back date, the thresholds) are `vars` in `dbt_project.yml`. Don't tune them after looking at the held-back results ([ADR-022](decisions.md#adr-022-judge-the-evidence-by-days-and-on-held-back-years)). |
| Test the downloader locally | `cd lakehouse/ingest` then `python download_binance.py --symbols BTCUSDT --date 2026-10-19` |

## Checking a day is complete

```sql
SELECT date, COUNT(*) AS rows, COUNT(DISTINCT symbol) AS coins
FROM market.bronze.klines_1m
GROUP BY date
ORDER BY date DESC;
```

A complete day has about 872 coins × 1,440 rows. `market.gold.data_health` shows each day's coins and
missing minutes, and `market.gold.missing_days` the days with nothing at all:

```sql
SELECT * FROM market.gold.missing_days ORDER BY trade_date;
```

No rows is the good answer. Yesterday as `waiting` is normal until the daily load has run.

## When a day is missing

The Markets page says **Not in the lakehouse: …**, or dbt warns `assert_no_missing_days`
([step 32a](steps/32a-missing-days.md), [ADR-036](decisions.md#adr-036-a-missing-day-is-found-against-the-calendar-shown-on-the-page-and-tried-again-for-a-week)).

| `status` | What to do |
|---|---|
| `waiting` | Nothing: it is yesterday, and the daily load hasn't run yet |
| `retrying` | Usually nothing: every daily load tries it again, and it leaves the table when it arrives. Look at the `recheck` job's **Load recent days that never finished** for *NOT READY*, which says what Binance is missing |
| `manual` | The catch-up has stopped trying. If Binance has the day now: Actions → **Lakehouse daily load** → Run workflow → the date. If it never came, repair it (below) |

**To load a day by hand:** the workflow takes one date and stops if the day isn't complete at Binance. A
late day repairs everything above it by itself: silver takes its files as new rows, `coin_daily` rebuilds
that day and the day after it, and the other gold tables are rebuilt in full.

### Repairing a day Binance never published

Binance sometimes never publishes a day's candles. 2026-10-28 is missing from the daily archive and from
October's monthly file too, for every coin, but its trades are there. **Lakehouse repair day** fills the day
from the first source that has it ([step 32b](steps/32b-repair-a-day.md), [ADR-039](decisions.md#adr-039-a-day-binance-never-published-is-repaired-by-hand-from-the-months-file-or-its-trades-after-a-check)).
It only ever runs when started by hand.

1. **See what Binance has.** Each of these prints `200` if the file is there and `404` if not, for example
   for BTC on 28 October:
   - the day's own file: `curl.exe -s -o NUL -w "%{http_code}" https://data.binance.vision/data/futures/um/daily/klines/BTCUSDT/1m/BTCUSDT-1m-2026-10-28.zip`
   - the month's file (from about the 2nd of the next month): `curl.exe -s -o NUL -w "%{http_code}" https://data.binance.vision/data/futures/um/monthly/klines/BTCUSDT/1m/BTCUSDT-1m-2026-10.zip`
   - the day's trades: `curl.exe -s -o NUL -w "%{http_code}" https://data.binance.vision/data/futures/um/daily/trades/BTCUSDT/BTCUSDT-trades-2026-10-28.zip`
   A month's file can be there and still skip the day: the run reports that, and loads nothing.
2. **Check first (optional).** Actions → **Lakehouse repair day** → Run workflow → the date, and tick
   **Only run the comparison**. It rebuilds the day before from its trades and compares it with Binance's
   own candles on 16 coins, every number of every minute.
3. **Repair.** The same, without the tick. **Method**:
   - `auto` (the usual choice): for each coin, Binance's daily file if it has appeared, else the month's
     file, else the trades;
   - `monthly`: only the month's file, for when you'd rather wait for Binance's own data;
   - `trades`: only the trades.
   The check runs first, and any difference stops the run before anything is saved. Then the files are
   uploaded and the transform runs, as after a daily load.
4. **Confirm.** `SELECT * FROM market.gold.missing_days` no longer lists the day, and the day's manifest
   (`manifests/date=…/manifest.csv` in the landing volume) says how each coin was filled: `saved`,
   `cut_from_month`, `rebuilt_from_trades` or `flat_no_trades` (a dead contract with no trades that day).

If the day before is missing too, pick another **check date** that Binance did publish. If Binance ever
publishes the real daily file later, the daily recheck loads it under a new name within a week of the day,
and it replaces the repair.

## When the daily run fails

| Symptom in the GitHub log | Cause | Fix |
|---|---|---|
| `default auth: cannot configure default credentials`, and the `env:` section shows `DATABRICKS_HOST:` with nothing after it | The secrets are missing or saved in the wrong place | Settings → Secrets and variables → **Actions** → **Secrets** tab → *Repository secrets* must list `DATABRICKS_HOST` and `DATABRICKS_TOKEN` |
| `403` / invalid access token on upload | The GitHub token expired or was revoked | Create a new token, update the `DATABRICKS_TOKEN` secret (see below), re-run |
| Transform: *Load new landing files into bronze* fails within seconds (`Process completed with exit code 1`); the bronze pipeline's update says `RESOURCE_EXHAUSTED: Cannot create the resource, please try again later`; the SQL warehouse answers *The request could not be processed by the warehouse*; the log job warns | Nobody has used the Databricks website for about 4 days, so Databricks blocked compute for the workspace (see [When Databricks blocks compute](#when-databricks-blocks-compute)) | Log in to the Databricks website (if it asks to contact the admin to unblock, click the workspace link under the message), check `SELECT 1` works, then open the run → **Re-run failed jobs** (not **Re-run all jobs** or **Run workflow**: after midnight UTC they download a different day). Or log in and leave it: the next daily run takes both days through. Afterwards, **Lakehouse log run** from that day fills in the log rows. Nothing is lost: the files stay in the landing volume |
| Load: *Upload to the landing volume* fails all 3 tries with `Upload failed 3 times`; the first error reads `Put ".../api/2.0/fs/...": context canceled` | Databricks' file service answered `500` (its own error) to a burst of uploads. The copy stops at its first failed file, and each try starts again from the first file. `system.access.audit` (service `filesystem`) shows the 500s | **Run workflow** with the failed day typed in (not **Re-run failed jobs** after midnight UTC: it loads a different day). Its recheck also loads any other day of the last week with no manifest. Nothing is lost: the manifests go up last (`ingest/upload_landing.sh`, since 2026-12-08), so a half-uploaded day has none and is loaded again in full. A day half uploaded before 2026-12-08 may have its manifest but not all its metrics: load it again with **Run workflow** or **Lakehouse backfill** ([issue 48](../../docs/issue-log.md#issue-48)). The bursts came with 16 uploads at once; since 2026-12-16 every upload sends at most 8 and waits 2, then 4 minutes between tries. If they come back at 8, lower it again ([issue 49](../../docs/issue-log.md#issue-49)) |
| Download step: `NOT READY ... no files yet` or `NOT READY ... coins have metrics but no candles yet` | Binance hasn't finished publishing the day. Nothing was uploaded. | Later the same day: open the run → **Re-run failed jobs**. The whole load runs again from the start. Or leave it: the next daily run's recheck loads it (since 2026-12-16 the recheck runs even when the load fails, and a scheduled run that starts after midnight loads the right day; [issue 49](../../docs/issue-log.md#issue-49)) |
| Download step: `FAILED ... Connection reset by peer` or a timeout | The network dropped 4 times in a row for one file (each file is tried 4 times) | **Re-run failed jobs** |
| Download step: `FAILED ... checksum mismatch` | A file was damaged in transfer | Re-run; if it repeats, the file on Binance's side is broken: report and skip the day |
| Warning "Late day loaded" on the run's page | A day with no manifest was complete at Binance this time, and the catch-up loaded it | Nothing to do: the transform in the same run took it through |
| Warning "Day still missing" on the run's page | A recent day with no manifest still isn't complete at Binance. Nothing of it was uploaded | Nothing to do for a week: every daily load tries again. The step's log shows *NOT READY* with what is missing |
| `dbt build` warns on `assert_no_missing_days` | A day older than yesterday isn't in the lakehouse | See **When a day is missing** above. The run stays green and goes on to publish |
| Publish: `market_baseline` failed with `MEDUSA answered 400` (`unknown column high_3d`) | The app wasn't redeployed after step 32.4, or migration 007 wasn't applied | `npx wrangler@4 d1 execute medusa --remote --file=migrations/007_breakout_range.sql`, then `npx wrangler@4 deploy`, then re-run the transform |
| Publish: `market_missing_days` failed with `MEDUSA answered 400` or `500` | Migration 006 not applied, or the app wasn't redeployed after step 32a | `npx wrangler@4 d1 execute medusa --remote --file=migrations/006_missing_days.sql`, then `npx wrangler@4 deploy`, then re-run the transform |
| Warning "Binance changed files" on the run's page | Binance rewrote or added files after their day was loaded | Nothing to do: the recheck job loaded them and the transform rebuilt those days. The `recheck` log lists the files. |
| `recheck` job failed (`FAILED ...` or an upload error); the transform still ran | A network problem while re-checking | **Re-run failed jobs**, or wait: the next day's run checks the same days again |
| Step **Publish to MEDUSA** skipped | The `MEDUSA_URL` secret doesn't reach the job | Settings → Secrets and variables → Actions → **Secrets** tab → *Repository secrets* must list `MEDUSA_URL` and `MEDUSA_INGEST_TOKEN` (not under Variables, not an environment secret) |
| Publish: `MEDUSA answered 401` | The GitHub secret `MEDUSA_INGEST_TOKEN` differs from the app's `MARKET_INGEST_TOKEN` | Make a new token and save it in both places (see Secrets below), then re-run the transform |
| Publish: `MEDUSA answered 503` | The app has no `MARKET_INGEST_TOKEN` secret | `npx wrangler@4 secret put MARKET_INGEST_TOKEN` (the same value as the GitHub secret) |
| Publish: `MISMATCH` | MEDUSA stored a different number of rows than gold sent | Re-run the transform; if it repeats, compare `market_publish` with the gold table |
| `dbt build` fails on `assert_metric_definitions_*` or a `source_..._semantic_metric_definitions_...` test | A metric definition breaks a rule: two current versions, a gap in the versions, a second statement in its SQL, display that isn't JSON. The publish doesn't run, so MEDUSA keeps the last checked definitions (and yesterday's data) | Run the failing test's SQL from `lakehouse/dbt/target/compiled/` in the SQL editor to see the rows, fix them with a new version (or by closing the extra current one), then re-run **Lakehouse transform** |
| Publish: `market_metrics` failed with `MEDUSA answered 400` or `500` | MEDUSA's D1 doesn't have `market_metrics` (migration 004 not applied), or the app wasn't redeployed after step 27 | From the `medusa` folder: `npx wrangler@4 d1 execute medusa --remote --file=migrations/004_metrics.sql`, then `npx wrangler@4 deploy`, then re-run the transform |
| `npx wrangler@4 d1 execute medusa --remote --file=...` fails with `Authentication error [code: 10000]` on `.../import` | The file-import route refused the login, though the same login can read the database and has D1 write permission. The exact reason wasn't found; Wrangler was also warning that the login lacks some newer permissions (2026-10-31, migration 006) | Run the file's statement with `--command "CREATE TABLE ..."`, which uses a different route. If that is refused too: `npx wrangler@4 login`, then try again |
| Publish: `market_user_metrics` failed with `MEDUSA answered 400` or `500` | Migration 005 not applied, or the app wasn't redeployed after step 28 | `npx wrangler@4 d1 execute medusa --remote --file=migrations/005_user_metrics.sql`, then `npx wrangler@4 deploy`, then re-run the transform |
| `dbt build` fails on `assert_user_metric_definitions_valid` or a `source_..._user_metric_definitions_...` test | An account's own version breaks a rule (usually after a hand change in Databricks); the publish doesn't run | Run the failing test's SQL from `lakehouse/dbt/target/compiled/` to see the rows; close the extra current version (or fix the gap) in the SQL editor and note why, then re-run **Lakehouse transform** |
| Publish summary: **Scanner answer** `d1` | The tables were replaced, but saving the Markets page's ready-made answer in KV failed (for example KV's 1,000 writes a day were used up), so MEDUSA removed the old answer | Nothing is wrong with the data: page loads read D1 until the next publish rebuilds the answer. If it repeats, check KV's usage in Cloudflare's dashboard |
| `dbt build` fails while writing comments (`COMMENT ON COLUMN …`, a column that can't be found) | A column described in a model's YAML no longer exists in the table (renamed or removed) | Rename or remove it in the YAML too, then re-run **Lakehouse transform** |
| The workflow doesn't appear under Actions | The workflow file isn't in `.github/workflows/` at the repository root | Move it there (`git mv`) |
| Scheduled runs stopped | GitHub pauses schedules in public repositories after 60 days without commits | Actions → the workflow → **Enable workflow** |
| The `log` job's step **Write this run to the ETL log tables** shows a warning; the run is still green | Databricks couldn't be reached or refused the INSERT (the step never fails the run) | Fill the run in afterwards: Actions → **Lakehouse log run** → Run workflow from that day |
| **Copy MEDUSA's failures** warns `MEDUSA answered 401` | The GitHub secret `MEDUSA_OPS_TOKEN` differs from MEDUSA's `OPS_EXPORT_TOKEN` | Make a new token and save it in both places (Secrets below). Nothing is lost: the next copy continues from the last id copied |
| **Copy MEDUSA's failures** warns `MEDUSA answered 503` | MEDUSA has no `OPS_EXPORT_TOKEN` secret | Save it in Cloudflare (Secrets below) |
| **Copy MEDUSA's failures** warns that MEDUSA's highest id is below the one copied | MEDUSA's `app_logs` or `server_events` was made again, so its ids started over | Rows with ids at or below the highest copied are not copied; later ones are. The rows already in Databricks stay |
| `daily_etl_status` shows **missing** for a day | The scheduled daily load never ran that day (GitHub skipped or paused it) | Run **Lakehouse daily load** by hand for that day (it shows as a manual run) |

## When Databricks blocks compute

**In one line:** if nobody has used the Databricks website for about 4 days, Databricks blocks compute
for the workspace, and the daily load fails at bronze until someone logs in on the website.

**Like** a gym that freezes a membership nobody has used for a while: the door stays locked, whatever
the timetable says, until the member shows up at the desk once. MEDUSA's automatic runs don't count as
showing up.

Databricks doesn't document this. It was worked out on 20 November 2026 from the workspace's own records
(the evidence is below), after the daily load had failed this way on 9, 14, 15 and 20 November.

### What you see

| Where | What it shows |
|---|---|
| GitHub, the daily load | Transform → step **Load new landing files into bronze** fails after a few seconds. The summary only says `Process completed with exit code 1`. The jobs before it (`load`, `recheck`) are green |
| Databricks → **Jobs & Pipelines** → lakehouse-bronze | The newest update and its automatic retries (about 6 in 10 minutes) all failed: `Failed to create a cluster because you've exceeded resource limits: RESOURCE_EXHAUSTED: Cannot create the resource, please try again later.` |
| Any query (SQL editor, dbt, the command line) | *The request could not be processed by the warehouse* |
| The run's `log` job | Its step **Write this run to the ETL log tables** warns: it can't reach the warehouse, so the run is missing from `ops.logs` |
| Logging in to the Databricks website | A page asking to contact the admin to unblock, with the workspace's name as a link under the message |
| MEDUSA's Markets page | Stays on the last day loaded before the block |

**Nothing is lost.** The day's files are already in the landing volume (the `load` job finished before
bronze), and bronze reads only the files it hasn't loaded yet, so the first run that gets compute takes
every waiting day through.

### What to do

1. Log in to the Databricks website. If it asks to contact the admin to unblock, click the workspace link
   under the message: the owner is the admin, and opening the workspace lifts the block.
2. Check that compute is back: in the SQL editor, `SELECT 1` returns `1`. Or, in PowerShell from
   `lakehouse/`:
   ```
   python -c "from ops.databricks_sql import warehouse_id, run; print(run(warehouse_id(), 'SELECT 1 AS ok'))"
   ```
   `[{'ok': '1'}]` means it's back; `The request could not be processed by the warehouse` means it is
   still blocked.
3. GitHub → **Actions** → the failed run → **Re-run failed jobs**. Not **Re-run all jobs** and not
   **Run workflow**: the download works out "yesterday" when it runs, so after midnight UTC both fetch a
   different day. Or don't re-run at all: the next scheduled run takes both days through.
4. If the run's rows are missing from `ops.logs`: **Actions** → **Lakehouse log run** → Run workflow, from
   that day.

### How to prevent it

- Log in to the Databricks website at least every 3 days. Opening the workspace is probably enough;
  running `SELECT 1` in the SQL editor certainly is.
- Don't automate logins. It works against what the block is for (Free Edition is for people using it
  themselves), and it would mean storing the password where it doesn't belong.
- Only a paid Databricks plan rules it out completely.

### The evidence

Three things were compared: every refusal; every login on the website in Databricks' audit log
(`system.access.audit`, action `oidcBrowserLogin`); and what used the SQL warehouse, by tool
(`system.query.history`, column `client_application`). All times are UTC.

| Block | Last hands-on use before it | Runs that still worked | Refused | What ended it |
|---|---|---|---|---|
| 1 | Website login 4 Nov 11:41; a Databricks job started by hand 5 Nov 02:16 | Up to 8 Nov 18:24 (3.7 days after the job) | 9 Nov: the warehouse from at least 19:02, the 23:02 run at bronze (4.7 days) | Website login 10 Nov 00:33 (SQL editor at 00:34); **Re-run failed jobs** at 00:35 worked |
| 2 | Website login 10 Nov 00:33 | 13 Nov 20:32 (3.8 days) | 14 Nov 18:51–19:01 (4.8 days) and 15 Nov 19:30–19:41 (5.8 days), 6 tries each | Website login 16 Nov 16:52 (SQL editor 16:56–16:59); that night's run (22:56) took 13, 14 and 15 Nov through |
| 3 | Website login 16 Nov 16:52 | 17, 18 and 19 Nov, the last at 21:41 (3.2 days) | 20 Nov from 21:25 (4.2 days); still at 22:58, 23:08 and 23:32 | Website login at about 23:36 (the unblock page); `SELECT 1` in the SQL editor worked at 23:37:07, and the command-line check 12 seconds later |

The pattern:

- Runs worked up to 3.8 days after the last hands-on use, and were refused from 4.2 days.
- The block never cleared by itself (on 20 November it was still there more than 2 hours later), and each
  time it cleared within minutes of a login on the website.
- The daily runs from GitHub went on every day in between and didn't keep the workspace open, so automated
  use doesn't count.
- A job started by hand seems to count: if only website logins counted, the 8 November run (4.3 days after
  the 4 November login) should have been refused, and it wasn't. Whether command-line use from a person's
  computer counts isn't known.

What else was checked, and ruled out:

| Possible cause | Why it isn't |
|---|---|
| MEDUSA used too much | `system.billing.usage` shows a few DBUs a day, the same on good and bad days. On 14 November nothing at all had run before the refused run |
| The time of day | The runs of 17–19 November started at 21:28–21:49 and worked; 20 November's at 21:25 was refused |
| MEDUSA's code | No commit between 10 and 20 November; the same code worked on the days in between |
| The tokens' permissions | Databricks narrowed every token to what it had used (auto-scoping, from 19 November), but the refusals began on 9 November, on 20 November the token still started the pipeline, and a missing permission is refused with *permission denied*, not `RESOURCE_EXHAUSTED` |
| A Databricks outage or a shortage of shared machines | It never cleared on its own, and always within minutes of a login |

Databricks also has a fair-use policy for Free Edition whose limits aren't published; going over them can
stop compute for the rest of the day. That hasn't been seen here.

To check the evidence again (the audit rows arrive with some delay, the usage rows hours late):

```sql
-- When the owner logged in on the website
SELECT event_time, action_name
FROM system.access.audit
WHERE action_name IN ('oidcBrowserLogin', 'logout')
  AND event_time >= current_date() - INTERVAL 30 DAYS
ORDER BY event_time;

-- What used the SQL warehouse, by day and tool: Databricks Dbt and Databricks CLI are mostly the daily
-- load; Databricks SQL Editor and Databricks Jobs are a person's work
SELECT to_date(start_time) AS day, client_application, COUNT(*) AS queries,
       date_format(MIN(start_time), 'HH:mm') AS first_utc
FROM system.query.history
WHERE start_time >= current_date() - INTERVAL 30 DAYS
GROUP BY 1, 2
ORDER BY 1, 4;

-- Compute used each day
SELECT usage_date, billing_origin_product AS used_by, ROUND(SUM(usage_quantity), 1) AS dbus
FROM system.billing.usage
WHERE usage_date >= current_date() - INTERVAL 7 DAYS
GROUP BY usage_date, billing_origin_product
ORDER BY usage_date, dbus DESC;
```

## When a number on MEDUSA's Markets page looks wrong

Every number on the Markets page is calculated by a SQL query that runs in the browser
([ADR-028](decisions.md#adr-028-every-number-is-a-sql-query-run-in-the-browser)). Every summary card and
table, and every market's details, have a **‹›** button that opens that query in its own window, live,
exactly as it runs, with its parameters and its raw result. **Copy for MEDUSA (D1)** or **Copy for Databricks** adds the
live prices as values and fills in the parameters; run it, and if the database returns the same result,
the page calculated correctly and any surprise is in the data. Start there.

| Symptom | Check | Likely cause and fix |
|---|---|---|
| A stock or commodity shows *not tested* | They have no 2020–2024 years, so a verdict can't be tested on them ([ADR-037](decisions.md#adr-037-market-type-comes-from-a-reference-list-and-only-tested-markets-get-a-verdict)) | Nothing: it is expected. If a crypto market shows it, it may be new: see *Refresh the market types* |
| A market's move or z looks wrong | Its details: run its query in D1 and in Databricks; the Binance message behind its price is under the query | A wrong close: compare it with `SELECT last_close, as_of_date FROM market.gold.coin_baseline WHERE symbol = '…'` (Databricks) and the same in D1 (`market_baseline`). If gold is right and D1 isn't, re-run **Lakehouse transform** (it republishes) |
| Its normal (σ, average) looks wrong | `SELECT avg_return_30d, sd_return_30d, history_days FROM market.gold.coin_baseline WHERE symbol = '…'` in the Databricks SQL editor | A bad day in `coin_daily`: check `data_health` for that day, reload the day if incomplete, then `dbt build` |
| A verdict looks wrong | The details' verdict and past-move queries | Run `SELECT * FROM market.gold.intraday_events WHERE …` and check the moves behind it; the rules are `vars` in `dbt_project.yml` (don't tune them after looking at held-back years, ADR-022) |
| "Lakehouse day" is two days old after 14:00 UTC | `SELECT * FROM market_publish` in D1 (see Common tasks) | The daily run or its publish step failed or is late: see the run on GitHub |
| "Binance's live prices can't be reached from here" | The status line | Binance refuses some regions and networks; the daily numbers still show |
| A price differs from TradingView | The Bitcoin card's panel | TradingView's `BINANCE:BTCUSDT` is spot; the page shows the perpetual, `BTCUSDT.P` |
| A total (breadth, unusual count) needs checking | **Download the result (CSV)** and **Download the inputs (CSV)** in its panel | The result as the query returned it, and one line per market with its price, yesterday's close and its normal (`market_now`), as used at that moment |
| The status line says **The SQL engine couldn't start** | Its message, and the browser's console | The browser can't run WebAssembly in a worker (very old browsers), or `/markets-sql.js` lost its own security policy: its response headers must show `script-src 'self' 'wasm-unsafe-eval'` (`public/_headers`). **Try again** restarts it |
| The status line says **The queries took too long** | How busy the device is | A run took over 15 seconds, so the engine was restarted and reloaded; it normally takes about 50 ms |
| A card shows **!** or a table says **The query failed** | Its ‹› panel shows the error and which version of the definition ran | A definition that doesn't run on the current data, usually a new version: run its copy in D1 to see the same error, then fix it with another version |
| A panel says **Definition: the built-in copy** (and the status line *defined by the built-in copy*) | `SELECT * FROM market_publish` in D1 (see Common tasks): is there a `market_metrics` row? | No row: the definitions haven't been published since the table was added; re-run **Lakehouse transform**. A row: the browser still has an older answer for up to 5 minutes; reload with **Disable cache** ticked |
| `x-cache: D1` on every load (DevTools → Network → `scanner`) | Tick **Disable cache** and wait a minute: the browser keeps its copy for 5 minutes, and KV remembers a missing key for up to a minute | Still `D1`: the ready-made answer is missing; see the publish summary's **Scanner answer**, or re-run **Lakehouse transform** |
| Insights says **The lakehouse hasn't published the history** | `SELECT * FROM market_publish WHERE tbl = 'market_events'` in D1 | No row: the publish hasn't sent the Insights file yet (the first after step 32 is deployed), or its last step failed: see the publish summary's `market_events` and `market_hours` rows. The live graph works without it |
| Insights says **The history couldn't be loaded** or **couldn't be unpacked** | The message, and DevTools → Network → `insights` | A 404: no file in KV (re-run **Lakehouse transform**). A file the browser can't unpack: build one locally with `--insights-file` and check it opens; **Try again** fetches it again |
| A ‹› window doesn't show the filter chosen on the page | The buttons at the top of the window | A window keeps the choices it opened with, and has its own buttons. Pressing ‹› under another choice opens a new window for it. Windows opened before 2026-11-01 stay as they were until closed |
| A graph doesn't change with **Moves** or **Over** | The *Follows* line under the graph's description, which is read from its own query | If it doesn't list that choice, the graph doesn't use it: the market by hour is the whole market, not a set of moves. If it should, the page is running an older definition: reload, and see the next row |
| The type chosen at the top changes nothing, or All moves shows empty graphs, just after a deploy | Reload the page. The ‹› window's *Definition: version N* line, against `market.semantic.metric_definitions` | A new page can run ahead of the definitions: they reach MEDUSA only when **Lakehouse transform** publishes them, so run it after a seed job. A page opened before a publish catches up within 5 minutes, and a reload within a minute. The Bitcoin card never follows the filter, on purpose ([ADR-037](decisions.md#adr-037-market-type-comes-from-a-reference-list-and-only-tested-markets-get-a-verdict)) |
| Markets says **Not in the lakehouse: …** | `SELECT * FROM market.gold.missing_days` | See **When a day is missing** above. The page shows what was last published, so a day that has just arrived goes when the next publish and the browser's 5-minute copy have passed |
| Markets says **The lakehouse is N days behind** | The latest **Lakehouse daily load** on GitHub, and `SELECT * FROM ops.logs.daily_etl_status` | The load failed, or Binance's files are late: see **When the daily run fails**. Nothing was published, so `missing_days` on the page can't say it |
| The playbook says **The numbers behind this table come with the lakehouse's next publish** | `SELECT * FROM market_publish WHERE tbl = 'market_outcomes'` in D1 | The Insights file on the page has no `market_outcomes` yet. Run **Lakehouse transform**, or wait for the daily run; a page picks up the new file within 5 minutes |
| A graph looks wrong | Its ‹› window: the query as it runs, its raw result, **Copy for Databricks** | Run the copy in Databricks (it reads `market.gold.intraday_events` and `market.gold.hour_drift` themselves); if Databricks agrees, the graph drew its result correctly and the question is about the data. The table under each graph is the same result |
| A graph says **The query doesn't return …, which this graph draws** | The column it names, in the window's raw result | A version of the definition that no longer returns a column the chart uses: rename it back in a new version (Save refuses such a version, so it was changed in Databricks) |

## When saving a definition fails

A calculation window shows the server's message in its save form. Nothing is half saved: either the
`MERGE` added the version or it changed nothing.

| Message (HTTP status) | Cause | Fix |
|---|---|---|
| *Saving isn't set up on this MEDUSA* (503); no **Save** button | `DATABRICKS_HOST`, `DATABRICKS_CLIENT_ID` or `DATABRICKS_CLIENT_SECRET` is missing in Cloudflare | Save the three secrets (README, "Saving the Markets definitions") and deploy |
| *A query must start with SELECT or WITH*, *Only one statement*, *… isn't a parameter the page fills in* (400) | The query breaks one of the three rules (the window checks them first, so this means an old window) | Fix the query; a comment can go after `SELECT`, not before it |
| *There is no definition with that name* (404) | The window was opened for a definition MEDUSA doesn't have | Reload the Markets page |
| *… changed since this window loaded it* (409) | Someone (or another window) saved a newer version first | Reload the window: it shows the version now in use. Your text stays in the editor until the window closes, so copy it first |
| *The lakehouse's definitions haven't been published to MEDUSA yet* (409) | D1 has no `market_metrics` | Apply migration 004 and re-run **Lakehouse transform** |
| *You've saved 20 times today* or *MEDUSA has saved as many times today …* (429) | The daily allowance (20 per account, 300 in all; history reads and reloads: 60 and 600) | Wait until the next day; the counts are kept in D1's `attempts` table (`kind` `metricSave` or `metricRead`) |
| *Databricks refused MEDUSA's sign-in* (502) | The service principal's OAuth secret was deleted or expired, or the client id is wrong | Generate a new secret on the service principal's **Secrets** tab, then `npx wrangler@4 secret put DATABRICKS_CLIENT_SECRET` |
| *MEDUSA's Databricks login can't use the Serverless Starter Warehouse* (502) | The service principal lost **Can use** on the warehouse, or the warehouse was renamed | Give it **Can use** again, or set `DATABRICKS_WAREHOUSE_ID` |
| *Databricks couldn't run it (… INSUFFICIENT_PERMISSIONS …)* (502) | A grant on `market.semantic` or a definitions table is missing | Run the `GRANT`s in "The Markets save login" below |
| *Databricks took too long to answer* (502) | The warehouse took more than about a minute and a half to wake | Try again; if Databricks saved it after all, it appears with the next publish or **Reload** |
| *Saved … (MEDUSA's copy catches up with the next daily publish)* | Databricks has the version, but writing MEDUSA's copy failed | Nothing to fix: the next publish, or the owner's **Reload**, copies it |
| *Only the owner's account reloads the definitions* (403) | **Reload** was called by another account | Expected: other accounts get changes made in Databricks with the daily publish |

## Incidents

| Date | What happened | Cause | Fix |
|---|---|---|---|
| 2026-12-08 to 12-16 | Every daily load failed from 8 to 15 December (runs 60 to 67), and a hand-started one on 16 December (run 68); the Markets page stopped at 6 December. | GitHub started the scheduled runs after midnight UTC, so they asked for a day Binance hadn't published (*NOT READY*), and the recheck was skipped. Run 67 then met the Databricks compute block (no website visit for days). The backfill's first batch of four days failed the upload four times: 16 uploads at once brought on Databricks' `500` bursts; three days (12 at once) went through. | The owner opened the Databricks website; **Lakehouse backfill** for 10 to 12, 7 to 9 and 13 December went through and was transformed: every day to 14 December complete in gold. Since 16 December uploads send 8 files at once and wait longer between tries; a late scheduled run loads the day it was scheduled for, and the recheck runs even when the load fails ([issue 49](../../docs/issue-log.md#issue-49)). |
| 2026-11-29 to 12-06 | The upload failed again on 29 November and 2, 4 and 6 December (runs 51, 54, 56 and 58); on 8 December the Markets page was days behind. Four days, 28 November and 1, 3 and 5 December, had every candle file and a manifest but only 192, 287, 460 and 108 of about 780 metrics files. | The same 500 bursts from Databricks' file service. The manifest went up before the metrics (`databricks fs cp -r` goes alphabetically), so the recheck took those days as finished; and `gold.coin_daily` rebuilt only days with new candles. | **Run workflow** for 6 December (run 59) and **Lakehouse backfill** 28 November to 5 December on 7 December loaded the missing files into bronze and silver. On 8 December the manifests go up last (`ingest/upload_landing.sh`) and `coin_daily` also rebuilds days that got new metrics; **Lakehouse transform** by hand (run 20) then rebuilt the four days in gold: 778 or 781 coins with metrics, like the days around them ([issue 48](../../docs/issue-log.md#issue-48)). |
| 2026-11-26 and 27 | The scheduled daily loads of 25 and 26 November's data (runs 47 and 48) failed at *Upload to the landing volume*, 3 tries each. The landing volume had 585 of 904 candle files for 25 November and 750 for 26 November, with no metrics or manifest. The Markets page stayed on 24 November. | Databricks' file service answered `500` to 36 and 34 uploads, in bursts where about 10 uploads in progress failed at the same moment, three per run (`system.access.audit`). Databricks' side: the command-line tool was the same version every day, and the same upload worked 50 minutes later. | **Run workflow** by hand with the day 2026-11-26 at 22:58 UTC on 27 November (run 49): both uploads without an error, the recheck loaded 25 November again, transform and publish green; both days 904 coins, complete. No code change ([issue 48](../../docs/issue-log.md#issue-48)). |
| 2026-11-20 | The scheduled daily load (19 November's data) failed at bronze at 21:25 UTC: `RESOURCE_EXHAUSTED`, 6 tries in 10 minutes. The SQL warehouse refused queries at 22:58, 23:08 and 23:32 UTC. The Markets page stayed on 18 November. | Nobody had used the Databricks website since 16 November 16:52 UTC (4.2 days), so Databricks had blocked compute ([When Databricks blocks compute](#when-databricks-blocks-compute)). Found this day by comparing the refusals of 9, 14, 15 and 20 November with the website logins in Databricks' audit log. | The owner logged in on the website at about 23:36 UTC: the page asked to contact the admin to unblock, and the workspace link under the message opened the workspace. `SELECT 1` in the SQL editor worked at 23:37, and the command-line check 12 seconds later. Not re-run: left to the next daily run, which takes 19 and 20 November through. No code change. |
| 2026-11-14 | The scheduled daily loads of 14 and 15 November (13 and 14 November's data) failed at bronze with `RESOURCE_EXHAUSTED`: 6 tries each, 18:51–19:01 and 19:30–19:41 UTC. The Markets page stayed on 12 November. | Nobody had used the Databricks website since 10 November 00:33 UTC (4.8 and 5.8 days), so Databricks had blocked compute ([When Databricks blocks compute](#when-databricks-blocks-compute); found on 20 November). | The owner logged in on the website on 16 November at 16:52 UTC (SQL editor), which lifted the block; that night's run (22:56 UTC) took 13, 14 and 15 November through. Nothing re-run, no code change. |
| 2026-11-09 | The scheduled daily load (8 November's data) started at 23:02 UTC and failed at bronze: Databricks wouldn't start compute (`RESOURCE_EXHAUSTED`). The SQL warehouse had already refused a query at 19:02 UTC. The Markets page stayed on 7 November until the re-run. | Nobody had used the Databricks website since 4 November 11:41 UTC; the last hands-on work was a job started by hand early on 5 November (4.7 days before). Databricks blocks compute for a workspace nobody has visited for about 4 days ([When Databricks blocks compute](#when-databricks-blocks-compute)). That was only found on 20 November, so [issue 47](../../docs/issue-log.md#issue-47) calls the cause unknown. | The owner logged in on the website at 00:33 UTC on 10 November, which lifted the block (not known at the time); **Re-run failed jobs** at 00:35 UTC then built, tested and published; **Lakehouse log run** filled in the missed log rows. No code change. |
| 2026-10-28 | Binance's daily archive left out every coin's candles for 2026-10-28; its metrics and raw trades were there, and the days either side came on time. The runs of 29 October stopped at the download check. The next day's run loaded the 29th, and everything looked healthy: gold had no row for the 28th, the 29th had no daily returns, and no test or page showed it. Found by a person's query on 31 October. | Tests look at rows that exist, a daily load only fetches its own day, and the recheck only covers days with a manifest. The source's gap is Binance's; ours was not noticing. | `gold.missing_days`, a warning test, a warning on the Markets page and a daily catch-up for the last 7 days ([ADR-036](decisions.md#adr-036-a-missing-day-is-found-against-the-calendar-shown-on-the-page-and-tried-again-for-a-week)). The day itself: October's monthly file skips it too, so on 4 November it was rebuilt from Binance's trades with **Lakehouse repair day** ([step 32b](steps/32b-repair-a-day.md)): 886 markets, 751 from trades and 135 dead contracts flat, every minute there. |
| 2026-10-25 | The first real save, version 2 of `bitcoin`, was removed by hand in the Databricks SQL editor (a `DELETE` of version 2 and an `UPDATE` making version 1 current again). MEDUSA kept running version 2 until **Lakehouse transform** republished the definitions at 05:46 UTC. | MEDUSA's copy changes only with a save from the page or a publish, so a hand change in Databricks waited for the next publish. | Undo now means **Use this version again**, which saves the old SQL as the next version; the owner's **Reload** brings any hand change to MEDUSA in seconds ([step 28](steps/28-editing-the-definitions.md)). |
| 2026-10-21 | The first scheduled daily load (for 2026-10-20) failed in the download step: `FAILED metrics ATHUSDT 2026-10-20: [Errno 104] Connection reset by peer` (1,527 saved, 280 missing, 1 failed). Re-run at 21:51 UTC: all 872 coins loaded and every test passed; no data was lost. | 1. The downloader retried a connection that failed to open, but not one that dropped mid-download. 2. GitHub started the 06:00 schedule at 11:19, before Binance had finished publishing: 88 coins' candle files appeared only at 11:55. Without the network error, the day would have loaded without those coins. | Mid-download errors are retried; the schedule moved to 13:00 UTC; the download step refuses a day that isn't fully published ([ADR-021](decisions.md#adr-021-load-a-day-only-after-binance-has-finished-publishing-it)). |

## The Markets save login (service principal)

Saving a definition from a Markets window (step 28), reading its history and the owner's **Reload**
make MEDUSA's server work in Databricks. It signs
in as its own service principal, `medusa-markets-writer`, never with a person's token, and that login
can do nothing else:

| Permission | Why |
|---|---|
| **Can use** on the Serverless Starter Warehouse | To run its statements |
| `USE CATALOG` on `market`, `USE SCHEMA` on `market.semantic` | To reach the two tables |
| `SELECT, MODIFY` on `market.semantic.metric_definitions` and `market.semantic.user_metric_definitions` | To add and close versions; nothing else in the lakehouse is readable (`market.gold` is refused: `INSUFFICIENT_PERMISSIONS`) |

It signs in with an OAuth secret (client credentials) and asks for the **`sql`** scope: on Free Edition
the usual `all-apis` scope is refused (`Scopes 'all-apis' are not assigned to the client`), and the
SQL Statement API needs only `sql`. Each save gets a new one-hour token.

To set it up again: Settings → Identity and access → Service principals → Add new; on its page,
Secrets → Generate secret; the warehouse's Permissions → Can use; then, in the SQL editor (the
Application ID in backticks):

```sql
GRANT USE CATALOG ON CATALOG market TO `APPLICATION-ID`;
GRANT USE SCHEMA ON SCHEMA market.semantic TO `APPLICATION-ID`;
GRANT SELECT, MODIFY ON TABLE market.semantic.metric_definitions TO `APPLICATION-ID`;
GRANT SELECT, MODIFY ON TABLE market.semantic.user_metric_definitions TO `APPLICATION-ID`;
```

Then save the secrets in Cloudflare (README, "Saving the Markets definitions"). Never type the secret
where it shows on screen or stays in a command's history.

If a deleted account's versions are still in Databricks (its deletion couldn't reach Databricks), remove
them in the SQL editor: `DELETE FROM market.semantic.user_metric_definitions WHERE account_id = <number>`.

## Secrets and renewals

| Credential | Where it lives | Expires | Renew by |
|---|---|---|---|
| CLI token (your computer) | `~/.databrickscfg` (outside the repository) | 90 days after creation | Generate a new token in Databricks, then run `databricks configure` |
| dbt token (`medusa-dbt-local`) | Windows user environment variable `DBT_ENV_SECRET_DATABRICKS_TOKEN` | 90 days after creation | Generate a new token, edit the variable, open a new terminal |
| GitHub Actions token (`github-actions-medusa`) | GitHub secret `DATABRICKS_TOKEN` | ~18 January 2027 | Generate a new token in Databricks → GitHub Settings → Secrets → `DATABRICKS_TOKEN` → update → revoke the old token |
| Workspace address | GitHub secret `DATABRICKS_HOST` | Never | Only if the workspace changes |
| MEDUSA ingest token | Cloudflare secret `MARKET_INGEST_TOKEN` and GitHub secret `MEDUSA_INGEST_TOKEN` (the same value) | Never | If it may have leaked: generate a new one (`node -e "console.log(require('crypto').randomBytes(32).toString('base64url'))"`), `npx wrangler@4 secret put MARKET_INGEST_TOKEN`, update the GitHub secret |
| MEDUSA's address | GitHub secret `MEDUSA_URL` | Never | Only if the app's address changes |
| Markets save login (service principal `medusa-markets-writer`) | Cloudflare secrets `DATABRICKS_HOST`, `DATABRICKS_CLIENT_ID`, `DATABRICKS_CLIENT_SECRET` | The OAuth secret's own expiry (shown on its Secrets tab) | Databricks: the service principal → **Secrets** → **Generate secret**, then `npx wrangler@4 secret put DATABRICKS_CLIENT_SECRET`, then delete the old secret |
| Whose saves are shared | Cloudflare secret `MARKET_OWNER_ID` (an account number) | Never | Only if the owner's account changes |
| MEDUSA's ops export token | Cloudflare secret `OPS_EXPORT_TOKEN` and GitHub secret `MEDUSA_OPS_TOKEN` (the same value); it can only read MEDUSA's error lines and server events, without accounts | Never | Without showing it: `node -e` the token into a JSON file in the temp folder and the clipboard, `npx wrangler@4 secret bulk <file>`, paste it into the GitHub secret, delete the file and clear the clipboard ([step 31](steps/31-ops-log-tables.md)) |

Tokens are never pasted into chat, files or commits. A secret's value is never shown again after
saving; it can only be replaced.

## Costs and limits

Everything runs on free plans: GitHub Actions (public repository), Databricks Free Edition and
Binance's public archive. Free Edition has a fair-use policy whose limits aren't published; going over
them can stop compute for the rest of the day (data is kept). That hasn't been seen here: MEDUSA uses a
few DBUs a day.

The refusals of 9, 14, 15 and 20 November 2026 were a different block, for a workspace nobody had used on
the website for about 4 days: see [When Databricks blocks compute](#when-databricks-blocks-compute), which
also has the query for the compute used each day.
