#!/usr/bin/env python3
"""Semi-automatic Semantic Versioning & CHANGELOG generator for panda.

Reads git commits since the latest stable `vX.Y.Z` tag (ignoring `-canary.*`),
determines the next version from Conventional Commits (or an explicit --bump),
computes the next canary pre-release `vX.Y.(Z+1)-canary.1`, updates
`pubspec.yaml`, and prepends the new section to `CHANGELOG.md`.
"""

from __future__ import annotations

import argparse
import datetime as dt
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
CHANGELOG = ROOT / "CHANGELOG.md"

SEMVER_RE = re.compile(r"^v?(\d+)\.(\d+)\.(\d+)$")
CONV_RE = re.compile(
    r"^(?P<type>feat|fix|perf|refactor|docs|style|test|build|ci|chore|revert)"
    r"(?:\((?P<scope>[^)]+)\))?(?P<bang>!)?: (?P<subject>.+)$"
)


def run_git(*args: str) -> str:
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, text=True, stderr=subprocess.DEVNULL
    ).strip()


def read_pubspec_version() -> tuple[str, int]:
    content = PUBSPEC.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+(\d+)\s*$", content, re.M)
    if not m:
        raise SystemExit("Could not find `version: X.Y.Z+N` in pubspec.yaml")
    return m.group(1), int(m.group(2))


def latest_stable_tag() -> str | None:
    try:
        tags = run_git("tag", "--list", "v*.*.*", "--sort=-v:refname").splitlines()
    except subprocess.CalledProcessError:
        return None
    for tag in tags:
        if SEMVER_RE.match(tag):
            return tag
    return None


def commits_since(tag: str | None) -> list[str]:
    rev_range = f"{tag}..HEAD" if tag else "HEAD"
    try:
        out = run_git("log", rev_range, "--pretty=format:%s")
    except subprocess.CalledProcessError:
        return []
    return [line.strip() for line in out.splitlines() if line.strip()]


def detect_bump(subjects: list[str], forced: str) -> str:
    if forced in {"major", "minor", "patch"}:
        return forced
    has_minor = False
    for s in subjects:
        if "BREAKING CHANGE" in s:
            return "major"
        m = CONV_RE.match(s)
        if not m:
            continue
        if m.group("bang") == "!":
            return "major"
        if m.group("type") == "feat":
            has_minor = True
    return "minor" if has_minor else "patch"


def bump_semver(version: str, bump: str) -> str:
    major, minor, patch = (int(x) for x in version.split("."))
    if bump == "major":
        return f"{major + 1}.0.0"
    if bump == "minor":
        return f"{major}.{minor + 1}.0"
    return f"{major}.{minor}.{patch + 1}"


def next_canary(stable_version: str) -> str:
    major, minor, patch = (int(x) for x in stable_version.split("."))
    return f"{major}.{minor}.{patch + 1}-canary.1"


def build_changelog_section(version: str, subjects: list[str]) -> str:
    today = dt.date.today().isoformat()
    buckets: dict[str, list[str]] = {
        "Breaking Changes": [],
        "Added": [],
        "Fixed": [],
        "Changed": [],
        "Maintenance": [],
    }
    for s in subjects:
        if s.startswith("chore(release):"):
            continue
        m = CONV_RE.match(s)
        if not m:
            buckets["Maintenance"].append(s)
            continue
        ctype = m.group("type")
        scope = m.group("scope")
        desc = m.group("subject").strip()
        prefix = f"**{scope}:** " if scope else ""
        entry = f"- {prefix}{desc}"
        if m.group("bang") == "!":
            buckets["Breaking Changes"].append(entry)
        elif ctype == "feat":
            buckets["Added"].append(entry)
        elif ctype == "fix":
            buckets["Fixed"].append(entry)
        elif ctype in {"perf", "refactor"}:
            buckets["Changed"].append(entry)
        else:
            buckets["Maintenance"].append(entry)

    lines = [f"## [{version}] - {today}", ""]
    any_entry = False
    for heading in ["Breaking Changes", "Added", "Fixed", "Changed"]:
        if buckets[heading]:
            any_entry = True
            lines.append(f"### {heading}")
            lines.extend(buckets[heading])
            lines.append("")
    if not any_entry:
        lines.append("### Changed")
        lines.append("- Maintenance updates and internal improvements.")
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def update_pubspec(new_version: str, new_build: int) -> None:
    content = PUBSPEC.read_text(encoding="utf-8")
    updated = re.sub(
        r"^version:\s*[0-9]+\.[0-9]+\.[0-9]+\+\d+\s*$",
        f"version: {new_version}+{new_build}",
        content,
        count=1,
        flags=re.M,
    )
    PUBSPEC.write_text(updated, encoding="utf-8")


def update_changelog(section: str) -> None:
    if not CHANGELOG.exists():
        CHANGELOG.write_text(f"# Changelog\n\n## [Unreleased]\n\n{section}\n", encoding="utf-8")
        return
    content = CHANGELOG.read_text(encoding="utf-8")
    version = section.splitlines()[0].split("]", 1)[0] + "]"
    if re.search(rf"^## {re.escape(version)}(?:\s|$)", content, re.M):
        return
    marker = "## [Unreleased]"
    if marker in content:
        head, tail = content.split(marker, 1)
        updated = f"{head}{marker}\n\n{section}\n{tail.lstrip()}"
    else:
        updated = f"{section}\n{content}"
    CHANGELOG.write_text(updated, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description="Bump panda version from Conventional Commits.")
    parser.add_argument("--bump", choices=["auto", "patch", "minor", "major"], default="auto")
    parser.add_argument("--version", dest="explicit_version", help="Explicit stable version X.Y.Z")
    parser.add_argument("--notes-file", help="Optional path to write release notes markdown")
    parser.add_argument("--dry-run", action="store_true", help="Print outputs without modifying files")
    args = parser.parse_args()

    current_version, current_build = read_pubspec_version()
    tag = latest_stable_tag()
    subjects = commits_since(tag)

    if args.explicit_version:
        if not SEMVER_RE.match(args.explicit_version):
            raise SystemExit(f"Invalid version: {args.explicit_version}")
        stable = args.explicit_version.lstrip("v")
        bump_kind = "explicit"
    else:
        bump_kind = detect_bump(subjects, args.bump)
        stable = bump_semver(current_version, bump_kind)

    build_num = current_build + 1
    canary = next_canary(stable)
    section = build_changelog_section(stable, subjects)
    if CHANGELOG.exists():
        existing = re.search(
            rf"(?ms)^## \[{re.escape(stable)}\].*?(?=^## \[|\Z)",
            CHANGELOG.read_text(encoding="utf-8"),
        )
        if existing:
            section = existing.group(0).rstrip() + "\n"

    if args.notes_file:
        Path(args.notes_file).write_text(section, encoding="utf-8")

    if not args.dry_run:
        update_pubspec(stable, build_num)
        update_changelog(section)

    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with open(github_output, "a", encoding="utf-8") as fh:
            fh.write(f"stable_version={stable}\n")
            fh.write(f"stable_tag=v{stable}\n")
            fh.write(f"canary_version={canary}\n")
            fh.write(f"canary_tag=v{canary}\n")
            fh.write(f"build_number={build_num}\n")
            fh.write(f"bump_kind={bump_kind}\n")

    print(f"current={current_version}+{current_build}")
    print(f"bump={bump_kind}")
    print(f"stable={stable}+{build_num}")
    print(f"canary={canary}")
    if args.dry_run:
        print("\n--- CHANGELOG preview ---")
        print(section)
    return 0


if __name__ == "__main__":
    sys.exit(main())
