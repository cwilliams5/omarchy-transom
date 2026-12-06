#!/usr/bin/env python3
# check-async-icons.py <dir>: fails on asynchronous Images that may load a theme icon.
#
# Why: an Image with `asynchronous: true` and an image://icon/ source runs
# Quickshell's icon provider on Qt Quick's loader thread, while the main thread
# uses the same unlocked QIcon cache (synchronous icon Images,
# Quickshell.iconPath(name, true)). Two threads in it crash the whole shell.
# Theme icons must be `asynchronous: false`; files (file://) may stay async.
#
# Passes an asynchronous Image only if its source is plainly a file
# (file://, fileUrl(, Qt.resolvedUrl() or the block (or a comment line directly
# above it) says `// async-image-ok: <why its source can never be a theme icon>`.
# A marked block passes whatever it says: a mutation that tests this check must
# target an unmarked Image, or remove the marker too.
#
# Copied 2026-12-02 from the go-public skill's omarchy-qt-pitfalls.sh (check 3).
# Self-contained: copy it into a plugin's tests as is.
import os, re, sys
root = sys.argv[1]
KINDS = r"(?<![\w.])(Image|IconImage|AnimatedImage|BorderImage)\s*\{"
FILEISH = re.compile(r"file://|fileUrl\(|Qt\.resolvedUrl\(")
SKIP = {".git", "node_modules", "media", "docs", "test", "tests"}
def code(value):
    """A property's value without a trailing // or /* */ comment (not inside quotes)."""
    out, quote, i = [], None, 0
    while i < len(value):
        c = value[i]
        if quote:
            if c == "\\":
                out.append(value[i:i + 2]); i += 2; continue
            if c == quote:
                quote = None
        elif c in "\"'`":
            quote = c
        elif value.startswith("//", i):
            break
        elif value.startswith("/*", i):
            end = value.find("*/", i + 2)
            i = len(value) if end < 0 else end + 2
            continue
        out.append(c); i += 1
    return "".join(out).strip()

bad = ok = 0
for dp, dns, fns in os.walk(root):
    dns[:] = sorted(d for d in dns if d not in SKIP)
    for fn in sorted(fns):
        if not fn.endswith(".qml"):
            continue
        path = os.path.join(dp, fn)
        text = open(path, encoding="utf-8", errors="replace").read()
        lines = text.split("\n")
        for m in re.finditer(KINDS, text):
            start, depth, i = m.end() - 1, 0, m.end() - 1
            while i < len(text):
                depth += {"{": 1, "}": -1}.get(text[i], 0)
                if depth == 0:
                    break
                i += 1
            own, d = [], 0          # the block's own lines, not nested blocks'
            for ln in text[start + 1:i].split("\n"):
                if d == 0:
                    own.append(ln)
                d = max(0, d + ln.count("{") - ln.count("}"))
            own = "\n".join(own).replace(";", "\n")   # one-liners: Image { source: x; asynchronous: true }
            a = re.search(r"^\s*asynchronous\s*:\s*(.+?)\s*$", own, re.M)
            if not a or code(a.group(1)) == "false":
                continue
            asyncv = code(a.group(1))
            lineno = text.count("\n", 0, m.start()) + 1
            above, k = [], lineno - 2       # the comment lines directly above the block
            while k >= 0 and lines[k].strip().startswith("//"):
                above.append(lines[k]); k -= 1
            above = "\n".join(above)
            s = re.search(r"^\s*source\s*:\s*(.+?)\s*$", own, re.M)
            src = code(s.group(1)) if s else "(source set elsewhere)"
            where = f"{os.path.relpath(path, root)}:{lineno}"
            if "async-image-ok:" in own or "async-image-ok:" in above or FILEISH.search(src):
                ok += 1
                continue
            bad += 1
            print(f"{where}  {m.group(1)}  asynchronous: {asyncv}  source: {src}")
if bad:
    print(f"FAIL: {bad} asynchronous Image(s) above. A theme icon (image://icon/, anything from "
          "Quickshell.iconPath, a desktop entry's or tray item's icon) must be asynchronous: false. "
          "If the source can only ever be a file, add // async-image-ok: <why> (see this script's header).")
    sys.exit(1)
print(f"ok: none ({ok} asynchronous Image(s) load files or are marked async-image-ok)")
