#!/usr/bin/env bash
R=/home/davidhatley/Projects/3060-recipes/inkling-2-mini
while pgrep -f "batch4b-image.sh" >/dev/null; do sleep 15; done
echo "### batch5 $(date +%T)"; DUBS=512 $R/tools/gpu_batch.sh $R/runs/r4/batch5-dflash2.sh
echo "### batch7 $(date +%T)"; UUB=512 $R/tools/gpu_batch.sh $R/runs/r4/batch7-unc-gate.sh
echo "### chain done $(date +%T)"
