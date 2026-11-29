"""Print a GGUF header and a per-tensor-kind byte table (gguf-py from the llama.cpp tree; needs numpy).
    /mnt/scratch/envs/llama-convert-b12242/bin/python -I tools/gguf_info.py <file.gguf> ..."""
import sys, collections
sys.path.insert(0,'/mnt/scratch/llama.cpp/src-master/gguf-py')
from gguf import GGUFReader
for f in sys.argv[1:]:
  r=GGUFReader(f)
  print('=====',f,len(r.tensors))
  for k,v in r.fields.items():
    if k.startswith('tokenizer.ggml.') and k not in ('tokenizer.ggml.model','tokenizer.ggml.pre','tokenizer.ggml.bos_token_id','tokenizer.ggml.eos_token_id'): continue
    if k=='tokenizer.chat_template': print(k,'len',len(bytes(v.parts[-1]))); continue
    try: val=v.contents()
    except Exception: val='?'
    print(k, str(val)[:200])
  c=collections.Counter(); sz=collections.Counter()
  for t in r.tensors:
    n=t.name.split('.'); key='.'.join(n[2:]) if n[0]=='blk' else t.name
    c[(key,t.tensor_type.name)]+=1; sz[(key,t.tensor_type.name)]+=t.n_bytes
  for (k,ty),n in sorted(c.items()): print(f'  {k:40s} {ty:8s} x{n}  {sz[(k,ty)]/2**20:.0f} MiB')
