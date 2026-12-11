# Rosetta on one RTX 3060: ceilings

Only what differs from the base model's ceilings ([../inkling-2-mini/THEORY.md](../inkling-2-mini/THEORY.md)).

## Per token: nothing changes

A merged LoRA changes weight values, not tensor shapes or types. `Rosetta-IQ4_NL.gguf` has the same 17.6 GB of tensors in
the same types as ggml-org's IQ4_NL file (`runs/check-types.txt`), so bytes read per token, and with them the base recipe's
ceilings, carry over: about 50 tok/s decode with the loop-core experts on the GPU (measured bandwidth 342 GB/s VRAM, 57 GB/s
RAM), and the base recipe's measured 32.9 tok/s at 64k / ubatch 1024 is 66% of that (30.3 tok/s, 61%, on the 48k / ubatch 512
profile used here). Any difference between the two files in tok/s is noise or a
measurement error, and the speed gate treats it that way.

## Per function: the adapter moves the token count, not the token rate

Time for one decompiled function ≈ prompt tokens ÷ prefill rate + output tokens ÷ decode rate. The paper's Track B averages
(sampled through Tinker, full precision): base model 5,423 output tokens per function at low effort, Rosetta 2,048 (−62%);
at high effort 14,402 vs 8,783. At the base recipe's 32.9 tok/s that is 165 s vs 62 s of decode per function at low effort
before any prompt time, if the 4-bit merged file keeps the behaviour. That "if" is the thing to measure (PLAN.md).

Measured (PLAN.md #7): 4,961 vs 2,196 output tokens per function, and 179 s vs 87 s per function including the prompt.

## Why the adapter is merged, not loaded at run time

llama-server can apply a LoRA at load, but for this adapter on this card:
- the two expert projections w1 and w3 are one fused GGUF tensor, so their adapters become one rank-64 adapter on a
  128 × 2304 × 2304 tensor; with the down projection that is about 5 GB of adapter weights in F32 (2.5 GB in F16), of which
  the loop-core layers' share (half of it) has to sit next to their experts on the GPU, and the base layout already loads
  at 11.85 GB of the card's 12 at ubatch 1024 (`../inkling-2-mini/RESULTS.md`);
- a runtime adapter adds two matrix products per adapted tensor per token. A much smaller Inkling adapter (attention only)
  cost 7% of decode when applied at run time, 27.0 vs 29.0 tok/s (`../inkling-2-mini-uncensored/RESULTS.md`); a merged file
  costs nothing per token.
Not measured here: no runtime-adapter GGUF was built.
