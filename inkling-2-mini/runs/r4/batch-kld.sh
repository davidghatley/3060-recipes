# KLD of IQ4_NL on f6d944f6d against the cached Q8_0 logits (/mnt/models/llm/inkling-2-mini/kld/q8_0-*.bin, made on
# 29b52d398; the Q8_0 GGUF itself is not read). Two runs: tools/kld.sh as in rounds 1-2 (experts on the CPU, no op offload),
# and the shipped placement (core 6-17 on the GPU, op offload on) so the served path is checked too.
source /home/davidhatley/Projects/3060-recipes/inkling-2-mini/runs/r4/env.sh
export LD_LIBRARY_PATH=/mnt/scratch/envs/llama-build-cuda/lib
# (tools/kld.sh's experts-on-CPU pass was started and stopped at chunk 4 of 24: ~2 min per chunk on a busy host; log kept as
#  runs/kld/r4/stopped-expcpu-IQ4_NL-wiki.log. The served placement below is the comparison that matters.)
D=/mnt/models/llm/inkling-2-mini; out=runs/kld/r4
declare -A TEXT=([wiki]=/mnt/scratch/data/wikitext-2-dl/wikitext-2-raw/wiki.test.raw [code]=$R/runs/data/kld-code.txt)
for t in wiki code; do
  log=$out/IQ4_NL-coregpu-opon-$t.log
  $INK_BIN/llama-perplexity -m $D/Inkling-2-Mini-IQ4_NL.gguf -ngl 99 -ot 'blk\.([0-5]|1[89]|2[0-3])\.ffn_.*_exps=CPU' --fit off \
    -fa on -c 512 -b 512 -ub 512 -t 6 --chunks 24 -f "${TEXT[$t]}" --kl-divergence-base $D/kld/q8_0-$t.bin --kl-divergence \
    > $log 2>&1 < /dev/null || echo "FAILED coregpu $t"
  echo "== IQ4_NL core-on-GPU op-offload $t"; grep -E "Mean PPL\(Q\)|Mean    KLD|Same top p" $log || tail -3 $log
done | tee -a $out/summary.txt
