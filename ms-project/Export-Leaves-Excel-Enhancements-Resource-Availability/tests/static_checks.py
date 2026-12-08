#!/usr/bin/env python3
"""Quick checks on ExportResourceLeavesToExcel.bas without running Office.

Cases SC01-SC10 from TEST-CASES.md. Exit code 0 = all pass, 1 = a failure.
Usage: python static_checks.py [path-to-.bas]
"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BAS = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "ExportResourceLeavesToExcel.bas"

src = BAS.read_text(encoding="utf-8-sig").replace("\r\n", "\n")
lines = src.split("\n")


def strip_comment(line):
    """Drop a VBA comment (') that is outside a string literal."""
    out, in_str = [], False
    for ch in line:
        if ch == '"':
            in_str = not in_str
        elif ch == "'" and not in_str:
            break
        out.append(ch)
    return "".join(out)


# Code only: comments removed, line continuations joined.
code_lines = []
buf = ""
for raw in lines:
    c = strip_comment(raw).rstrip()
    if c.endswith(" _"):
        buf += c[:-2] + " "
        continue
    code_lines.append(buf + c)
    buf = ""
code = "\n".join(code_lines)

results = []


def check(case, ok, detail=""):
    results.append((case, bool(ok), detail))


# SC01 late binding
check("SC01 Excel is late-bound",
      'CreateObject("Excel.Application")' in code
      and not re.search(r"\bAs\s+(New\s+)?Excel\.", code)
      and not re.search(r"\bNew\s+Excel\.", code))

# SC02 On Error Resume Next only twice, in the right places
oern = [i for i, l in enumerate(code_lines) if re.search(r"On Error Resume Next", l)]
ok2 = len(oern) == 2
if ok2:
    after_first = "\n".join(code_lines[oern[0]:oern[0] + 3])
    func_start = max(i for i, l in enumerate(code_lines[:oern[1] + 1]) if re.search(r"\bFunction\b|\bSub\b", l))
    ok2 = ".Formula2" in after_first and "GetBaseCalendar" in code_lines[func_start]
check("SC02 On Error Resume Next only around .Formula2 and in GetBaseCalendar", ok2,
      f"found {len(oern)}")

# SC03 Formula2 on A4
check("SC03 A4 formula written with .Formula2",
      re.search(r'Range\("A4"\)\.Formula2\s*=\s*f\b', code)
      and not re.search(r'Range\("A4"\)\.Formula\s*=', code))


# SC04 rebuild the formula string and check brackets/quotes
def vba_expr_to_text(expr, env):
    """Evaluate a VBA string concatenation (literals & variables)."""
    parts, i, out = [], 0, []
    expr = expr.strip()
    while i < len(expr):
        ch = expr[i]
        if ch == '"':
            j, s = i + 1, []
            while True:
                if expr[j] == '"' and j + 1 < len(expr) and expr[j + 1] == '"':
                    s.append('"'); j += 2
                elif expr[j] == '"':
                    break
                else:
                    s.append(expr[j]); j += 1
            out.append("".join(s)); i = j + 1
        elif ch.isalpha():
            m = re.match(r"[A-Za-z_]\w*", expr[i:])
            name = m.group(0)
            out.append(env[name]); i += len(name)
        else:
            i += 1  # & and spaces
    return "".join(out)


env = {"lastRow": "20", "lastDayRow": "50"}
for l in code_lines:
    m = re.match(r"\s*(daysExpr|f)\s*=\s*(.+)$", l)
    if m and '"' in m.group(2):
        name, expr = m.group(1), m.group(2)
        env[name] = vba_expr_to_text(expr, env)
formula = env.get("f", "")

depth, ok4, in_str, min_depth = 0, True, False, 0
for ch in formula:
    if ch == '"':
        in_str = not in_str
    elif not in_str and ch in "({":
        depth += 1
    elif not in_str and ch in ")}":
        depth -= 1
        min_depth = min(min_depth, depth)
check("SC04 Formula brackets and quotes balance",
      formula.startswith("=LET(") and depth == 0 and min_depth >= 0 and not in_str,
      f"depth={depth} min={min_depth} open_quote={in_str} len={len(formula)}")

# SC05 closing comment matches closing line
m_comment = re.search(r"'\s*Close:\s*(.+)", src)
m_close = re.search(r'f = f & "(\)+)"', src)
n_listed = len(m_comment.group(1).split(",")) if m_comment else -1
n_close = len(m_close.group(1)) if m_close else -2
check("SC05 Closing comment matches closing brackets", n_listed == n_close,
      f"comment lists {n_listed}, line closes {n_close}")

# SC06 no sorting of Leaves in VBA
check("SC06 Leaves is never sorted in VBA",
      not re.search(r"xlSheet\.[^\n]*\.Sort\b|xlSheet\.Sort\b", code))

# SC07 no InputBox / pivot tables
check("SC07 No InputBox or pivot tables",
      not re.search(r"\bInputBox\b|PivotTable|PivotCaches", code))

# SC08 week colours
check("SC08 Week colours light red and light orange",
      "RGB(255, 199, 206)" in code and "RGB(255, 224, 178)" in code)

# SC09 order of conditional format rules + StopIfTrue
fc_idx = [i for i, l in enumerate(code_lines) if "FormatConditions.Add" in l]
kinds = []
for i in fc_idx:
    block = "\n".join(code_lines[i:i + 6])
    if "+7" in block and "+1)" in block:
        kinds.append("this")
    elif "+14" in block and "+8)" in block:
        kinds.append("next")
    elif "$B5=" in block:
        kinds.append("engineer")
    else:
        kinds.append("other")
stop_ok = all(".StopIfTrue = True" in "\n".join(code_lines[i:i + 6])
              for i, k in zip(fc_idx, kinds) if k in ("this", "next"))
check("SC09 Week rules before engineer rule, with StopIfTrue",
      kinds[:3] == ["this", "next", "engineer"] and stop_ok, f"order={kinds}")

# SC10 TODAY-based Monday arithmetic
wk = "TODAY()-WEEKDAY(TODAY(),2)"
check("SC10 Week rules use Monday-based TODAY() offsets",
      all(f"{wk}+{n}" in code for n in (1, 7, 8, 14))
      and "ISNUMBER($C5)" in code)

width = max(len(c) for c, _, _ in results)
fails = 0
for case, ok, detail in results:
    print(f"{'PASS' if ok else 'FAIL'}  {case.ljust(width)}  {detail if not ok else ''}".rstrip())
    fails += not ok
print(f"\n{len(results) - fails} of {len(results)} quick checks passed.")
sys.exit(1 if fails else 0)
