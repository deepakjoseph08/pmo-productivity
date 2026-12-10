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

# SC02 On Error Resume Next only in three known places
oern = [i for i, l in enumerate(code_lines) if re.search(r"On Error Resume Next", l)]


def owner(i):
    return next(code_lines[j] for j in range(i, -1, -1) if re.search(r"^\s*(Private\s+|Public\s+)?(Sub|Function)\b", code_lines[j]))


ok2 = len(oern) == 3
if ok2:
    first_block = "\n".join(code_lines[oern[0]:oern[0] + 3])
    owners = [owner(i) for i in oern]
    ok2 = (".Formula2" in first_block and "RunLeaveExport" in owners[0]
           and any("GetBaseCalendar" in o for o in owners[1:]) and any("ShowProgress" in o for o in owners[1:]))
check("SC02 On Error Resume Next only around .Formula2, GetBaseCalendar, ShowProgress", ok2,
      f"found {len(oern)}")

# SC03 Formula2 on A4
check("SC03 A4 formula written with .Formula2",
      re.search(r'Range\("A4"\)\.Formula2\s*=\s*f\b', code)
      and not re.search(r'\.Formula\s*=\s*f\b', code))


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

stack, in_str, bad = [], False, ""
pairs = {")": "(", "}": "{"}
for pos, ch in enumerate(formula):
    if ch == '"':
        in_str = not in_str
    elif in_str:
        continue
    elif ch in "({":
        stack.append(ch)
    elif ch in ")}":
        if not stack or stack[-1] != pairs[ch]:
            bad = f"unmatched {ch} at {pos}"
            break
        stack.pop()
check("SC04 Formula brackets and quotes balance",
      formula.startswith("=LET(") and not bad and not stack and not in_str,
      f"{bad} open={len(stack)} open_quote={in_str} len={len(formula)}")

# SC05 closing comment matches closing line
m_comment = re.search(r"'\s*Close:\s*(.+)", src)
m_close = re.search(r'f = f & "(\)+)"', src)
n_listed = len(m_comment.group(1).split(",")) if m_comment else -1
n_close = len(m_close.group(1)) if m_close else -2
check("SC05 Closing comment matches closing brackets", n_listed == n_close,
      f"comment lists {n_listed}, line closes {n_close}")

# SC06 no sorting of Leaves in VBA
check("SC06 Leaves is never sorted in VBA",
      not re.search(r"\.Sort\b|\.SortFields\b", code))

# SC07 no InputBox / pivot tables
check("SC07 No InputBox or pivot tables",
      not re.search(r"\bInputBox\b|PivotTable|PivotCaches", code))

# Conditional-format rule blocks: from each FormatConditions.Add to its End With
blocks = []
for i, l in enumerate(code_lines):
    if "FormatConditions.Add" in l:
        j = i
        while j < len(code_lines) and "End With" not in code_lines[j]:
            j += 1
        blocks.append("\n".join(code_lines[i:j + 1]))
wk = "TODAY()-WEEKDAY(TODAY(),2)"


def kind(b):
    if f"{wk}+7" in b and f"{wk}+1)" in b:
        return "this"
    if f"{wk}+14" in b and f"{wk}+8)" in b:
        return "next"
    if "$B5=" in b:
        return "engineer"
    return "other"


kinds = [kind(b) for b in blocks]
rule = dict(zip(kinds, blocks))

# SC08 week colours, read from inside each rule (not the legend)
check("SC08 Week rule colours light red and light orange",
      "RGB(255, 199, 206)" in rule.get("this", "") and "RGB(255, 224, 178)" in rule.get("next", ""))

# SC09 order of conditional format rules + StopIfTrue inside each week rule
check("SC09 Week rules before engineer rule, each with StopIfTrue",
      kinds[:3] == ["this", "next", "engineer"]
      and all(".StopIfTrue = True" in rule.get(k, "") for k in ("this", "next")),
      f"order={kinds}")

# SC10 TODAY-based Monday arithmetic inside the rules themselves
check("SC10 Week rules use Monday-based TODAY() offsets on $C5/$D5",
      all(x in rule.get("this", "") for x in (f"$C5<={wk}+7", f"$D5>={wk}+1", "ISNUMBER($C5)"))
      and all(x in rule.get("next", "") for x in (f"$C5<={wk}+14", f"$D5>={wk}+8", "ISNUMBER($C5)")))

# SC11 A5 is the active cell before the first conditional format is added
first_fc = next(i for i, l in enumerate(code_lines) if "FormatConditions.Add" in l)
before = "\n".join(code_lines[max(0, first_fc - 15):first_fc])
check("SC11 Monthly View A5 selected before conditional formats",
      re.search(r'xlMonth\.Activate', before) and re.search(r'xlMonth\.Range\("A5"\)\.Select', before))

# SC12 only work resources are exported (type filter wraps the exceptions loop)
m12 = re.search(r"If r\.Type = pjResourceTypeWork Then(.*?)For Each ex In r\.Calendar\.Exceptions", code, re.S)
check("SC12 Exceptions loop sits inside the work-resource filter", bool(m12))

# SC13 export is locked to the file the code lives in (resource pool), never the front window
check("SC13 Uses ThisProject, never ActiveProject",
      "ThisProject.Resources" in code and "ActiveProject" not in code)

# SC14 progress + summary wiring: main shows the summary, Silent does not, status bar
# reset on every exit, and Fail keeps the error text before resetting the status bar
main = re.search(r"Sub ExportResourceLeavesToExcel\(\)\s*\n\s*RunLeaveExport True", code)
silent = re.search(r"Sub ExportResourceLeavesToExcel_Silent\(\)\s*\n\s*RunLeaveExport False", code)
fail_blk = code[code.index("\nFail:"):] if "\nFail:" in code else ""
fail_ok = re.search(r"msg = Err\.Description\s*\n\s*ShowProgress \"\"", fail_blk) is not None
resets = len(re.findall(r'ShowProgress ""', code))
check("SC14 Main shows the quick view, Silent does not; status bar reset on all 3 exits",
      bool(main) and bool(silent) and fail_ok and resets >= 3 and "If showSummary Then" in code,
      f"main={bool(main)} silent={bool(silent)} fail={fail_ok} resets={resets}")

# SC15 Excel is only started after the quick view, and Close exits before it
qv_call = code.find("AskQuickView(nLv")
xl_start = code.find('CreateObject("Excel.Application")')
close_exit = re.search(r"If Not AskQuickView\(.*?Then Exit Sub", code, re.S)
check("SC15 Excel starts only after the quick view; Close skips Excel",
      0 < qv_call < xl_start and close_exit is not None)

# SC16 form reached late-bound with a text fallback, so the module compiles without it
check("SC16 Quick-view form is late-bound with a Yes/No fallback",
      'UserForms.Add("frmLeaveQuickView")' in code
      and not re.search(r"\bfrmLeaveQuickView\.", code) and "New frmLeaveQuickView" not in code
      and re.search(r"NoForm:.*vbYesNo", code, re.S) is not None)

# SC17 VBA compiles only if every module-level declaration comes before the first procedure.
# Checked on the macro and on the window code (a Private/Public variable after a Sub broke the
# window on 10-Dec-2026 with "Variable not defined").
def decl_after_proc(text):
    seen_proc = inside = False
    for raw in text.replace("\r\n", "\n").split("\n"):
        ln = strip_comment(raw).strip()
        if re.match(r"(Public |Private )?(Sub|Function|Property) ", ln):
            seen_proc = True
            inside = not re.search(r":\s*End (Sub|Function|Property)$", ln)   # one-line Sub
        elif re.match(r"End (Sub|Function|Property)\b", ln):
            inside = False
        elif seen_proc and not inside and re.match(r"(Public|Private|Dim|Const)\s+(Const\s+)?\w+(\(.*\))?\s+As\b", ln):
            return ln
    return None
form_code = (HERE.parent / "tools" / "frmLeaveQuickView.code.vba").read_text(encoding="utf-8-sig")
bad = decl_after_proc(src) or decl_after_proc(form_code)
check("SC17 Module-level declarations come before the first procedure (macro and window code)",
      bad is None, f"found after a procedure: {bad}")

# SC18 Auto-open snippet for ThisProject: Project_Open runs the main macro (with the window)
auto = (HERE.parent / "ThisProject-AutoOpen.vba").read_text(encoding="utf-8-sig")
auto_code = "\n".join(strip_comment(l).strip() for l in auto.replace("\r\n", "\n").split("\n"))
check("SC18 ThisProject auto-open calls ExportResourceLeavesToExcel (window), not _Silent",
      re.search(r"Private Sub Project_Open\(ByVal pj As Project\)", auto_code) is not None
      and re.search(r"^ExportResourceLeavesToExcel$", auto_code, re.M) is not None
      and "_Silent" not in auto_code and "CreateObject" not in auto_code)

width = max(len(c) for c, _, _ in results)
fails = 0
for case, ok, detail in results:
    print(f"{'PASS' if ok else 'FAIL'}  {case.ljust(width)}  {detail if not ok else ''}".rstrip())
    fails += not ok
print(f"\n{len(results) - fails} of {len(results)} quick checks passed.")
sys.exit(1 if fails else 0)
