# b07: ubatch trade on the f16 default (03): speed (8k prefill + decode) and a 32k cold prefill, between 03 controls
for c in "m03-ctl-g:5000:1024" "m10-ub2048-c4200:4200:2048" "m11-ub512-c5400:5400:512" "m03-ctl-h:5000:1024"; do
  IFS=: read -r l mib ub <<< "$c"
  RA_MOE_CACHE_MIB=$mib RA_UBATCH=$ub PP=8000,32000 tools/run.sh "$l" speedpp || echo "$l FAILED"
done
