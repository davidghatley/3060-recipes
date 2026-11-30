"""Run the shared coding eval with the historical Inkling CLI defaults."""
import os
from pathlib import Path
import runpy

ROOT = Path(__file__).resolve().parents[1]

if __name__ == "__main__":
    runpy.run_path(
        str(ROOT.parent / "scripts/codeeval.py"),
        init_globals={
            "DEFAULT_URL": "http://127.0.0.1:" + os.environ.get("INK_PORT", "8085"),
            "DEFAULT_OUT": str(ROOT / "runs"),
        },
        run_name="__main__",
    )
