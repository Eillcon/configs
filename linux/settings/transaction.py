"""Apply appearance and desktop drafts together, with a single deployment lock."""
import argparse
from contextlib import ExitStack, contextmanager
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "linux/tools"), str(ROOT / "linux")]
import deploy
from appearance import editor as appearance
from settings import editor as desktop


@contextmanager
def edits(root, home, request, output, check_live=True):
    deploy.require(isinstance(request, dict) and request and set(request) <= {"appearance", "desktop"}, "Invalid combined settings request")
    with ExitStack() as stack:
        if "appearance" in request:
            stack.enter_context(appearance.edit_source(root, home, request["appearance"], output))
        if "desktop" in request:
            stack.enter_context(desktop.edit(root, request["desktop"], check_live))
        yield


def save(root, home, request, runner=deploy.run_chezmoi, check_live=True):
    output = {}
    deploy.execute(home, None, "apply", root=root, runner=runner,
                   source_edit=edits(root, home, request, output, check_live))
    return {"appearance": output.get("appearance"),"appearanceSnapshot": output or None}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("request")
    args = parser.parse_args()
    try:
        print(json.dumps(save(ROOT, deploy.safe_live_home(), json.loads(args.request))))
    except (ValueError, OSError, TypeError, KeyError, subprocess.SubprocessError) as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
