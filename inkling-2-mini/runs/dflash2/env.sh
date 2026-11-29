# shared settings for the DFlash2 batches (sourced by the batch scripts)
R=/home/davidhatley/Projects/3060-recipes/inkling-2-mini
export INK_PORT=8111 INK_LOGDIR=$R/runs/dflash2
export INK_BIN=/mnt/scratch/llama.cpp/master-f6d944f6d/bin
DQ8=/mnt/models/llm/inkling-2-mini-dflash2/local/Inkling-2-Mini-DFlash2-Q8_0.gguf
DBF=/mnt/models/llm/inkling-2-mini-dflash2/local/Inkling-2-Mini-DFlash2-BF16.gguf
dfl() { echo --spec-draft-model "${2:-$DQ8}" --spec-type draft-dflash2 --spec-draft-n-max "$1" --spec-draft-ngl 99; }
cd $R
