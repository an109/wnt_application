#!/usr/bin/env python3
"""Wraps hard-coded light-mode colours in theme-aware helpers.

    color: Colors.white   (in a BoxDecoration)  ->  color: context.tBg(Colors.white)
    color: Color(0xFF111527) (in a TextStyle)   ->  color: context.tFg(Color(0xFF111527))

The helpers (lib/core/resources/app_palette.dart) return the colour unchanged
in light mode, so light mode is untouched; only dark mode remaps neutrals.
`const` keywords that would enclose a now non-constant call are removed.

Usage:  python3 tools/dark_mode_migrate.py FILE.dart [FILE.dart ...]
        --skip FILE:LINE  (repeatable) leaves the colour on that original line alone
"""
import re
import sys

IMPORT = "import 'package:wander_nova/core/resources/app_palette.dart';"

COLOR_RE = re.compile(
    r"(?<![\w.])(?:const\s+)?"
    r"(?:Color\(0x[0-9A-Fa-f]{6,8}\)"
    r"|Colors\.(?!transparent\b)[a-zA-Z]+(?:\.shade\d+|\[\d+\]!?)?"
    r"|AppColors\.(?![a-zA-Z]*[Gg]radient\b)[a-zA-Z_]\w*"
    r"|_[a-zA-Z]\w*)"
    r"(?![\w.(\[])"
)

FG_CALLEES = {"TextStyle", "Icon", "IconThemeData", "ImageIcon", "TextSpan"}
BG_CALLEES = {
    "Container", "AnimatedContainer", "BoxDecoration", "ShapeDecoration",
    "Material", "Card", "ColoredBox", "Ink",
}
LINE_CALLEES = {"BorderSide", "Border.all", "Divider", "VerticalDivider"}
FG_ARGS = {
    "foregroundColor", "iconColor", "textColor", "labelColor",
    "unselectedLabelColor", "unselectedItemColor", "hintColor",
    "suffixIconColor", "prefixIconColor", "unselectedWidgetColor",
}
BG_ARGS = {"backgroundColor", "fillColor", "dropdownColor", "cardColor"}
LINE_ARGS = {"dividerColor", "borderColor"}
PAGE_CALLEES = {"Scaffold", "AppBar", "SliverAppBar"}


def code_mask(s):
    """True for characters that are code (not inside strings or comments)."""
    mask = [True] * len(s)
    i, n = 0, len(s)
    while i < n:
        c = s[i]
        if s.startswith("//", i):
            j = s.find("\n", i)
            j = n if j < 0 else j
            for k in range(i, j):
                mask[k] = False
            i = j
            continue
        if s.startswith("/*", i):
            j = s.find("*/", i + 2)
            j = n if j < 0 else j + 2
            for k in range(i, j):
                mask[k] = False
            i = j
            continue
        if c in "'\"":
            raw = i > 0 and s[i - 1] == "r"
            q = s[i:i + 3] if s[i:i + 3] in ("'''", '"""') else c
            j = i + len(q)
            while j < n:
                if not raw and s[j] == "\\":
                    j += 2
                    continue
                if s.startswith(q, j):
                    j += len(q)
                    break
                j += 1
            for k in range(i, min(j, n)):
                mask[k] = False
            i = j
            continue
        i += 1
    return mask


def openers_before(s, mask, pos):
    """Unmatched ( [ { before pos, innermost first."""
    out = []
    depth = {"(": 0, "[": 0, "{": 0}
    close = {")": "(", "]": "[", "}": "{"}
    i = pos - 1
    while i >= 0:
        if mask[i]:
            c = s[i]
            if c in close:
                depth[close[c]] += 1
            elif c in depth:
                if depth[c] == 0:
                    out.append(i)
                else:
                    depth[c] -= 1
        i -= 1
    return out


CALLEE_RE = re.compile(r"((?:[A-Za-z_]\w*\.)*[A-Za-z_]\w*)(?:<[^<>()]*>)?\s*$")


def callee_at(s, open_idx):
    m = CALLEE_RE.search(s, max(0, open_idx - 120), open_idx)
    return m.group(1) if m else ""


ARG_RE = re.compile(r"(\w+)\s*:\s*$")


def role_for(s, mask, start, openers):
    if not openers:
        return None
    inner = openers[0]
    arg_m = ARG_RE.search(s, max(0, start - 60), start)
    arg = arg_m.group(1) if arg_m else None
    if s[inner] == "(":
        callee = callee_at(s, inner)
        short = callee.split(".")[-1]
        if callee == "ColorFilter.mode" and arg is None:
            # first positional only
            between = s[inner + 1:start].strip()
            return "tFg" if between == "" else None
        if arg is None:
            return None
        if arg == "color":
            if short in FG_CALLEES or callee.startswith("GoogleFonts."):
                return "tFg"
            if callee in LINE_CALLEES or short in LINE_CALLEES:
                return "tLine"
            if short in BG_CALLEES:
                return "tBg"
            return None
        if arg in FG_ARGS:
            return "tFg"
        if arg in LINE_ARGS:
            return "tLine"
        if arg in BG_ARGS:
            return "tPage" if short in PAGE_CALLEES else "tBg"
        return None
    if s[inner] == "[" and len(openers) > 1:
        # colors: [ ... ] inside a gradient
        lm = ARG_RE.search(s, max(0, inner - 40), inner)
        # allow `const [` / `<Color>[`
        pre = re.sub(r"(const\s*)?(<\w+>)?\s*$", "", s[max(0, inner - 60):inner])
        lm = ARG_RE.search(pre)
        if lm and lm.group(1) == "colors":
            outer = openers[1]
            if s[outer] == "(" and callee_at(s, outer).endswith("Gradient"):
                return "tBg"
    return None


CONST_BEFORE_CALL = re.compile(r"const\s+$")


def const_positions(s, mask, openers):
    """Positions of `const` keywords that enclose the site."""
    out = []
    for o in openers:
        if s[o] == "(":
            m = CALLEE_RE.search(s, max(0, o - 120), o)
            if not m:
                continue
            head = m.start(1)
        else:
            # [ or { possibly preceded by type args
            m = re.search(r"(<[^<>]*>)?\s*$", s[max(0, o - 60):o])
            head = o - (len(m.group(0)) if m else 0)
        cm = re.search(r"\bconst\s+$", s[max(0, head - 20):head])
        if cm:
            out.append(head - len(cm.group(0)) + cm.group(0).index("const"))
    return out


def migrate(path, skip_lines):
    src = open(path, encoding="utf-8").read()
    mask = code_mask(src)
    edits = []  # (start, end, replacement)
    const_del = set()
    sites = 0
    for m in COLOR_RE.finditer(src):
        start, end = m.start(), m.end()
        if not mask[start]:
            continue
        line = src.count("\n", 0, start) + 1
        if line in skip_lines:
            continue
        expr = m.group(0)
        if expr.startswith("_") and not re.search(
            r"(?:static\s+)?(?:const|final)\s+(?:Color\s+)?" + re.escape(expr) + r"\s*=\s*(?:const\s+)?(?:Color\(|Colors\.|AppColors\.)",
            src,
        ):
            continue  # private identifier that isn't a known colour constant
        # already wrapped?
        if re.search(r"context\.t(?:Fg|Bg|Page|Line)\(\s*$", src[max(0, start - 30):start]):
            continue
        ops = openers_before(src, mask, start)
        role = role_for(src, mask, start, ops)
        if not role:
            continue
        bare = re.sub(r"^const\s+", "", expr)
        edits.append((start, end, f"context.{role}({bare})"))
        for p in const_positions(src, mask, ops):
            const_del.add(p)
        sites += 1
    if not edits:
        return 0
    for p in const_del:
        # Drop just the keyword (keeps line numbers stable).
        edits.append((p, p + len("const"), ""))
    edits.sort(key=lambda e: e[0], reverse=True)
    out = src
    last = None
    for a, b, r in edits:
        if last is not None and b > last:
            continue  # overlapping
        out = out[:a] + r + out[b:]
        last = a
    if IMPORT not in out:
        ms = list(re.finditer(r"^import .*?;\s*$", out, re.M))
        idx = ms[-1].end() if ms else 0
        out = out[:idx] + "\n" + IMPORT + out[idx:]
        print(f"#import-after-line {out[:idx].count(chr(10)) + 1} {path}")
    open(path, "w", encoding="utf-8").write(out)
    return sites


def main(argv):
    skips = {}
    files = []
    it = iter(argv)
    for a in it:
        if a == "--skip":
            f, l = next(it).rsplit(":", 1)
            skips.setdefault(f, set()).add(int(l))
        else:
            files.append(a)
    total = 0
    for f in files:
        n = migrate(f, skips.get(f, set()))
        if n:
            print(f"{n:5d}  {f}")
        total += n
    print(f"total sites: {total}")


if __name__ == "__main__":
    main(sys.argv[1:])
