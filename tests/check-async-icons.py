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
# (file://, fileUrl(, Qt.resolvedUrl(, and nothing that can be a theme icon)
# or the block (or a comment line directly above it) says
# `// async-image-ok: <why its source can never be a theme icon>`. A marked
# block passes whatever it says: a mutation that tests this check must
# target an unmarked Image, or remove the marker too. Namespaced types
# (Q.Image) count, and so does an assignment (img.asynchronous = true).
# Each run first checks a fixture it must flag, so a blind check fails.
#
# Copied from the go-public skill's omarchy-qt-pitfalls.sh (check 3), as of
# 2026-12-07. Self-contained: copy it into a plugin's tests as is.
import os, re, sys
root = sys.argv[1]
# Any Image type, a namespaced one too (import QtQuick as Q: Q.Image).
KINDS = r"(?<![\w.])(?:[A-Za-z_]\w*\.)?(Image|IconImage|AnimatedImage|BorderImage)\s*\{"
FILEISH = re.compile(r"file://|fileUrl\(|Qt\.resolvedUrl\(")
# A source that may also be a theme icon passes only when marked.
THEMEISH = re.compile(r"image://|iconPath|\.icon\b|Icon\b")
# An imperative `x.asynchronous = <not false>`: its source can't be seen here.
ASSIGN = re.compile(r"^.*?[\w\])]\.asynchronous\s*=(?!=)\s*([^;\n]+)", re.M)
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


def scan(text):
    """(bad lines, ok count) for one QML file's text."""
    bad, ok = [], 0
    lines = text.split("\n")

    def marked_above(lineno):
        k = lineno - 2
        while k >= 0 and lines[k].strip().startswith("//"):
            if "async-image-ok:" in lines[k]:
                return True
            k -= 1
        return False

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
        lineno = text.count("\n", 0, m.start()) + 1
        s = re.search(r"^\s*source\s*:\s*(.+?)\s*$", own, re.M)
        src = code(s.group(1)) if s else "(source set elsewhere)"
        fileonly = FILEISH.search(src) and not THEMEISH.search(src)
        if "async-image-ok:" in own or marked_above(lineno) or fileonly:
            ok += 1
            continue
        bad.append(f"{lineno}  {m.group(1)}  asynchronous: {code(a.group(1))}  source: {src}")
    for m in ASSIGN.finditer(text):
        if code(m.group(1)) == "false" or m.group(0).lstrip().startswith("//"):
            continue
        lineno = text.count("\n", 0, m.start()) + 1
        if "async-image-ok:" in lines[lineno - 1] or marked_above(lineno):
            ok += 1
            continue
        bad.append(f"{lineno}  (assigned)  {lines[lineno - 1].strip()}")
    return bad, ok


# The check must still see what it's for: a blind check passes everything.
FIXTURE = """import QtQuick
import QtQuick as Q
Image { asynchronous: true; source: "image://icon/x" }
Q.Image { asynchronous: true; source: cond ? "file://" + p : "image://icon/" + n }
Item { Component.onCompleted: img.asynchronous = true }
Image { asynchronous: true; source: "file:///tmp/x.png" }
"""
fb, fo = scan(FIXTURE)
if len(fb) != 3 or fo != 1:
    print(f"FAIL: the check is blind (its fixture: {len(fb)} found, want 3; {fo} passed, want 1)")
    sys.exit(1)

bad = ok = 0
for dp, dns, fns in os.walk(root):
    dns[:] = sorted(d for d in dns if d not in SKIP)
    for fn in sorted(fns):
        if not fn.endswith(".qml"):
            continue
        path = os.path.join(dp, fn)
        b, o = scan(open(path, encoding="utf-8", errors="replace").read())
        ok += o
        for line in b:
            bad += 1
            print(f"{os.path.relpath(path, root)}:{line}")
if bad:
    print(f"FAIL: {bad} asynchronous Image(s) above. A theme icon (image://icon/, anything from "
          "Quickshell.iconPath, a desktop entry's or tray item's icon) must be asynchronous: false. "
          "If the source can only ever be a file, add // async-image-ok: <why> (see header, check 3).")
    sys.exit(1)
print(f"ok: none ({ok} asynchronous Image(s) load files or are marked async-image-ok)")
