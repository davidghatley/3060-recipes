#!/usr/bin/env bash
# the speed batches, one gpu_run hold each, after the fit chain; each waits for an idle host first
R=/home/davidhatley/Projects/3060-recipes/inkling-2-mini
while pgrep -f "chain-fit.sh" >/dev/null; do sleep 15; done
$R/runs/r4/queue.sh batch2c-lmnone.sh
