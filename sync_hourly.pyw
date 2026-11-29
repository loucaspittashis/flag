"""
Forever Gold Router - silent hourly sync.

Windows Task Scheduler runs this file every hour with pythonw.exe, so no
console window pops up. It runs sync_trends.py with your default settings and
writes what happened to sync_data/sync.log (newest runs at the bottom).
"""
import contextlib
import io
import sys
import time
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOG = HERE / "sync_data" / "sync.log"
KEEP_LINES = 2000

sys.path.insert(0, str(HERE))


def main():
    LOG.parent.mkdir(exist_ok=True)
    buf = io.StringIO()
    status = "OK"
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
        try:
            import sync_trends
            sys.argv = ["sync_trends.py"]
            sync_trends.main()
        except SystemExit as e:
            if e.code not in (0, None):
                status = "FAILED"
                print(e.code)
        except Exception:
            status = "FAILED"
            traceback.print_exc()

    stamp = time.strftime("%Y-%m-%d %H:%M:%S")
    entry = f"\n===== {stamp}  {status} =====\n{buf.getvalue()}"
    old = LOG.read_text(encoding="utf-8").splitlines(keepends=True) if LOG.exists() else []
    LOG.write_text("".join(old[-KEEP_LINES:]) + entry, encoding="utf-8")


if __name__ == "__main__":
    main()
