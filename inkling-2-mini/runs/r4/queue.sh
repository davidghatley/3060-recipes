#!/usr/bin/env bash
# usage: queue.sh <batch.sh> ...   for each batch: wait for an idle CPU (outside the lock), then one gpu_run hold
R=/home/davidhatley/Projects/3060-recipes/inkling-2-mini
for b in "$@"; do
  echo "### $b queued $(date +%T)"
  $R/runs/r4/wait_idle.sh 7200 || { echo "### $b skipped: host busy"; continue; }
  $R/tools/gpu_batch.sh $R/runs/r4/$b
  echo "### $b finished $(date +%T) rc=$?"
done
