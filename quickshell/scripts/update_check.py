#!/usr/bin/env python3
"""Safe HyprHub Quickshell update checker (compares VERSION against github.com/hyprHub/quickshell)."""
import json
from pathlib import Path
import re
import subprocess
import sys
import urllib.error
import urllib.request

REPO_URL = "https://github.com/hyprHub/quickshell.git"
RAW_VERSION_URL = "https://raw.githubusercontent.com/hyprHub/quickshell/main/VERSION"


def parse_ver(s):
    m = re.search(r"(\d+)\.(\d+)\.(\d+)", (s or "").strip())
    return tuple(int(x) for x in m.groups()) if m else None


def local_version(root):
    vf = root / "VERSION"
    if vf.is_file():
        return vf.read_text(encoding="utf-8", errors="ignore").strip()
    return "0.0.0"


def check_git(root):
    if not (root / ".git").exists():
        return None
    try:
        r = subprocess.run(
            ["git", "-C", str(root), "rev-list", "--count", "HEAD..@{upstream}"],
            capture_output=True, text=True, timeout=5
        )
        if r.returncode == 0 and r.stdout.strip().isdigit():
            count = int(r.stdout.strip())
            return {"available": count > 0, "commits": count, "files": 0, "bytes": 0, "repo": REPO_URL}
    except (OSError, subprocess.SubprocessError):
        pass
    return None


def check_remote_version(cur_ver):
    cur_t = parse_ver(cur_ver)
    try:
        req = urllib.request.Request(RAW_VERSION_URL, headers={"User-Agent": "HyprHub-Updater"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            rem_ver = resp.read(64).decode("utf-8", errors="ignore").strip()
        rem_t = parse_ver(rem_ver)
        if cur_t and rem_t:
            return {
                "available": rem_t > cur_t,
                "current": cur_ver,
                "latest": rem_ver,
                "commits": 1 if rem_t > cur_t else 0,
                "files": 0,
                "bytes": 0,
                "repo": REPO_URL,
            }
    except (urllib.error.URLError, OSError, TimeoutError, ValueError):
        pass
    return {
        "available": False,
        "current": cur_ver,
        "commits": 0,
        "files": 0,
        "bytes": 0,
        "repo": REPO_URL,
    }


def main():
    root = Path(__file__).resolve().parent.parent
    cur = local_version(root)
    if "--check" in sys.argv:
        git_res = check_git(root)
        if git_res is not None:
            git_res["current"] = cur
            print(json.dumps(git_res))
            return 0
        print(json.dumps(check_remote_version(cur)))
        return 0
    print(f"HyprHub Quickshell v{cur}")
    print(f"Repo: {REPO_URL}")
    info = check_git(root) or check_remote_version(cur)
    if info.get("available"):
        print(f"Yangilanish mavjud: {info.get('latest', info.get('commits'))}")
    else:
        print("Siz eng so‘nggi versiyadasiz (yoki internet/repo tekshirib bo‘lmadi).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
