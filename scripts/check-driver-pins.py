#!/usr/bin/env python3
"""Check every config's DRIVER_PKG pin against the live package source
and open one bump PR per drifted config.

- DRIVER_METHOD=apt: the Ubuntu archive via the Launchpad API
  (series from SNAP_BASE, arch from TOOLKIT_SETUP).
- DRIVER_METHOD=l4t-extract: the NVIDIA Jetson repo Packages indexes.
- DRIVER_METHOD=tar-extract with DRIVER_COMPONENT: the snap store;
  the pin is the kernel-snap revision on DRIVER_COMPONENT_CHANNEL.
  The driver version in the DRIVER_PKG file name is not known from
  the store: the build checks it against the component and fails
  when the name is stale, so fix the name in the same bump PR.

Run with --check-only to print resolutions without git writes.
"""

import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

SERIES = {"core22": "jammy", "core24": "noble", "core26": "resolute"}
ARCH = {"jetson": "arm64", "sbsa": "arm64", "x86": "amd64"}
REVIEWERS = "seankingyang,rickwu666666,stanley31huang,baconYao"
CHECK_ONLY = "--check-only" in sys.argv


def run(cmd, **kw):
    return subprocess.run(
        cmd, check=True, capture_output=True, text=True, **kw
    ).stdout


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read().decode()


def dpkg_newer(a, b):
    """True when b is newer than a."""
    return (
        subprocess.run(["dpkg", "--compare-versions", b, "gt", a]).returncode
        == 0
    )


def parse_env(path):
    vals = {}
    for line in path.read_text().splitlines():
        m = re.match(r"^([A-Z_]+)=(.*)$", line)
        if m:
            vals[m.group(1)] = m.group(2).strip().strip('"')
    return vals


def newest_archive_version(pkg, series, arch):
    url = (
        "https://api.launchpad.net/1.0/ubuntu/+archive/primary"
        "?ws.op=getPublishedBinaries&exact_match=true&status=Published"
        f"&binary_name={pkg}"
        f"&distro_arch_series=https://api.launchpad.net/1.0/ubuntu/{series}/{arch}"
    )
    entries = json.loads(fetch(url))["entries"]
    best = None
    for e in entries:
        v = e["binary_package_version"]
        if best is None or dpkg_newer(best, v):
            best = v
    return best


def newest_l4t_version(pkg, release):
    best = None
    for repo in ("t234", "common"):
        url = (
            "https://repo.download.nvidia.com/jetson/"
            f"{repo}/dists/{release}/main/binary-arm64/Packages"
        )
        try:
            text = fetch(url)
        except Exception:
            continue
        cur = None
        for line in text.splitlines():
            if line.startswith("Package: "):
                cur = line[9:].strip()
            elif line.startswith("Version: ") and cur == pkg:
                v = line[9:].strip()
                if best is None or dpkg_newer(best, v):
                    best = v
    return best


def channel_revision(snap, channel, arch):
    """Revision of a snap that the store serves on track/risk for arch."""
    track, _, risk = channel.partition("/")
    req = urllib.request.Request(
        "https://api.snapcraft.io/v2/snaps/info/{}?fields=revision".format(
            snap
        ),
        headers={"Snap-Device-Series": "16"},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        info = json.load(r)
    for entry in info["channel-map"]:
        ch = entry["channel"]
        if (ch["track"], ch["risk"], ch["architecture"]) == (
            track,
            risk,
            arch,
        ):
            return str(entry["revision"])
    return None


def check_component(cfg, v):
    """Return (old_line, new_line) when the kernel-snap revision that
    carries the driver component moved on its channel, else None."""
    comp = v.get("DRIVER_COMPONENT", "")
    pinned = v.get("DRIVER_COMPONENT_REVISION", "")
    if not comp or not pinned:
        print(f"{cfg.name}: tar-extract without a pinned component, skipped")
        return None
    snap = comp.partition("+")[0]
    latest = channel_revision(
        snap, v["DRIVER_COMPONENT_CHANNEL"], ARCH[v["TOOLKIT_SETUP"]]
    )
    if latest is None:
        sys.exit(f"{cfg.name}: cannot resolve {snap} on its channel")
    print(f"{cfg.name}: {snap} pinned revision {pinned} channel has {latest}")
    if latest == pinned:
        return None
    return (
        f"DRIVER_COMPONENT_REVISION={pinned}",
        f"DRIVER_COMPONENT_REVISION={latest}",
    )


def bump(cfg_path, old_pkgline, new_pkgline, summary):
    branch = "bump/" + cfg_path.stem
    if run(
        [
            "gh",
            "pr",
            "list",
            "--head",
            branch,
            "--state",
            "open",
            "--json",
            "number",
        ]
    ).strip() not in ("", "[]"):
        print(f"{cfg_path.name}: open bump PR exists, skipping")
        return
    run(["git", "checkout", "-B", branch, "origin/main"])
    text = cfg_path.read_text().replace(old_pkgline, new_pkgline)
    cfg_path.write_text(text)
    run(["git", "add", str(cfg_path)])
    run(
        [
            "git",
            "-c",
            "user.name=driver-pin-bot",
            "-c",
            "user.email=noreply@canonical.com",
            "commit",
            "-m",
            summary,
        ]
    )
    run(["git", "push", "-f", "origin", branch])
    run(
        [
            "gh",
            "pr",
            "create",
            "--base",
            "main",
            "--head",
            branch,
            "--title",
            summary,
            "--body",
            "Automated driver pin check: the pinned version is no "
            "longer the newest in its source. The pairing rule needs the "
            "snap userspace to match the fleet; merge when the fleet has "
            "this version.",
            "--reviewer",
            REVIEWERS,
        ]
    )
    print(f"{cfg_path.name}: PR opened ({summary})")


def main():
    drift = 0
    for cfg in sorted(Path("configs").glob("*.env")):
        v = parse_env(cfg)
        method = v.get("DRIVER_METHOD", "")
        if method == "tar-extract":
            lines = check_component(cfg, v)
            if lines:
                drift += 1
                if not CHECK_ONLY:
                    bump(
                        cfg,
                        lines[0],
                        lines[1],
                        f"Bump the {cfg.stem} kernel component revision",
                    )
            continue
        new_parts, old_line = [], v["DRIVER_PKG"]
        changed = False
        for part in old_line.split():
            pkg, _, pinned = part.partition("=")
            if method == "apt":
                latest = newest_archive_version(
                    pkg, SERIES[v["SNAP_BASE"]], ARCH[v["TOOLKIT_SETUP"]]
                )
            elif method == "l4t-extract":
                latest = newest_l4t_version(pkg, v["TOOLKIT_REPO_RELEASE"])
            else:
                sys.exit(f"{cfg.name}: unknown DRIVER_METHOD {method}")
            if latest is None:
                sys.exit(f"{cfg.name}: cannot resolve {pkg}")
            print(
                f"{cfg.name}: {pkg} pinned {pinned or '(none)'} latest {latest}"
            )
            if pinned and latest != pinned and dpkg_newer(pinned, latest):
                changed = True
                new_parts.append(f"{pkg}={latest}")
            else:
                new_parts.append(part)
        if changed:
            drift += 1
            if not CHECK_ONLY:
                quote = '"' if " " in old_line else ""
                bump(
                    cfg,
                    f"DRIVER_PKG={quote}{old_line}{quote}",
                    f"DRIVER_PKG={quote}{' '.join(new_parts)}{quote}",
                    f"Bump the {cfg.stem} driver pin",
                )
    print(f"configs with drift: {drift}")
    # Self-check: the version comparator must order a real pair correctly.
    assert dpkg_newer("595.84-0ubuntu0.24.04.1", "595.112.07-0ubuntu0.24.04.1")


if __name__ == "__main__":
    main()
