# b02: KV type at depth (MLA latent cache): llama-bench tg64 after 32k and 131k tokens, ncmoe 19, ub 1024
tools/lbench.sh lb02-kv-f16-depth -p 0 -n 64 -r 1 -d 32768,131072 -ub 1024 -ngl 99 -ncmoe 19 -ctk f16 -ctv f16 || echo "lb02 FAILED"
tools/lbench.sh lb03-kv-q8-depth -p 0 -n 64 -r 1 -d 32768,131072 -ub 1024 -ngl 99 -ncmoe 19 -ctk q8_0 -ctv q8_0 || echo "lb03 FAILED"
