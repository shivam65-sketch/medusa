#!/usr/bin/env bash
# Upload ../data/landing to the Databricks landing volume, with the manifests last.
#
# A day's manifest (manifests/date=YYYY-MM-DD/manifest.csv) tells the daily recheck that the day
# finished loading, and the recheck never loads a day with a manifest again. `databricks fs cp -r`
# goes through the folders in alphabetical order (klines_1m, manifests, metrics), so an upload that
# broke during the metrics used to leave the manifest behind, and those metrics were never loaded
# (issue 48). Now the manifests go up only after every other file is in: an upload that fails
# leaves no manifest, and the next daily run loads that day again in full.
#
# Databricks can turn requests away (error 500, in bursts). The upload is safe to repeat
# (--overwrite writes the same checked files again), so a failed try is retried twice, waiting 2
# and then 4 minutes: the bursts can last 2-3 minutes, and shorter waits all fell inside one
# (issue 49). More than about 12 files at the same time brought the bursts on, so callers send 8.
#
# Run from lakehouse/ingest, signed in to Databricks (DATABRICKS_HOST and DATABRICKS_TOKEN):
#   bash upload_landing.sh 8         (8 = files uploaded at the same time)
set -u

concurrency="${1:-8}"
target="dbfs:/Volumes/market/landing/binance"

has_files() { [ -d "$1" ] && [ -n "$(find "$1" -type f -print -quit)" ]; }

if ! has_files ../data/landing; then
  echo "Nothing to upload."
  exit 0
fi

# Set the manifests aside; ../data/last holds them in the same layout, so they land in the same place.
rm -rf ../data/last
if [ -d ../data/landing/manifests ]; then
  mkdir -p ../data/last
  mv ../data/landing/manifests ../data/last/manifests
fi

upload() {
  if has_files ../data/landing; then
    databricks fs cp -r ../data/landing "$target" --overwrite --concurrency "$concurrency" || return 1
  fi
  if has_files ../data/last; then
    echo "Every other file is in; uploading the manifests."
    databricks fs cp -r ../data/last "$target" --overwrite --concurrency "$concurrency" || return 1
  fi
}

for attempt in 1 2 3; do
  if upload; then
    exit 0
  fi
  if [ "$attempt" -lt 3 ]; then
    echo "Upload attempt $attempt failed; trying again in $((attempt * 2)) minutes."
    sleep $((attempt * 120))
  fi
done
echo "Upload failed 3 times."
exit 1
