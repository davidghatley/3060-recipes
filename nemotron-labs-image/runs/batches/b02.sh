# b02: validity probe at the card's own size and prompt (fox@1024x1024, seeds 42 and 43) on the stock --fit layout
NL_PROFILE=stock NL_STOCK_NGL=none KEYS=fox@1024x1024 SEEDS=42,43 tools/run.sh s02-fit-fox1024 img || echo "s02 FAILED rc=$?"
