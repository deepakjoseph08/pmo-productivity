#!/usr/bin/env python3
"""
publish_skills.py - copy Claude skills into this repo with nothing sensitive in them.

Three commands:

  publish   Sanitise one or more skill folders and write them into the repo.
            Nothing is written if the leak gate finds even one hit.

      python3 publish_skills.py publish --map PRIVATE_MAP.json \
          --src <skills root or one skill folder> [--only PREFIX] \
          --dest <repo>/skills [--dry-run]

  scan      Leak gate only. Scans files or folders and exits 1 on any hit.
            Used by the pre-commit hook.

      python3 publish_skills.py scan --map PRIVATE_MAP.json <path> [<path> ...]

  diff      Show every line the sanitiser changed, side by side, for review.
            Prints original text, so run it only on your own machine.

      python3 publish_skills.py diff --map PRIVATE_MAP.json --src <skill folder>

The private map holds the real customer, partner, product and people names.
It must never be committed. Keep it outside the repo and point to it with
--map or the PMO_REDACTION_MAP environment variable.

Standard library only. Python 3.8+.
"""

import argparse
import json
import os
import re
import shutil
import sys
from pathlib import Path

TEXT_EXT = {".md", ".txt", ".py", ".json", ".yaml", ".yml", ".csv", ".toml",
            ".sh", ".bat", ".ps1", ".bas", ".html", ".css", ".js", ".ts", ""}

# Generic leak patterns. These are safe to publish: they hold no real names.
GENERIC_PATTERNS = [
    ("email address", r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"),
    ("Windows user folder", r"[A-Za-z]:\\+Users\\+[^\\\s<]+"),
    ("network share path", r"(?<![A-Za-z0-9:\\])\\\\[A-Za-z0-9_.-]+\\"),
    ("network share path (JSON-escaped)", r"(?<![A-Za-z0-9:\\])\\\\\\\\[A-Za-z0-9_.-]+\\\\"),
    ("web link", r"https?://[^\s)>\]\"'`]+"),
    ("ticket key (letters-dash-digits)", r"\b[A-Z][A-Z\d]{1,9}-\d{1,6}\b"),
    ("GUID", r"\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b"),
    ("phone number", r"(?<![\w-])\+\d{1,3}[ -]?\d{3,5}[ -]?\d{3,}(?![\w-])"),
    ("IP address", r"\b(?:\d{1,3}\.){3}\d{1,3}\b"),
    ("secret-looking token", r"\b(?:sk|pk|ghp|gho|xox[abp])[-_][A-Za-z0-9_-]{16,}\b"),
]

SENTENCE_START = re.compile(r"(^|[.!?][\"')\]*]*\s+|^\s*[-*>|#]+\s*|\*\*|\|\s*)$")
ARTICLE_BEFORE = re.compile(r"(?<![A-Za-z])(a|an|A|An)(\s+)$")


def fix_article(out_parts, replacement):
    """Keep a/an right after a swap: 'an Apple pie' -> 'a Banana pie'."""
    if not out_parts or not replacement:
        return
    mt = ARTICLE_BEFORE.search(out_parts[-1])
    if not mt:
        return
    word = mt.group(1)
    want_an = replacement[0].lower() in "aeiou"
    new = ("An" if word[0] == "A" else "an") if want_an else ("A" if word[0] == "A" else "a")
    if new != word:
        out_parts[-1] = out_parts[-1][:mt.start(1)] + new + mt.group(2)


class MapError(Exception):
    pass


def load_map(path):
    path = path or os.environ.get("PMO_REDACTION_MAP")
    if not path:
        raise MapError("No private map given. Use --map or set PMO_REDACTION_MAP.")
    p = Path(path).expanduser()
    if not p.is_file():
        raise MapError(f"Private map not found: {p}")
    data = json.loads(p.read_text(encoding="utf-8"))
    rules = []
    for i, r in enumerate(data.get("replace", [])):
        if "find" not in r or "with" not in r:
            raise MapError(f"replace rule {i} needs 'find' and 'with'")
        rules.append({
            "id": r.get("id", f"rule-{i}"),
            "find": r["find"],
            "with": r["with"],
            "ignore_case": r.get("ignore_case", True),
            "whole_word": r.get("whole_word", True),
            "literal": r.get("literal", True),
            "gate": r.get("gate", True),
        })
    # Longest first, so "Full Name" is replaced before "Full".
    rules.sort(key=lambda r: len(r["find"]), reverse=True)
    block = [{"id": b.get("id", f"block-{i}"), "find": b["find"],
              "ignore_case": b.get("ignore_case", True),
              "whole_word": b.get("whole_word", True)}
             for i, b in enumerate(data.get("block", []))]
    renames = data.get("rename_skills", {})
    allow = data.get("allow", [])
    allow_links = data.get("allow_link_prefixes", [])
    return {"rules": rules, "block": block, "renames": renames,
            "allow": allow, "allow_links": allow_links, "path": str(p)}


def term_regex(find, ignore_case=True, whole_word=True, literal=True):
    body = re.escape(find) if literal else find
    if whole_word:
        # Word edges that also work for terms starting/ending with symbols.
        body = r"(?<![A-Za-z0-9])" + body + r"(?![A-Za-z0-9])"
    return re.compile(body, re.IGNORECASE if ignore_case else 0)


def fit_case(replacement, text, start):
    """Capitalise the replacement when it starts a sentence or a bullet."""
    if not replacement or not replacement[0].islower():
        return replacement
    before = text[max(0, start - 40):start]
    line_before = before.split("\n")[-1]
    if SENTENCE_START.search(line_before) or start == 0:
        return replacement[0].upper() + replacement[1:]
    return replacement


def sanitise_text(text, m, counts):
    for name_from, name_to in m["renames"].items():
        n = text.count(name_from)
        if n:
            text = text.replace(name_from, name_to)
            counts["rename"] = counts.get("rename", 0) + n
    for r in m["rules"]:
        rx = term_regex(r["find"], r["ignore_case"], r["whole_word"], r["literal"])
        out, last, n = [], 0, 0
        for mt in rx.finditer(text):
            out.append(text[last:mt.start()])
            rep = fit_case(r["with"], text, mt.start())
            fix_article(out, rep)
            out.append(rep)
            last = mt.end()
            n += 1
        if n:
            out.append(text[last:])
            text = "".join(out)
            counts[r["id"]] = counts.get(r["id"], 0) + n
    return text


def scan_text(text, m, where):
    """Return a list of hits. A hit names the rule, never the sensitive word."""
    hits = []
    lines = text.split("\n")
    checks = []
    for r in m["rules"]:
        if not r["gate"]:
            continue  # swapped for reuse, but not secret (for example your own public name)
        checks.append((f"leftover term [{r['id']}]",
                       term_regex(r["find"], True, r["whole_word"], r["literal"])))
    for b in m["block"]:
        checks.append((f"blocked term [{b['id']}]",
                       term_regex(b["find"], b["ignore_case"], b["whole_word"])))
    for label, pat in GENERIC_PATTERNS:
        checks.append((label, re.compile(pat)))
    for ln, line in enumerate(lines, 1):
        for label, rx in checks:
            for mt in rx.finditer(line):
                found = mt.group(0)
                if found in m["allow"]:
                    continue
                if label == "web link" and any(found.startswith(a) for a in m["allow_links"]):
                    continue
                show = found if not label.startswith(("leftover", "blocked")) else "(hidden)"
                hits.append(f"{where}:{ln}: {label}: {show}")
    return hits


def iter_files(root):
    root = Path(root)
    if root.is_file():
        yield root
        return
    for p in sorted(root.rglob("*")):
        if p.is_file() and ".git" not in p.parts:
            yield p


def is_text(p):
    if p.suffix.lower() not in TEXT_EXT:
        return False
    try:
        p.read_text(encoding="utf-8")
        return True
    except (UnicodeDecodeError, OSError):
        return False


def find_skills(src, only):
    src = Path(src).expanduser()
    if (src / "SKILL.md").is_file():
        return [src]
    found = [d for d in sorted(src.iterdir()) if (d / "SKILL.md").is_file()]
    if only:
        found = [d for d in found if d.name.startswith(only)]
    return found


def new_name(name, renames):
    for a, b in renames.items():
        name = name.replace(a, b)
    return name


def check_frontmatter(text, expected, where):
    mt = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not mt:
        return [f"{where}: no frontmatter block"]
    fm = mt.group(1)
    nm = re.search(r'^name:\s*"?([^"\n]+)"?\s*$', fm, re.M)
    if not nm:
        return [f"{where}: frontmatter has no name"]
    if nm.group(1).strip() != expected:
        return [f"{where}: frontmatter name '{nm.group(1).strip()}' does not match folder '{expected}'"]
    if not re.search(r"^description:", fm, re.M):
        return [f"{where}: frontmatter has no description"]
    return []


def cmd_publish(a):
    m = load_map(a.map)
    skills = find_skills(a.src, a.only)
    if not skills:
        print("STOPPED: no skill folders found (a skill folder holds SKILL.md).")
        return 1
    dest = Path(a.dest).expanduser()
    staged, all_hits, report = {}, [], []
    for sk in skills:
        target = new_name(sk.name, m["renames"])
        counts = {}
        for f in iter_files(sk):
            rel = f.relative_to(sk)
            if not is_text(f):
                all_hits.append(f"{sk.name}/{rel}: not a text file - cannot be cleaned, so it is refused")
                continue
            clean = sanitise_text(f.read_text(encoding="utf-8"), m, counts)
            rel_new = Path(*[new_name(part, m["renames"]) for part in rel.parts])
            where = f"{target}/{rel_new}"
            all_hits += scan_text(clean, m, where)
            if rel.name == "SKILL.md":
                all_hits += check_frontmatter(clean, target, where)
            staged[dest / target / rel_new] = clean
        report.append((sk.name, target, counts))

    print("Skills found:")
    for old, new, counts in report:
        total = sum(counts.values())
        print(f"  {old} -> {new}  ({total} replacements)")
        for k, v in sorted(counts.items()):
            print(f"      {k}: {v}")

    if all_hits:
        print(f"\nBLOCKED: {len(all_hits)} leak-gate hit(s). Nothing was written.")
        for h in all_hits:
            print("  " + h)
        print("\nFix: add a rule to the private map, or reword the source skill, then run again.")
        return 1

    print(f"\nLeak gate: PASS (0 hits across {len(staged)} file(s)).")
    if a.dry_run:
        print("Dry run: nothing written. Files that would be written:")
        for p in staged:
            print("  " + str(p))
        return 0
    # Replace each published skill folder whole, so a file removed from the
    # source skill does not linger in the repo. Git keeps the old version.
    for _, target, _ in report:
        if (dest / target).is_dir():
            shutil.rmtree(dest / target)
    for p, text in staged.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")
    print("Written:")
    for p in staged:
        print("  " + str(p))
    return 0


def cmd_scan(a):
    try:
        m = load_map(a.map)
    except MapError as e:
        print(f"STOPPED: {e}")
        print("The leak gate needs the private map. Without it only generic checks would run, "
              "which is not enough for this repo.")
        return 2
    hits = []
    for target in a.paths:
        for f in iter_files(target):
            if not is_text(f):
                continue
            hits += scan_text(f.read_text(encoding="utf-8"), m, str(f))
    if hits:
        print(f"BLOCKED: {len(hits)} leak-gate hit(s).")
        for h in hits:
            print("  " + h)
        return 1
    print("Leak gate: PASS")
    return 0


def cmd_diff(a):
    m = load_map(a.map)
    for sk in find_skills(a.src, a.only):
        for f in iter_files(sk):
            if not is_text(f):
                continue
            before = f.read_text(encoding="utf-8").split("\n")
            after = sanitise_text("\n".join(before), m, {}).split("\n")
            for i, (b, c) in enumerate(zip(before, after), 1):
                if b != c:
                    print(f"--- {sk.name}/{f.relative_to(sk)}:{i}")
                    print(f"  was: {b}")
                    print(f"  now: {c}")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("publish")
    p.add_argument("--map")
    p.add_argument("--src", required=True)
    p.add_argument("--only", help="only skill folders whose name starts with this")
    p.add_argument("--dest", required=True)
    p.add_argument("--dry-run", action="store_true")
    p.set_defaults(fn=cmd_publish)

    s = sub.add_parser("scan")
    s.add_argument("--map")
    s.add_argument("paths", nargs="+")
    s.set_defaults(fn=cmd_scan)

    d = sub.add_parser("diff")
    d.add_argument("--map")
    d.add_argument("--src", required=True)
    d.add_argument("--only")
    d.set_defaults(fn=cmd_diff)

    a = ap.parse_args()
    try:
        sys.exit(a.fn(a))
    except MapError as e:
        print(f"STOPPED: {e}")
        sys.exit(2)


if __name__ == "__main__":
    main()
