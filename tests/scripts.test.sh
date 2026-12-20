#!/bin/bash
# The minimize script, run against a stand-in hyprctl that logs what it's
# asked and answers from fixtures, and the pointer chunks run in Lua. Nothing
# reaches Hyprland.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
dir=$(mktemp -d -t transom-scripts.XXXXXX)
trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/bin"
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok - $1"; else echo "not ok - $1"; echo "    got:  $2"; echo "    want: $3"; fail=1; fi; }

# hyprctl: the active window and clients from fixture files; dispatches
# logged, answered "ok" unless the request contains $DISPATCH_FAILS.
# HYPR_HANGS: "clients" never answers (sleeps past every deadline);
# HYPR_ACTIVE_HANGS: "activewindow" doesn't either.
# CLIENTS_SECOND: how the second "clients" answers: half (half a list, then
# fails), whole (the whole list, then fails), cut (half a list, exit 0).
# HYPR_STUBBORN: the same, ignoring the polite stop (only a kill ends it).
cat > "$dir/bin/hyprctl" <<EOF
#!/bin/bash
case "\$1" in
  activewindow) [ -n "\${HYPR_ACTIVE_HANGS:-}" ] && sleep 5; cat "$dir/active.json" ;;
  clients) [ -n "\${HYPR_STUBBORN:-}" ] && { trap '' TERM; sleep 6; }; [ -n "\${HYPR_HANGS:-}" ] && sleep 5
    if [ -n "\${CLIENTS_SECOND:-}" ]; then n=\$(( \$(cat "$dir/ccount" 2>/dev/null || echo 0) + 1 )); echo \$n > "$dir/ccount"
      if [ \$n = 2 ]; then case "\$CLIENTS_SECOND" in
        half) echo '[{"address":'; exit 1 ;;
        whole) cat "$dir/clients.json"; exit 1 ;;
        cut) echo '[{"address":'; exit 0 ;;
      esac; fi
    fi
    cat "$dir/clients.json" ;;
  repl)
    echo "repl \$2" >> "$dir/dispatches.txt"; echo ok ;;
  dispatch)
    echo "\$2" >> "$dir/dispatches.txt"
    if [ -n "\${DISPATCH_FAILS:-}" ] && [[ "\$2" == *"\$DISPATCH_FAILS"* ]]; then echo "error: refused"; else echo ok; fi ;;
esac
EOF
chmod +x "$dir/bin/hyprctl"
export PATH="$dir/bin:$PATH"

# ---------------------------------------------------------------- minimize

echo '{"address":"0xa1","workspace":{"id":2,"name":"2"}}' > "$dir/active.json"
echo '[{"address":"0xa1","workspace":{"id":2,"name":"2"},"tags":[]},{"address":"0xb2","workspace":{"id":3,"name":"3"},"tags":["omarchy-minimized-from-1"]},{"address":"0xc3","workspace":{"id":-98,"name":"special:scratchpad"},"tags":[]}]' > "$dir/clients.json"

: > "$dir/dispatches.txt"
"$repo/minimize"
check "minimize (the active window): tagged, moved, and focus stays on its workspace" \
  "$(grep -c 'omarchy-minimized-from-2' "$dir/dispatches.txt"),$(grep -c 'special:minimized' "$dir/dispatches.txt"),$(grep -c 'hl.dsp.focus({ workspace = "2" })' "$dir/dispatches.txt")" "1,1,1"

: > "$dir/dispatches.txt"
"$repo/minimize" --keep-pointer
check "--keep-pointer: the move and the focus run as one chunk with the pointer's moves off, then back" \
  "$(grep -c '^repl ' "$dir/dispatches.txt"),$(grep '^repl ' "$dir/dispatches.txt" | grep -c 'no_warps = true.*special:minimized.*hl.dsp.focus({ workspace = "2" }).*no_warps = w')" "1,1"
check "...and nothing went through a plain dispatch but the tag" "$(grep -v -c -e '^repl ' -e 'omarchy-minimized-from' "$dir/dispatches.txt")" "0"

: > "$dir/dispatches.txt"
"$repo/minimize" 0xb2
check "minimize another window: no jump to its workspace (R1-M6)" "$(grep -c 'hl.dsp.focus' "$dir/dispatches.txt")" "0"
check "...its old minimized-from tag is replaced" "$(grep -c -- '-omarchy-minimized-from-1' "$dir/dispatches.txt"),$(grep -c '+omarchy-minimized-from-3' "$dir/dispatches.txt")" "1,1"

: > "$dir/dispatches.txt"
got=""; for how in half whole cut; do rm -f "$dir/ccount"; : > "$dir/dispatches.txt"; CLIENTS_SECOND=$how "$repo/minimize" 0xb2; got="$got$?:$(wc -l < "$dir/dispatches.txt") "; done
check "the window list unreadable when its old tags are read (failed, failed after a whole list, cut short): nothing tagged or moved, each time" "$got" "1:0 1:0 1:0 "
: > "$dir/dispatches.txt"
DISPATCH_FAILS="+omarchy-minimized-from" "$repo/minimize" 0xb2; status=$?
check "the tag refused: the window isn't moved (it would have no way back)" "$status,$(grep -c 'special:minimized' "$dir/dispatches.txt")" "1,0"

: > "$dir/dispatches.txt"
"$repo/minimize" 0xc3; status=$?
check "a window on a special workspace isn't minimized" "$status,$(wc -l < "$dir/dispatches.txt")" "1,0"
"$repo/minimize" '0x1" })'; status=$?
check "an address that isn't one is refused before any dispatch" "$status,$(wc -l < "$dir/dispatches.txt")" "1,0"
: > "$dir/dispatches.txt"; start=$(date +%s%N); HYPR_ACTIVE_HANGS=1 "$repo/minimize" 0xb2; status=$?; took=$(( ($(date +%s%N) - start) / 1000000 ))
check "Hyprland not answering which window is active: given up at that call's deadline, the given window still minimized" "$status,$((took < 4500)),$(grep -c 'special:minimized' "$dir/dispatches.txt")" "0,1,1"
: > "$dir/dispatches.txt"
start=$(date +%s%N); HYPR_HANGS=1 "$repo/minimize" 0xb2; status=$?; took=$(( ($(date +%s%N) - start) / 1000000 ))
check "Hyprland not answering: minimize gives up within its deadline, moving nothing" "$status,$((took < 4000)),$(wc -l < "$dir/dispatches.txt")" "1,1,0"
start=$(date +%s%N); HYPR_STUBBORN=1 "$repo/minimize" 0xb2 2>/dev/null; status=$?; took=$(( ($(date +%s%N) - start) / 1000000 ))
check "...even one that ignores the polite stop: killed a second after its deadline" "$status,$((took < 4500)),$(wc -l < "$dir/dispatches.txt")" "1,1,0"

# minimize's chunk is never a request of k * 1023 bytes (Hyprland would
# freeze): measure it, then make an address that would land it on 1023.
: > "$dir/dispatches.txt"; "$repo/minimize" --keep-pointer 0xb2
base=$(sed -n 's/^repl //p' "$dir/dispatches.txt" | head -1 | tr -d '\n' | wc -c)
long="0xb2$(printf 'a%.0s' $(seq 1 $(( 1017 - base ))))"
echo "[{\"address\":\"$long\",\"workspace\":{\"id\":3,\"name\":\"3\"},\"tags\":[]}]" > "$dir/clients.json"
: > "$dir/dispatches.txt"; "$repo/minimize" --keep-pointer "$long"
sent=$(sed -n 's/^repl //p' "$dir/dispatches.txt" | head -1 | tr -d '\n' | wc -c)
check "minimize's chunk is moved off a 1023-byte request by a space" "$(( (6 + sent) % 1023 != 0 )),$(( sent == 1018 ))" "1,1"
echo '[{"address":"0xa1","workspace":{"id":2,"name":"2"},"tags":[]},{"address":"0xb2","workspace":{"id":3,"name":"3"},"tags":["omarchy-minimized-from-1"]},{"address":"0xc3","workspace":{"id":-98,"name":"special:scratchpad"},"tags":[]}]' > "$dir/clients.json"

# The pointer chunks (Transom's TasksModel.dispatchChunk and minimize's),
# run in Lua against a stand-in Hyprland API: the steps run with the
# pointer's moves off and the user's values come back; with an option
# Hyprland no longer has, the steps still run and nothing is left changed.
lua=$(command -v lua5.4 || command -v lua || true)
if [ -n "$lua" ]; then
  cat > "$dir/hl.lua" <<'LUA'
local cfg = { ["cursor.no_warps"] = false, ["cursor.warp_on_change_workspace"] = 1 }
if os.getenv("OPTION_GONE") then cfg["cursor.warp_on_change_workspace"] = nil end
local ran = {}
hl = {
  get_config = function(name) return cfg[name] end,
  config = function(t)
    for key, value in pairs(t.cursor) do
      if cfg["cursor." .. key] == nil then error("no such option: " .. key) end
      cfg["cursor." .. key] = value
    end
  end,
  dispatch = function(step) ran[#ran + 1] = step .. (cfg["cursor.no_warps"] and "+kept" or "") end,
  dsp = setmetatable({}, { __index = function(_, name) return function() return name end end }),
}
hl.dsp.window = hl.dsp
local chunk = assert(load(io.read("a")))
chunk()
print(table.concat(ran, ",") .. " " .. tostring(cfg["cursor.no_warps"]) .. " " .. tostring(cfg["cursor.warp_on_change_workspace"]))
LUA
  ts_chunk=$(node -e 'console.log(require(process.argv[1]).dispatchChunk(["hl.dsp.focus({ window = \"address:0x1\" })"], true))' "$repo/src/TasksModel.js")
  check "the bar's chunk: the step runs with the pointer kept, then the user's values are back" "$("$lua" "$dir/hl.lua" <<<"$ts_chunk")" "focus+kept false 1"
  check "...with an option gone: the step still runs, nothing left changed" "$(OPTION_GONE=1 "$lua" "$dir/hl.lua" <<<"$ts_chunk")" "focus false nil"
  : > "$dir/dispatches.txt"; "$repo/minimize" --keep-pointer >/dev/null
  mini_chunk=$(sed -n 's/^repl //p' "$dir/dispatches.txt")
  check "minimize's chunk: the same" "$("$lua" "$dir/hl.lua" <<<"$mini_chunk")" "move+kept,focus+kept false 1"
  check "...with an option gone: the same" "$(OPTION_GONE=1 "$lua" "$dir/hl.lua" <<<"$mini_chunk")" "move,focus false nil"
else
  echo "skipped - the pointer chunks in Lua (no lua installed)"
fi

# ------------------------------------------------------------ read-capped

# Transom's files are read by src/read-capped, never by the shell: it prints
# a regular file of at most <cap> bytes, and says why not by exit code.
rc() { timeout -k 1 2 "$repo/src/read-capped" "$@" 2>/dev/null; echo "|$?"; }
mkdir -p "$dir/rc"
printf '{"a": 1}\n\n' > "$dir/rc/ok.json"
check "read-capped: a small regular file, as it is (trailing newlines kept)" "$(rc "$dir/rc/ok.json" 100 | od -c | head -2 | tail -1 | tr -s ' ')" "$(printf '{"a": 1}\n\n|0\n' | od -c | head -2 | tail -1 | tr -s ' ')"
check "...missing" "$(rc "$dir/rc/none.json" 100)" "|3"
mkfifo "$dir/rc/pipe.json"
check "...a pipe is never opened (and the read doesn't wait on it)" "$(rc "$dir/rc/pipe.json" 100)" "|4"
ln -s /dev/zero "$dir/rc/zero.json"
check "...a link to a device is not a regular file" "$(rc "$dir/rc/zero.json" 100)" "|4"
check "...a folder neither" "$(rc "$dir/rc" 100)" "|4"
ln -s "$dir/rc/gone.json" "$dir/rc/dangling.json"; ln -s "$dir/rc/loop.json" "$dir/rc/loop.json"
check "...a link that leads nowhere (dangling, or a loop) isn't \"missing\": a save would replace the link" "$(rc "$dir/rc/dangling.json" 100)$(rc "$dir/rc/loop.json" 100)" "|4|4"
ln -s "$dir/rc/ok.json" "$dir/rc/link.json"
check "...a link to a regular file is read (a dotfile manager's)" "$(rc "$dir/rc/link.json" 100 | tail -c 3)" "|0"
printf '%s' "$(head -c 101 /dev/zero | tr '\0' 'x')" > "$dir/rc/big.json"
check "...over the cap: nothing printed" "$(rc "$dir/rc/big.json" 100)" "|5"
check "...exactly the cap is fine" "$(rc "$dir/rc/big.json" 101 | tail -c 3)" "|0"
printf 'é' > "$dir/rc/utf8.json"
check "...the cap counts bytes, not characters" "$(rc "$dir/rc/utf8.json" 1)" "|5"
{ printf '{"a":1}'; head -c 30 /dev/zero; } > "$dir/rc/nul.json"
check "...NUL bytes count too (bash would drop them before the count)" "$(rc "$dir/rc/nul.json" 20)" "|5"
# Bytes that aren't UTF-8 (a hand edit saved as Latin-1): refused, never
# handed to the shell, which would turn them into U+FFFD for the next save
# to write back.
printf '{"a": "caf\xe9"}\n' > "$dir/rc/latin1.json"; printf '{"a": "caf\xc3\xa9 \xe2\x9c\x93"}\n' > "$dir/rc/utf8-text.json"
check "...as Transom 0.3.0's shell asked for it (--private), still running after an update until the shell restarts: the file" \
  "$(rc --private "$dir/rc/ok.json" 100 | od -c | head -2 | tail -1 | tr -s ' ')" "$(printf '{"a": 1}\n\n|0\n' | od -c | head -2 | tail -1 | tr -s ' ')"
check "...bytes that aren't UTF-8 text: refused (7), nothing printed" "$(rc "$dir/rc/latin1.json" 100)" "|7"
# --private (Transom's own file): what was read is made private if it wasn't,
# and nothing is done to one that is (a chmod that changes nothing still
# makes a change event the watcher would read again).
printf '{"p": 1}\n' > "$dir/rc/open.json"; chmod 644 "$dir/rc/open.json"
check "...--private: a file others could read is made private, and printed as it is" "$(rc --private "$dir/rc/open.json" 100 | head -1),$(stat -c %a "$dir/rc/open.json")" '{"p": 1},600'
c0=$(stat -c %Z "$dir/rc/open.json"); sleep 1.1; rc --private "$dir/rc/open.json" 100 >/dev/null
check "...and one already private is left alone (its change time doesn't move)" "$(stat -c %Z "$dir/rc/open.json")" "$c0"
modes=""; for m in 640 660 604 700; do chmod $m "$dir/rc/open.json"; rc --private "$dir/rc/open.json" 100 >/dev/null; modes="$modes$(stat -c %a "$dir/rc/open.json") "; done
check "...group or other bits of any kind go; the owner's stay" "$modes" "600 600 600 700 "
# Every malformed form, not only a stray byte: past U+10FFFF, a 5-byte
# form, a surrogate, an overlong (glibc's UTF-8 decoder took the first two).
bad=""; for seq in '\xf4\x90\x80\x80' '\xf8\x88\x80\x80\x80' '\xed\xa0\x80' '\xc0\xaf'; do printf "{\"a\": \"$seq\"}" > "$dir/rc/bad.json"; bad="$bad$(rc "$dir/rc/bad.json" 100)"; done
check "...nor any malformed form: past U+10FFFF, 5 bytes long, a surrogate, overlong" "$bad" "|7|7|7|7"
check "...UTF-8 beyond ASCII: printed as it is" "$(rc "$dir/rc/utf8-text.json" 100 | od -An -tx1 | tr -d ' \n')" "$(printf '{"a": "caf\xc3\xa9 \xe2\x9c\x93"}\n|0\n' | od -An -tx1 | tr -d ' \n')"
{ printf '{"a":"x'; head -c 1 /dev/zero; printf 'y"}'; } > "$dir/rc/nul2.json"
check "...and a NUL never vanishes from what's printed (the text isn't valid JSON then)" "$(rc "$dir/rc/nul2.json" 100 | od -An -c | tr -s ' ')" "$(printf '{"a":"x\001y"}|0\n' | od -An -c | tr -s ' ')"
printf 'x' > "$dir/rc/locked.json"; chmod 000 "$dir/rc/locked.json"
[ -r "$dir/rc/locked.json" ] || check "...unreadable" "$(rc "$dir/rc/locked.json" 100)" "|6"
chmod 644 "$dir/rc/locked.json"
check "...bad arguments" "$(rc "$dir/rc/ok.json" lots)" "|2"
# A read that stalls (a pipe swapped in after the check) ends at the deadline.
printf '#!/bin/sh\nsleep 5\n' > "$dir/bin/head"; chmod +x "$dir/bin/head"
start=$(date +%s%N); got=$(rc "$dir/rc/ok.json" 100); took=$(( ($(date +%s%N) - start) / 1000000 ))
rm "$dir/bin/head"
check "...a stalled read ends at its deadline, printing nothing" "$got,$((took < 4000))" "|124,1"

# No FileView in the code reads a file (rule 23): each is watch-only or a
# writer (preload: false), and the reads go through read-capped.
readers=$(python3 - "$repo/src" <<'PYEOF'
import os, re, sys
out = []
for dp, dns, fns in os.walk(sys.argv[1]):
    for fn in sorted(fns):
        if not fn.endswith(".qml"): continue
        text = open(os.path.join(dp, fn)).read()
        for m in re.finditer(r"(?<![\w.])(?:[A-Za-z_]\w*\.)?FileView\s*\{", text):
            i, depth = m.end() - 1, 0
            while i < len(text):
                depth += {"{": 1, "}": -1}.get(text[i], 0)
                if depth == 0: break
                i += 1
            if not re.search(r"^\s*preload\s*:\s*false\b", text[m.end():i], re.M):
                out.append(f"{fn}:{text.count(chr(10), 0, m.start()) + 1}")
print(" ".join(out))
PYEOF
)
check "no FileView reads a file in the shell (preload: false; reads go through read-capped)" "$readers" ""
# ...and nothing asks one to read (reload(), text() wait for a whole read).
calls=$(grep -rn -E '\.reload\(\)|\.text\(\)' "$repo"/src --include=*.qml || true)
check "...nor calls one to read (reload(), text())" "$calls" ""

# ------------------------------------------------- theme icons, main thread

# An asynchronous Image with an image://icon source runs Quickshell's icon
# provider on Qt's loader thread, racing the main thread's synchronous icons
# in Qt's unlocked icon cache: the whole shell crashed as windows opened.
# Theme icons load synchronously; only file:// sources may be asynchronous.
icons=$(python3 "$repo/tests/check-async-icons.py" "$repo" 2>&1) && icons=ok
check "no asynchronous Image can load a theme icon (they crashed the shell)" "$icons" "ok"
# Every helper's deadline also kills (timeout -k): one that ignores the
# polite stop would otherwise keep its Process running, and a Process that
# waits for its end never runs again. And every helper whose output the
# shell collects (StdioCollector buffers it whole) has it cut (head -c).
nok=$(grep -n -E '"timeout", ("[0-9]|String\()|timeout [0-9]' "$repo/minimize" "$repo"/src/*.qml "$repo"/src/*/*.qml | grep -v '^\s*//' || true)
check "every timeout kills a helper that ignores its stop (-k)" "$nok" ""
uncapped=""
for f in "$repo"/src/*.qml "$repo"/src/*/*.qml; do
  # A collector marked "output-capped:" says what bounds its helper's
  # output (read-capped's cap, write-swap's one line it builds itself).
  n=$(grep -c 'StdioCollector' "$f"); c=$(grep -c -e 'head -c' -e 'output-capped:' "$f")
  [ "$n" -gt "$c" ] && uncapped+="$(basename "$f") "
done
check "every collected helper output is cut at the source (head -c)" "$uncapped" ""
# The writer is what its deadline watches (no shell between, CappedWrite),
# so a writer that ignores the stop (it does from its swap until its check
# is done) is still killed 3 s later. A shell between would die at the stop,
# and timeout, its child gone, would never send the kill.
direct=$(grep -c '"timeout", "-k", "3", "5", writer.script, ' "$repo/src/CappedWrite.qml")
printf '#!/bin/sh\ntrap "" TERM\nsleep 20\n' > "$dir/stubborn"; chmod +x "$dir/stubborn"
start=$(date +%s); timeout -k 3 1 "$dir/stubborn"; took=$(( $(date +%s) - start ))
check "the writer runs directly under its deadline (the shape, shown with a stand-in that ignores the stop: killed 3 s later)" "$direct,$(( took < 8 ))" "1,1"
# The deadline covers the whole pipeline, its reader included: one inside
# a bash -c pipeline leaves the reader waiting on anything that kept the
# output open (the marketplace reviewer's #16241).
inside=$(grep -n -E '"-c", "[^"]*timeout ' "$repo"/src/*.qml "$repo"/src/*/*.qml || true)
check "no deadline sits inside a pipeline: it wraps the whole of it" "$inside" ""
# Nothing runs detached but an app starting (rule 24): a short run goes
# through Runner.qml (one at a time, a deadline, a capped queue), so a
# stalled Hyprland can't pile runs up (the marketplace reviewer's #17219).
# Each detached start says why, in a "detached-ok:" comment just above it.
detached=$(for f in "$repo"/src/*.qml "$repo"/src/*/*.qml; do
  awk -v f="$(basename "$f")" '
    /execDetached|execArgv|startDetached/ && !/^[[:space:]]*\/\// && p1 !~ /detached-ok:/ && p2 !~ /detached-ok:/ { print f ":" NR }
    { p2 = p1; p1 = $0 }' "$f"
done)
check "nothing runs detached but an app starting, each saying why (detached-ok)" "$detached" ""

# A capped pipeline reports its first command's failure (pipefail): without
# it, a helper that failed after printing an answer looked like a clean run,
# and its output was used (the marketplace reviewer: output only after a
# clean exit). Every QML file with one sets pipefail.
nopf=$(grep -l -E "\| head -c" "$repo"/src/*.qml "$repo"/src/*/*.qml | while read -r f; do grep -q 'set -o pipefail' "$f" || echo "$(basename "$f")"; done)
check "every capped pipeline reports its first command's failure (pipefail)" "$nopf" ""

# A helper's output is used only after a clean exit (the marketplace
# reviewer's rule): a collector only keeps the text when it arrives, and
# the run's exit decides. So no onStreamFinished does more than store it.
eager=$(grep -n 'onStreamFinished' "$repo"/src/*.qml "$repo"/src/*/*.qml | grep -v -E 'onStreamFinished: [A-Za-z]+\.[A-Za-z]+ = text(\.trim\(\))? \}$')
check "a helper's output is only kept when it arrives, and used after a clean exit" "$eager" ""

# ...and the check still sees one: a check gone blind would pass the above.
mkdir -p "$dir/qml"
printf 'import QtQuick\nImage { asynchronous: true; source: "image://icon/x" }\n' > "$dir/qml/Bad.qml"
check "...the check itself fails an asynchronous theme icon" "$(python3 "$repo/tests/check-async-icons.py" "$dir/qml" >/dev/null 2>&1; echo $?)" "1"

# Every Omarchy command Transom runs exists in the Omarchy installed here:
# Omarchy 4.6 dropped omarchy-launch-config-editor, and the bar menu's
# "Transom settings…" opened nothing, silently (a detached run). Both forms:
# a script name ("omarchy-launch-tui ...", ["omarchy-agent", ...]) and the
# dispatcher's words ("omarchy launch or focus tui btop", resolved as
# Omarchy does, the longest run of words that names a script).
missing=$(python3 - "$repo/src" "${OMARCHY_PATH:-/usr/share/omarchy}/bin" <<'CMDCHECK'
import os, re, sys
src, bindir = sys.argv[1], sys.argv[2]
have = set(os.listdir(bindir))
# Layer-shell namespaces, not commands.
names = {"omarchy-bar", "omarchy-bar-mist"}
out = []
for root, _, files in os.walk(src):
    for f in sorted(files):
        if not f.endswith((".qml", ".js")):
            continue
        for n, line in enumerate(open(os.path.join(root, f), encoding="utf-8"), 1):
            if line.lstrip().startswith("//"):
                continue
            for m in re.finditer(r'"(omarchy-[a-z][a-z-]*)[" ]', line):
                if m.group(1) not in names and m.group(1) not in have:
                    out.append(f"{f}:{n} {m.group(1)}")
            for m in re.finditer(r'"omarchy((?: [a-z][a-z0-9-]*)+)', line):
                words = m.group(1).split()
                if not any("omarchy-" + "-".join(words[:k]) in have for k in range(len(words), 0, -1)):
                    out.append(f"{f}:{n} omarchy{m.group(1)}")
print("\n".join(out))
CMDCHECK
)
check "every Omarchy command Transom runs exists in the Omarchy installed here" "$missing" ""

# read-capped --digest: the SHA-256 of what it prints comes first (NUL
# bytes counted as the \001 it prints), the file as before after it.
printf '{"d": 1}\n' > "$dir/dg.json"
check "read-capped --digest: a line with the digest of what it prints and the file it read (device:inode), then the file" \
  "$(rc --digest "$dir/dg.json" 100 | tr '\n' '~')" "$(printf '{"d": 1}\n' | sha256sum | cut -c1-64)@$(stat -c '%d:%i' "$dir/dg.json")~{\"d\": 1}~|0~"
printf 'a\000b' > "$dir/dgnul.json"
check "...NUL bytes counted as the \\001 it prints" "$(rc --digest "$dir/dgnul.json" 100 | head -1 | cut -d@ -f1)" "$(printf 'a\001b' | sha256sum | cut -c1-64)"
mkdir -p "$dir/dglink"; printf '{}' > "$dir/dglink/real.json"; ln -s real.json "$dir/dglink/l.json"
check "...through a link, the file it leads to" "$(rc --digest "$dir/dglink/l.json" 100 | head -1 | cut -d@ -f2)" "$(stat -c '%d:%i' "$dir/dglink/real.json")"
# The identity is the file read, from the descriptor it was read through:
# the link re-pointed just after the read (a head that does it) still gives
# the first file's, never the one the path leads to now.
printf '{}' > "$dir/dglink/other.json"; mkdir -p "$dir/dgbin"
printf '#!/bin/sh\n/usr/bin/head "$@"; s=$?\nln -sfn other.json "%s/dglink/l.json"\nexit $s\n' "$dir" > "$dir/dgbin/head"; chmod +x "$dir/dgbin/head"
check "...the file read, even when the link is re-pointed just after the read" \
  "$(PATH="$dir/dgbin:$PATH" rc --digest "$dir/dglink/l.json" 100 | head -1 | cut -d@ -f2),$(readlink "$dir/dglink/l.json")" "$(stat -c '%d:%i' "$dir/dglink/real.json"),other.json"
ln -sfn real.json "$dir/dglink/l.json"
check "...a missing file: the folder it's missing from, and exit 3" "$(rc --digest "$dir/dglink/none.json" 100 | tr '\n' '~')" "-@$(stat -c '%d:%i' "$dir/dglink")~|3~"
check "...a missing folder too: nothing" "$(rc --digest "$dir/dglink/no/none.json" 100)" "|3"

# ------------------------------------------------------------- write-swap
# The only way Transom writes its settings (rule 19): the new text swapped
# in for the file in one step (mv --exchange), only into the very file the
# save read, holding what it read. Another program's save is never lost,
# nothing it replaces is ever deleted, and "another file now" (exit 10) is
# told apart from "the same file, other bytes" (exit 7).
ws() { local text=$1; shift; printf '%s' "$text" | timeout -k 3 5 "$repo/src/write-swap" "$@" >/dev/null 2>&1; echo "$?"; }
sum() { "$repo/src/read-capped" --digest "$1" 1000 | head -1; }
# Stray temporary files (.<name>.XXXXXX) beside the files, and kept versions.
left() { ls -A "$1" | grep -cE '^\.[A-Za-z0-9_-]+\.json\.[A-Za-z0-9]{6}$'; }
kept() { ls -A "$1" | grep -c '\.kept-'; }
mkdir -p "$dir/ws"; w="$dir/ws"
printf '{"a": 1}\n' > "$w/t.json"; chmod 644 "$w/t.json"; d=$(sum "$w/t.json")
check "write-swap: saved, the file made private, nothing stray left" \
  "$(ws '{"a": 2}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(stat -c %a "$w/t.json"),$(left "$w")" '0,{"a": 2},600,0'
check "...and the version it replaced kept beside it, never deleted" "$(kept "$w"),$(cat "$w"/.t.json.kept-*)" '1,{"a": 1}'
# (A save makes a new file: read it again, then another program saves it in place.)
d=$(sum "$w/t.json"); printf '{"a": "theirs"}\n' > "$w/t.json"
check "...the same file changed since it was read (another program saved it in place): left as it is (7)" \
  "$(ws '{"a": 3}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(left "$w")" '7,{"a": "theirs"},0'
printf '{"a": 2}\n' > "$w/t.json"
# It says which file it made: the caller's next "file read".
printf '{"i": 1}\n' > "$w/i.json"; out=$(printf '{"i": 2}' | "$repo/src/write-swap" "$w/i.json" "$(sum "$w/i.json")" 8 1000)
check "...it prints the identity of the file it made, and nothing else" "$out" "$(stat -c '%d:%i' "$w/i.json")"
# Missing: made only if it's still missing, and only in the folder it was
# missing from.
check "...missing when read: made, private" "$(ws '{"n": 1}' "$w/new.json" "$(sum "$w/new.json")" 8 1000),$(cat "$w/new.json"),$(stat -c %a "$w/new.json"),$(left "$w")" '0,{"n": 1},600,0'
check "...missing when read, there now: another file (10), left as it is" "$(ws '{"n": 2}' "$w/new.json" - 8 1000),$(cat "$w/new.json"),$(left "$w")" '10,{"n": 1},0'
mkdir -p "$w/d1" "$w/d2"; ln -sfn d1 "$w/dir"; dm=$(sum "$w/dir/m.json"); ln -sfn d2 "$w/dir"
check "...missing from one folder, the folder's link re-pointed since: another file (10), nothing made" \
  "$(ws '{"m": 1}' "$w/dir/m.json" "$dm" 8 1000),$(ls "$w/d1" "$w/d2" | grep -c m.json)" '10,0'
d=$(sum "$w/t.json")
check "...a write cut short (a full disk): nothing written, nothing left beside it" "$(ws '{"a"' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(left "$w")" '6,{"a": 2},0'
check "...past the cap: nothing written" "$(ws '{"a": 22}' "$w/t.json" "$d" 9 8),$(cat "$w/t.json")" '6,{"a": 2}'
mkdir -p "$w/real"; printf '{"l": 1}\n' > "$w/real/x.json"; ln -s real/x.json "$w/link.json"
check "...a symlinked file: the link stays a link, its file holds the save, the old version kept beside it" \
  "$(ws '{"l": 2}' "$w/link.json" "$(sum "$w/link.json")" 8 1000),$(readlink "$w/link.json"),$(cat "$w/real/x.json"),$(kept "$w/real")" '0,real/x.json,{"l": 2},1'
mkdir "$w/dir.json"
check "...a folder where the file was: another file (10), left alone" "$(ws '{}' "$w/dir.json" "$d" 2 1000),$(left "$w")" '10,0'
rmdir "$w/dir.json"
# An editor that opened the file before the save and writes after it: its
# write lands in the kept version (the same file, renamed), never lost.
printf '{"e": 1}\n' > "$w/e.json"; d=$(sum "$w/e.json"); exec 9<>"$w/e.json"
ws '{"e": 2}' "$w/e.json" "$d" 8 1000 >/dev/null; printf '{"e": "editor"}\n' >&9; exec 9>&-
check "...an editor still writing into the version it replaced: its write is in the kept version" \
  "$(cat "$w/e.json"),$(cat "$w"/.e.json.kept-*)" '{"e": 2},{"e": "editor"}'
# A disk that can't swap files (no RENAME_EXCHANGE): nothing written, not
# even a plain replace, which could lose another program's save.
mkdir -p "$dir/noxbin"; printf '#!/bin/sh\nfor a; do [ "$a" = --exchange ] && exit 1; done\nexec /usr/bin/mv "$@"\n' > "$dir/noxbin/mv"; chmod +x "$dir/noxbin/mv"
d=$(sum "$w/t.json")
check "...a disk that can't swap files: nothing written, nothing left beside it" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"a": 4}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(left "$w")" '8,{"a": 2},0'
# Another program's save in place between the read and the swap (the stand-in
# writes into the file just before the first exchange): theirs goes back,
# and this save's text, in place for that moment, is kept beside it.
mkdir -p "$w/c"; printf '{"c": 1}\n' > "$w/c/t.json"; d=$(sum "$w/c/t.json")
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\n[ $n = 1 ] && printf "{\\"c\\": \\"theirs\\"}\\n" > "%s/c/t.json"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
check "...another program's save just before the swap: theirs in place (7), this save's text kept beside it" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"c": 2}' "$w/c/t.json" "$d" 8 1000),$(cat "$w/c/t.json"),$(cat "$w"/c/.t.json.kept-*),$(left "$w/c")" '7,{"c": "theirs"},{"c": 2},0'
# A save that lands between the swap and the swap back: whatever came out
# is kept beside the file, never deleted.
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\n[ $n = 2 ] && printf third > "%s/t.json"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
printf '{"a": 5}\n' > "$w/t.json"; d=$(sum "$w/t.json"); printf '{"a": 55}\n' > "$w/t.json"
check "...another save while it swaps back: theirs in place, the one in between kept beside it (said: 9)" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"a": 6}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(cat "$w"/t.json.conflict-* 2>/dev/null),$(left "$w")" '9,{"a": 55},third,0'
rm -f "$dir/mvcount"; printf '{"a": 5}\n' > "$w/t.json"; d=$(sum "$w/t.json"); printf '{"a": 55}\n' > "$w/t.json"
check "...and a second one in the same second gets a name of its own, nothing hidden left" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"a": 6}' "$w/t.json" "$d" 8 1000),$(ls "$w" | grep -c '^t\.json\.conflict-'),$(left "$w")" '9,2,0'
rm -f "$w"/t.json.conflict-* "$dir/mvcount"
# Not the file the save read, even holding the same bytes (the
# marketplace reviewer's #18670): a link re-pointed after the read, or the
# file replaced. Refused as another file (10), the other file never touched.
printf '{"same": 1}\n' > "$w/real/s1.json"; printf '{"same": 1}\n' > "$w/real/s2.json"; ln -sfn real/s1.json "$w/link.json"; d=$(sum "$w/link.json")
ln -sfn real/s2.json "$w/link.json"; c0=$(stat -c %z "$w/real/s2.json")
check "...a link re-pointed after the read to a file with the same bytes: another file (10), neither written" \
  "$(ws '{"same": 2}' "$w/link.json" "$d" 11 1000),$(cat "$w/real/s1.json"),$(cat "$w/real/s2.json")" '10,{"same": 1},{"same": 1}'
check "...and that other file isn't touched at all (not even swapped in and back)" "$(stat -c %z "$w/real/s2.json")" "$c0"
printf '{"p": 1}\n' > "$w/t.json"; d=$(sum "$w/t.json"); printf '{"p": 1}\n' > "$w/t2.json"; mv "$w/t2.json" "$w/t.json"
check "...a file replaced after the read by one with the same bytes: another file (10), not written" "$(ws '{"p": 2}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json")" '10,{"p": 1}'
# Replaced by an identical copy just before the swap (between the check
# before it and the exchange): the check after the exchange catches it.
printf '{"q": 1}\n' > "$w/t.json"; d=$(sum "$w/t.json")
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\n[ $n = 1 ] && cp "%s/t.json" "%s/t.copy" && /usr/bin/mv "%s/t.copy" "%s/t.json"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" "$w" "$w" "$w" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
check "...a file replaced by an identical copy just before the swap: another file (10), swapped back, not written" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"q": 2}' "$w/t.json" "$d" 8 1000),$(cat "$w/t.json"),$(left "$w")" '10,{"q": 1},0'
check "...and a digest without the file's identity is refused outright" "$(ws '{"q": 2}' "$w/t.json" "${d%@*}" 8 1000),$(cat "$w/t.json")" '2,{"q": 1}'
# A read-only file (someone made it so): left as it is, mode and all.
printf '{"ro": 1}\n' > "$w/ro.json"; chmod 444 "$w/ro.json"
check "...a read-only file: nothing written, its mode kept" "$(ws '{"ro": 2}' "$w/ro.json" "$(sum "$w/ro.json")" 9 1000),$(cat "$w/ro.json"),$(stat -c %a "$w/ro.json")" '6,{"ro": 1},444'
chmod 644 "$w/ro.json"; rm "$w/ro.json"
# A pipe where the file was: left alone at once (read, it would hang).
mkdir -p "$dir/fifobin"; printf '#!/bin/sh\necho "mv $*" >> "%s/fifomv"\nexec /usr/bin/mv "$@"\n' "$dir" > "$dir/fifobin/mv"; chmod +x "$dir/fifobin/mv"
mkfifo "$w/fifo.json"; start=$(date +%s%N); : > "$dir/fifomv"
check "...a pipe where the file was: another file (10), left alone at once, never swapped out" \
  "$(PATH="$dir/fifobin:$PATH" ws '{}' "$w/fifo.json" "$d" 2 1000),$(( ($(date +%s%N) - start) / 1000000 < 1500 )),$([ -p "$w/fifo.json" ] && echo pipe),$(wc -l < "$dir/fifomv")" '10,1,pipe,0'
rm "$w/fifo.json"
# The new text reaches the disk before it replaces anything.
mkdir -p "$dir/syncbin"
# (A logging stand-in: a real sync can take seconds on a busy disk, and the
# stop checks below time the steps before the swap.)
printf '#!/bin/sh\necho "sync $*" >> "%s/order"\n' "$dir" > "$dir/syncbin/sync"
printf '#!/bin/sh\necho "mv $*" >> "%s/order"\nexec /usr/bin/mv "$@"\n' "$dir" > "$dir/syncbin/mv"; chmod +x "$dir/syncbin/sync" "$dir/syncbin/mv"
: > "$dir/order"; printf '{"s": 1}\n' > "$w/t.json"
PATH="$dir/syncbin:$PATH" ws '{"s": 2}' "$w/t.json" "$(sum "$w/t.json")" 8 1000 >/dev/null
check "...the new text synced to disk before the swap" "$(cut -d' ' -f1,2 "$dir/order" | head -2 | paste -sd'|')" "sync -d|mv --exchange"
# Stopped by its deadline: before the swap, nothing written and nothing
# left; after it, the stop is ignored until the check and its clean-up are
# done. (Only the polite stop is sent here, so a 3 s stall shows it's
# ignored for as long as the check takes; the real check takes
# milliseconds, and the shell's deadline kills three seconds after its
# stop.)
printf '#!/bin/sh\nn=$(( $(cat "%s/shacount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/shacount"\n[ $n = "$(cat "%s/shaslow")" ] && sleep 3\nexec /usr/bin/sha256sum "$@"\n' "$dir" "$dir" "$dir" > "$dir/syncbin/sha256sum"; chmod +x "$dir/syncbin/sha256sum"
mkdir -p "$w/k"; rm -f "$dir/shacount"; echo 1 > "$dir/shaslow"; printf '{"k": 1}\n' > "$w/k/t.json"; d=$(sum "$w/k/t.json")
code=$(printf '{"k": 2}\n' | PATH="$dir/syncbin:$PATH" timeout -k 4 2 "$repo/src/write-swap" "$w/k/t.json" "$d" 9 1000 >/dev/null; echo $?)
check "...stopped before the swap: nothing written, nothing left beside the file" "$code,$(cat "$w/k/t.json"),$(left "$w/k"),$(kept "$w/k")" '124,{"k": 1},0,0'
rm -f "$dir/shacount"; echo 2 > "$dir/shaslow"
code=$(printf '{"k": 3}\n' | PATH="$dir/syncbin:$PATH" timeout 2 "$repo/src/write-swap" "$w/k/t.json" "$d" 9 1000 >/dev/null; echo $?)
check "...stopped after the swap: the check finishes, the old version kept, nothing stray" "$(cat "$w/k/t.json"),$(left "$w/k"),$(kept "$w/k")" '{"k": 3},0,1'
# The name no longer leading where it did: another file (10), swapped back.
printf '{"A": 1}\n' > "$w/real/a.json"; printf '{"B": 1}\n' > "$w/real/b.json"; ln -sfn real/a.json "$w/link.json"; d=$(sum "$w/link.json")
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\n[ $n = 1 ] && ln -sfn real/b.json "%s/link.json"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
check "...a link re-pointed during the save: another file (10), both files as they were" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"A": 2}' "$w/link.json" "$d" 8 1000),$(cat "$w/real/a.json"),$(cat "$w/real/b.json"),$(readlink "$w/link.json")" '10,{"A": 1},{"B": 1},real/b.json'
# Removed between the identity check and the exchange (the exchange then
# finds nothing): another file (10), not "can't swap here" (8), and the
# temporary file gone.
printf '{"R": 1}\n' > "$w/r.json"; d=$(sum "$w/r.json")
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\n[ $n = 1 ] && /usr/bin/mv "%s/r.json" "%s/r.gone"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" "$dir" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
check "...removed between the check and the exchange: another file (10), nothing left beside it" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"R": 2}' "$w/r.json" "$d" 8 1000),$([ -e "$w/r.json" ] || echo gone),$(left "$w")" '10,gone,0'
# Missing when checked, made by another program just before the link (its
# first save): another file (10), theirs untouched, nothing left.
rm -f "$w/m.json"; dm=$(sum "$w/m.json"); printf '{"theirs": 1}\n' > "$dir/theirs.json"; mkdir -p "$dir/lnbin"
printf '#!/bin/sh\ncp "%s/theirs.json" "%s/m.json"\nexec /usr/bin/ln "$@"\n' "$dir" "$w" > "$dir/lnbin/ln"; chmod +x "$dir/lnbin/ln"
check "...missing when checked, made just before the link: another file (10), theirs untouched, nothing left" \
  "$(PATH="$dir/lnbin:$PATH" ws '{"m": 2}' "$w/m.json" "$dm" 8 1000),$(cat "$w/m.json"),$(left "$w")" '10,{"theirs": 1},0'
rm -f "$w/m.json"
# A dotfile manager adopting the file during the save (stow --adopt: the
# same file moved into its folder, the name linked to it). The file read is
# still the one the link leads to, so only "the name is a link now" tells:
# refused (10), the link stays, the adopted file as it was.
printf '{"P": 1}\n' > "$w/t.json"; d=$(sum "$w/t.json"); rm -f "$w/real/p.json"
printf '#!/bin/sh\nn=$(( $(cat "%s/mvcount" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvcount"\nif [ $n = 1 ]; then /usr/bin/mv "%s/t.json" "%s/real/p.json"; ln -s real/p.json "%s/t.json"; fi\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$w" "$w" "$w" > "$dir/noxbin/mv"; rm -f "$dir/mvcount"
check "...a file a dotfile manager adopts during the save (moved, the name linked to it): another file (10), the link and the file as they were" \
  "$(PATH="$dir/noxbin:$PATH" ws '{"P": 2}' "$w/t.json" "$d" 8 1000),$(readlink "$w/t.json"),$(cat "$w/real/p.json")" '10,real/p.json,{"P": 1}'
rm -f "$w/t.json"
# The compiled shader is the shipped source built by the pinned qsb, byte
# for byte (dev/shader-check; CI runs it too). Skipped where that qsb isn't
# installed (exit 3), and said.
shader=$("$repo/dev/shader-check" check 2>&1); code=$?
if [ $code = 3 ]; then echo "skip - $shader"
else check "the compiled icon tint is tint.frag built by qsb 6.12.1, byte for byte" "$code" "0"; fi

# From the swap on, nothing is deleted (#18670): the only deletions allowed
# are of the temporary file before any swap (the stop trap, and an exchange
# that failed, which swapped nothing).
hits=$(awk '/(^|[^a-z])(rm|unlink|shred)[ (]/ {
    ok = ($0 ~ /^trap .rm -f -- "\$tmp". EXIT$/) || (prev ~ /^if ! mv --exchange -T -- "\$tmp" "\$target"/ && $0 ~ /^  rm -f -- "\$tmp"$/)
    if (!ok) print FILENAME ":" FNR ": " $0 }
  { prev = $0 }' "$repo/src/write-swap")
check "nothing deleted after write-swap's swap (only its own temporary file before one)" "$hits" ""
# Nor by a rename over a name: every move is an exchange or refuses to
# replace (-n), so a kept or conflict version is never renamed over.
over=$(grep -n -E '(^|[^a-z.-])mv ' "$repo/src/write-swap" | grep -v -E '^[0-9]+:\s*#' | grep -v -E 'mv (-n|--exchange) ')
check "...nor by a move over an existing name (every mv is -n or --exchange)" "$over" ""

exit $fail
