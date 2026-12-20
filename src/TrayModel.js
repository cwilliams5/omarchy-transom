// The tray's logic that doesn't need Quickshell, so node can test it
// (tests/run.js): its settings spec, matching tray icons to names, and which
// icons sit on the bar versus in the overflow.
//
// A tray icon here is { key, id, title, tooltipTitle }: what an app
// publishes over the StatusNotifierItem protocol (Linux's notification area),
// plus a key the widget uses to find the real item again.

// Every tray setting, for Settings.parse. The README explains each one.
var SETTINGS = {
  overflow: { default: true },                   // extra icons go in a "^" flyout
  maxIcons: { default: 6, min: 0, max: 50 },     // icons on the bar before the overflow
  pinned: { default: [] },                       // names never put in the overflow
  order: { default: [] },                        // names in the order they sit (set by dragging)
  reorder: { default: true },                    // drag icons on the bar to reorder them
  hidden: { default: [] },                       // names never shown
  tooltip: { default: true },                    // the app's name on hover
  tooltipDelay: { default: 600, min: 0, max: 5000 },
  iconSize: { default: 16, min: 8, max: 32 },   // px; Omarchy's widgets and tray use 12
  replaceLeftClick: { default: true, safe: false }, // step in when an app ignores a left click
  replaceLeftClickWaitMs: { default: 300, min: 0, max: 5000 }, // how long the app gets first
  nativeClick: { default: [] },                  // names whose left click is only ever the app's
  restoreTo: { default: "origin", choices: ["origin", "current"] } // a minimized window comes back where it was, or here
}

function text(value) {
  return String(value || "").toLowerCase()
}

// Whether a name from pinned/hidden matches an icon: case-insensitive, any
// part of its id, title or tooltip title. Apps name their icons loosely
// (Chrome's is chrome_status_icon_1, and the number can change between
// launches), so "chrome" is the reliable way to say it. Omarchy's tray
// matches the same way.
function matches(icon, name) {
  var wanted = text(name).trim()
  if (!icon || !wanted) return false
  return text(icon.id).indexOf(wanted) >= 0
    || text(icon.title).indexOf(wanted) >= 0
    || text(icon.tooltipTitle).indexOf(wanted) >= 0
}

// A short name to use in pinned/hidden for an icon: its id without
// Electron/Chrome's "_status_icon_<n>" or a trailing number, else its title.
function nameFor(icon) {
  var id = text(icon && icon.id).replace(/[_-]?status[_-]?icon([_-]?\d+)?$/, "").replace(/[_-]\d+$/, "")
  return id || text(icon && (icon.title || icon.tooltipTitle))
}

// Apps whose tray icon an Omarchy bar widget already stands in for: with the
// widget on either bar, the icon would show the same thing twice. LocalSend's
// icon is always left out; its menu is the whole app. (Same list as Omarchy's
// own tray, shell/plugins/bar/widgets/TrayModel.js.)
var WIDGETS_FOR_ICONS = [
  { widget: "omarchy.dropbox", icon: "dropbox" },
  { widget: "superwhisper.panel", icon: "superwhisper" }
]

// Whether any section of any of the layouts lists the widget id.
function layoutsHave(layouts, id) {
  for (var l = 0; l < (layouts || []).length; l++) {
    var layout = layouts[l]
    if (!layout || typeof layout !== "object") continue
    for (var section in layout) {
      var entries = layout[section]
      if (!entries || typeof entries === "string" || typeof entries.length !== "number") continue
      for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        var entryId = typeof entry === "string" ? entry : (entry && entry.id)
        if (entryId === id) return true
      }
    }
  }
  return false
}

function standsInFor(icon, layouts) {
  if (matches(icon, "localsend")) return true
  for (var i = 0; i < WIDGETS_FOR_ICONS.length; i++) {
    var pair = WIDGETS_FOR_ICONS[i]
    if (matches(icon, pair.icon) && layoutsHave(layouts, pair.widget)) return true
  }
  return false
}

// Whether any name in the list matches the icon.
function listed(icon, names) {
  return (names || []).some(function(name) { return matches(icon, name) })
}

// The index of the first name in the list that matches the icon, or -1.
function rankIn(icon, names) {
  var list = names || []
  for (var i = 0; i < list.length; i++) if (matches(icon, list[i])) return i
  return -1
}

// Icons in the order they sit: those in settings.order by their place
// there; then, for icons the order doesn't know yet, pinned ones (in pinned
// order) and finally the rest in the order apps registered them. So new
// apps join at the end until dragged somewhere.
function sorted(icons, settings) {
  var keyed = (icons || []).map(function(icon, arrival) {
    var rank = rankIn(icon, settings.order)
    var pin = rankIn(icon, settings.pinned)
    return { icon: icon, sort: rank >= 0 ? [0, rank] : pin >= 0 ? [1, pin] : [2, arrival] }
  })
  keyed.sort(function(a, b) { return a.sort[0] - b.sort[0] || a.sort[1] - b.sort[1] })
  return keyed.map(function(entry) { return entry.icon })
}

// Splits icons (in the order apps registered them) into those on the bar and
// those in the overflow, each in the order they sit (sorted). Pinned icons
// always sit on the bar, even past maxIcons. Unpinned ones fill what's left
// of maxIcons in order; the rest go in the overflow, so the unpinned icons
// last in the order are the first to overflow. With overflow off, every
// icon is on the bar. Hidden icons, and those a bar widget stands in for,
// are left out. layouts are the top bar's and this bar's, for standsInFor.
// Returns { bar: [keys], overflow: [keys], left_out: [keys] }.
function arrange(icons, settings, layouts) {
  var leftOut = []
  var visible = []
  for (var i = 0; i < (icons || []).length; i++) {
    var icon = icons[i]
    if (listed(icon, settings.hidden) || standsInFor(icon, layouts)) leftOut.push(icon.key)
    else visible.push(icon)
  }
  var inOrder = sorted(visible, settings)
  if (!settings.overflow) return { bar: inOrder.map(function(icon) { return icon.key }), overflow: [], left_out: leftOut }
  var pinnedCount = visible.filter(function(icon) { return listed(icon, settings.pinned) }).length
  var room = Math.max(0, settings.maxIcons - pinnedCount)
  var bar = []
  var overflow = []
  for (var j = 0; j < inOrder.length; j++) {
    if (listed(inOrder[j], settings.pinned)) bar.push(inOrder[j].key)
    else if (room > 0) { bar.push(inOrder[j].key); room-- }
    else overflow.push(inOrder[j].key)
  }
  return { bar: bar, overflow: overflow, left_out: leftOut }
}

// The pinned list after the user pins (on) or unpins an icon from its
// menu. Which one is decided at the click, from what the menu offered: the
// list may be the file's as read since (Settings.listEdit), and a toggle
// there could undo the click and drop a name added by hand.
function withPin(icon, pinned, on) {
  var list = pinned || []
  if (!on) return list.filter(function(name) { return !matches(icon, name) })
  if (listed(icon, list)) return list
  var name = nameFor(icon)
  return name ? list.concat([name]) : list
}

// The order list after icons on the bar are dragged into a new order.
// barBefore and barAfter are the bar's icons before and after the drag. Only
// the order changes; pinning is separate. Uses Reorder.placeWithin's rule:
// names the order already has for apps not on the bar keep their places.
function orderAfterDrag(order, barBefore, barAfter, placeWithin) {
  var before = uniqueNames(barBefore)
  var after = uniqueNames(barAfter)
  if (before.length !== after.length) return (order || []).slice()
  return placeWithin(order || [], before, after)
}

function uniqueNames(icons) {
  var names = []
  for (var i = 0; i < (icons || []).length; i++) {
    var name = nameFor(icons[i])
    if (name && names.indexOf(name) < 0) names.push(name)
  }
  return names
}

// ------------------------------------------------------------ left click

// Whether a left click goes only to the app: the replacing is off, or the
// app is in nativeClick.
function clickIsNative(icon, settings) {
  return !settings.replaceLeftClick || listed(icon, settings.nativeClick)
}

// ----------------------------------------- whose windows (the left click)
//
// A tray icon carries no process id, so the left click's step-in finds the
// app through its launcher: the icon's names, then its desktop entry, then
// the window class that entry names (StartupWMClass) or its id. Quickshell's
// own lookup (DesktopEntries.heuristicLookup) matches ids only, so "chrome"
// and "Google Chrome" never found google-chrome.desktop, nor "Claude"
// com.anthropic.Claude (checked on a real machine).

// The names an icon goes by, most telling first.
function iconNames(icon) {
  var out = []
  ;[nameFor(icon), icon && icon.tooltipTitle, icon && icon.title, icon && icon.id].forEach(function(name) {
    var value = String(name || "").trim()
    if (value && out.indexOf(value) < 0) out.push(value)
  })
  return out
}

function lowered(value) { return String(value || "").trim().toLowerCase() }
function lastPart(id) { var parts = String(id || "").split("."); return parts[parts.length - 1] }

// The desktop entry for those names: for each name in turn, an entry whose
// id, window class, display name or the last part of its id
// (com.anthropic.Claude) is that name, ignoring case. Entries hidden from
// menus don't count, and a web app's launcher only when no other entry
// matches: Omarchy ships web apps under the names of native apps
// (Discord.desktop opens discord.com in Chromium), and a native app's tray
// icon must never start the web app beside it. entries: Quickshell's
// DesktopEntry objects, or plain { id, name, startupClass, execString,
// noDisplay }.
var ENTRY_KEYS = [
  function(entry) { return entry.id },
  function(entry) { return entry.startupClass },
  function(entry) { return entry.name },
  function(entry) { return lastPart(entry.id) }
]
function findEntry(names, entries) {
  var apps = []
  var webApps = []
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    var entry = list[i]
    if (!entry || entry.noDisplay) continue
    ;(isWebAppEntry(entry) ? webApps : apps).push(entry)
  }
  return matchEntry(names, apps) || matchEntry(names, webApps)
}

function matchEntry(names, entries) {
  for (var n = 0; n < (names || []).length; n++) {
    var want = lowered(names[n])
    if (!want) continue
    for (var k = 0; k < ENTRY_KEYS.length; k++) {
      for (var i = 0; i < entries.length; i++) {
        if (lowered(ENTRY_KEYS[k](entries[i])) === want) return entries[i]
      }
    }
  }
  return null
}

// A launcher that opens a site as an app: its windows get a Chromium
// web-app class (an Omarchy web app's chrome-<site>__…, or crx_<id> for one
// Chrome installed), or it runs Omarchy's web-app launcher or one of its
// handlers (HEY, Zoom), or Chromium with --app= or --app-id=.
function isWebAppEntry(entry) {
  var startupClass = String(entry.startupClass || "")
  return WEB_APP.test(startupClass) || /^crx_/i.test(startupClass)
    || /(^|\/)omarchy-(launch-webapp|webapp-handler-)|--app(-id)?=/.test(String(entry.execString || ""))
}

// The window classes (app ids) that are the icon's app, lower-cased: the
// entry's StartupWMClass, its id and its id's last part; with no entry, the
// icon's own names. Exact classes only: "contains the name" would let
// Steam's icon find a game (steam_app_…) rather than Steam.
function appClasses(entry, names) {
  var out = []
  var add = function(value) { var v = lowered(value); if (v && out.indexOf(v) < 0) out.push(v) }
  if (entry) {
    add(entry.startupClass)
    add(entry.id)
    add(lastPart(entry.id))
  } else {
    ;(names || []).forEach(add)
  }
  return out
}

// A Chromium web app's window class (chrome-discord.com__…-Default).
// Chrome's own icon never finds those windows anyway: its launcher names the
// class google-chrome, and classes match exactly.
var WEB_APP = /^(chrome|chromium|brave|msedge|vivaldi)-.*__/i

// The app's view for the step-in, from the windows Hyprland has: those of
// its classes, exactly (on a regular workspace, or minimized), the one a
// click should bring forward (the most recently used), whether that one is
// minimized and from where, and which of them has focus.
// windows: [{ address, appId, focusHistoryID, workspaceName, minimizedFrom,
// mapped, hidden }]; active: the focused window's address.
function appView(classes, windows, active) {
  var mine = (windows || []).filter(function(window) {
    if (!window || !window.address || window.mapped === false || window.hidden === true) return false
    var workspace = String(window.workspaceName || "")
    if (workspace.indexOf("special:") === 0 && workspace !== "special:minimized") return false
    return (classes || []).indexOf(String(window.appId || "").toLowerCase()) >= 0
  })
  mine.sort(function(a, b) { return (Number(a.focusHistoryID) || 0) - (Number(b.focusHistoryID) || 0) })
  var first = mine[0] || null
  var focused = mine.filter(function(window) { return window.address === active })
  return {
    window: first ? first.address : null,
    minimized: !!first && first.workspaceName === "special:minimized",
    minimizedFrom: first && first.minimizedFrom !== undefined ? first.minimizedFrom : null,
    windows: mine.map(function(window) { return window.address }),
    focused: focused.length > 0 ? focused[0].address : null
  }
}

// What to do after the app had its chance at a left click. before and after
// are the app's view (appView: its windows, the focused one) taken just
// before the click and replaceLeftClickWaitMs after it. If anything
// changed, the app handled the click. If nothing did, step in, Windows-style:
// bring its window forward, else start it, else open its menu.
// Returns "app", "focus", "restore", "launch", "menu" or "nothing".
// With a view missing, the app's own click stands.
function afterClick(before, after, options) {
  if (!before || !after) return "app"
  if (snapshot(before) !== snapshot(after)) return "app"
  var now = after || {}
  if (now.window) return now.minimized ? "restore" : "focus"
  if (options && options.hasLauncher) return "launch"
  if (options && options.hasMenu) return "menu"
  return "nothing"
}

// An app's menu is the app's to fill (over D-Bus): at most MENU_ROWS
// entries of one level are drawn (each is a row and an icon lookup on the
// shell's main thread), and at most MENU_DEPTH levels can be entered, so a
// huge or endless menu can't stall the shell. menuRows(values) gives the
// entries drawn, and how many more the app sent.
var MENU_ROWS = 200
var MENU_DEPTH = 8
function menuRows(values) {
  var count = values && typeof values !== "string" && typeof values.length === "number" ? values.length : 0
  var rows = []
  for (var i = 0; i < count && i < MENU_ROWS; i++) rows.push(values[i])
  return { rows: rows, more: count - rows.length }
}

function snapshot(view) {
  var v = view || {}
  return JSON.stringify({ windows: (v.windows || []).slice().sort(), focused: v.focused || null })
}

if (typeof module !== "undefined") {
  module.exports = {
    SETTINGS: SETTINGS,
    matches: matches,
    listed: listed,
    sorted: sorted,
    withPin: withPin,
    orderAfterDrag: orderAfterDrag,
    clickIsNative: clickIsNative,
    afterClick: afterClick,
    iconNames: iconNames,
    findEntry: findEntry,
    appClasses: appClasses,
    appView: appView,
    nameFor: nameFor,
    layoutsHave: layoutsHave,
    standsInFor: standsInFor,
    arrange: arrange,
    MENU_ROWS: MENU_ROWS,
    MENU_DEPTH: MENU_DEPTH,
    menuRows: menuRows
  }
}
