from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path


def run(cmd: list[str], cwd: Path) -> int:
    print(f"$ {' '.join(cmd)}")
    return subprocess.call(cmd, cwd=str(cwd))


def read_version(modinfo: Path) -> str | None:
    text = modinfo.read_text(encoding="utf-8")
    m = re.search(r'^version\s*=\s*"([^"]+)"', text, re.M)
    return m.group(1) if m else None


def assert_version_sync(work_modinfo: Path, release_modinfo: Path) -> int:
    work_v = read_version(work_modinfo)
    rel_v = read_version(release_modinfo)
    if work_v is None or rel_v is None:
        print("[FAIL] Cannot read version from modinfo.lua")
        return 1
    if work_v != rel_v:
        print(f"[FAIL] Version mismatch: work={work_v}, release={rel_v}")
        return 1
    print(f"[OK] Version sync: {work_v}")
    return 0


def assert_checklist_exists(repo: Path) -> int:
    checklist = repo / "0.6.0实机回归清单.md"
    if not checklist.exists():
        print(f"[FAIL] Missing checklist: {checklist}")
        return 1
    print(f"[OK] Checklist exists: {checklist.name}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Local release gate checks")
    parser.add_argument("--repo", required=True, help="Work repo path")
    parser.add_argument("--release", required=True, help="Release output path")
    args = parser.parse_args()

    repo = Path(args.repo)
    release = Path(args.release)

    failures = 0
    failures += run([sys.executable, "-m", "pytest", "-q"], repo)
    failures += assert_version_sync(repo / "modinfo.lua", release / "modinfo.lua")
    failures += assert_checklist_exists(repo)

    if failures != 0:
        print("[GATE] FAILED")
        return 1

    print("[GATE] PASSED")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
