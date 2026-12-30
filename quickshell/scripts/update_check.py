#!/usr/bin/env python3
"""Safe, cached HyprHub Quickshell update checker.

Checks upstream git status when inside a git checkout, otherwise polls
GitHub Releases API (HTTPS only, capped size, cooldown cache) with fallback
to raw VERSION on github.com/hyprHub/quickshell.
"""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

REPO_URL = "https://github.com/hyprHub/quickshell.git"
RELEASES_API_URL = "https://api.github.com/repos/hyprHub/quickshell/releases/latest"
RAW_VERSION_URL = "https://raw.githubusercontent.com/hyprHub/quickshell/main/VERSION"
CACHE_TTL_SECONDS = 6 * 3600
MAX_API_BYTES = 65536


def parse_ver(s):
    m = re.search(r"(\d+)\.(\d+)\.(\d+)", (s or "").strip())
    return tuple(int(x) for x in m.groups()) if m else None


def local_version(root):
    vf = root / "VERSION"
    if vf.is_file():
        return vf.read_text(encoding="utf-8", errors="ignore").strip()
    return "0.0.0"


def cache_path():
    state_home = os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local" / "state")
    return Path(state_home) / "hyprhub-shell" / "update-check.json"


def read_cache(cur_ver, ttl=CACHE_TTL_SECONDS):
    cp = cache_path()
    if cp.is_symlink() or not cp.is_file():
        return None
    try:
        data = json.loads(cp.read_text(encoding="utf-8"))
        if not isinstance(data, dict):
            return None
        if data.get("current") != cur_ver:
            return None
        checked_at = float(data.get("checked_at", 0))
        if (time.time() - checked_at) < ttl:
            return data
    except (OSError, ValueError, TypeError):
        return None
    return None


def write_cache(payload):
    cp = cache_path()
    try:
        if cp.is_symlink():
            return
        cp.parent.mkdir(parents=True, exist_ok=True)
        tmp = cp.with_suffix(".tmp")
        if tmp.is_symlink():
            return
        tmp.write_text(json.dumps(payload), encoding="utf-8")
        tmp.replace(cp)
    except OSError:
        pass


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
            return {
                "available": count > 0,
                "commits": count,
                "files": 0,
                "bytes": 0,
                "repo": REPO_URL,
                "source": "git",
            }
    except (OSError, subprocess.SubprocessError):
        pass
    return None


def fetch_latest_release():
    req = urllib.request.Request(
        RELEASES_API_URL,
        headers={
            "User-Agent": "HyprHub-Updater",
            "Accept": "application/vnd.github+json",
        },
    )
    with urllib.request.urlopen(req, timeout=6) as resp:
        raw = resp.read(MAX_API_BYTES).decode("utf-8", errors="ignore")
    data = json.loads(raw)
    if not isinstance(data, dict):
        return None, None
    tag = str(data.get("tag_name") or "").strip()
    html_url = str(data.get("html_url") or REPO_URL).strip()
    if not html_url.startswith("https://github.com/hyprHub/quickshell"):
        html_url = REPO_URL
    return (tag or None), html_url


def check_remote_version(cur_ver, use_cache=True):
    if use_cache:
        cached = read_cache(cur_ver)
        if cached is not None:
            return cached

    cur_t = parse_ver(cur_ver)
    now = int(time.time())
    latest = None
    release_url = REPO_URL
    source = "none"

    try:
        tag, html_url = fetch_latest_release()
        if tag and parse_ver(tag):
            latest = tag.lstrip("vV")
            release_url = html_url
            source = "github_release"
    except (urllib.error.URLError, OSError, TimeoutError, ValueError, json.JSONDecodeError):
        pass

    if latest is None:
        try:
            req = urllib.request.Request(RAW_VERSION_URL, headers={"User-Agent": "HyprHub-Updater"})
            with urllib.request.urlopen(req, timeout=5) as resp:
                rem_ver = resp.read(64).decode("utf-8", errors="ignore").strip()
            if parse_ver(rem_ver):
                latest = rem_ver.lstrip("vV")
                source = "raw_version"
        except (urllib.error.URLError, OSError, TimeoutError, ValueError):
            pass

    rem_t = parse_ver(latest) if latest else None
    result = {
        "available": bool(cur_t and rem_t and rem_t > cur_t),
        "current": cur_ver,
        "latest": latest or cur_ver,
        "commits": 1 if (cur_t and rem_t and rem_t > cur_t) else 0,
        "files": 0,
        "bytes": 0,
        "repo": REPO_URL,
        "url": release_url,
        "source": source,
        "checked_at": now,
    }
    if source != "none":
        write_cache(result)
    return result


def main():
    root = Path(__file__).resolve().parent.parent
    cur = local_version(root)
    force = "--force" in sys.argv
    if "--check" in sys.argv:
        git_res = check_git(root)
        if git_res is not None:
            git_res["current"] = cur
            print(json.dumps(git_res))
            return 0
        print(json.dumps(check_remote_version(cur, use_cache=not force)))
        return 0
    print(f"HyprHub Quickshell v{cur}")
    print(f"Repo: {REPO_URL}")
    info = check_git(root) or check_remote_version(cur, use_cache=not force)
    if info.get("available"):
        print(f"Yangilanish mavjud: {info.get('latest', info.get('commits'))}")
        if info.get("url"):
            print(f"Havola: {info['url']}")
    else:
        print("Siz eng so'nggi versiyadasiz (yoki internet/repo tekshirib bo'lmadi).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
