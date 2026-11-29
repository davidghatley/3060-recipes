# b19: image input through the BF16 projector: on the CPU next to each default profile, and on the GPU (2.5, 32k).
set -u
cd "$(dirname "$0")/../.."
i() { l=$1; shift; tools/srv.sh "$l" "$@" -- bash -c "python3 -I tools/image_test.py --label $l; python3 -I tools/srvtest.py --label $l --reps 6 --max 256 --depths 0; tools/mem.sh $l" || echo "SERVE_FAIL $l"; grep -E 'out of memory|image|mtmd|clip' runs/server-$l.log | grep -iE 'encod|slice|out of memory|took' | head -4; }
i b19-25-mmcpu VARIANT=2.5 NQ_MMPROJ=cpu
i b19-30-mmcpu VARIANT=3.0 NQ_MMPROJ=cpu
i b19-25-mmgpu VARIANT=2.5 NQ_MMPROJ=1
