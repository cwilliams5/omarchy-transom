// Quick launch: app buttons on the bar, Windows-style. A click always opens
// a new window. Pure logic for widgets/QuickLaunch.qml and the taskbar
// buttons' "Pin to quick launch"; tests in tests/run.js.

// Names that stand for Omarchy's own launchers rather than an app.
var SPECIALS = {
  terminal: { name: "Terminal", command: ["omarchy-launch-terminal"] },
  agent: { name: "Agent", command: ["omarchy-agent", "--pick"] },
  browser: { name: "Browser", command: ["omarchy-launch-browser"] }
}

function trimmed(value) {
  return typeof value === "string" ? value.trim() : ""
}

// The same list as Settings.toList, kept here so this file stands alone.
function toList(value) {
  if (!value || typeof value === "string") return null
  if (Array.isArray(value)) return value
  if (typeof value.length !== "number") return null
  var out = []
  for (var i = 0; i < value.length; i++) out.push(value[i])
  return out
}

// Whether an element of the apps setting is one of the forms that ran what
// the file says: { "command": ... } (through a shell) or { "app": ...,
// "args": [...] } (a terminal app with ["-e", "sh", "-c", ...] runs
// anything). Transom runs neither: a settings file is often
// synced between computers, and a command in it would run on another one
// without asking. Such an element stays in the file, untouched, and gets
// no button (Service's notice names it).
function runsCommand(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return false
  return trimmed(value.command) !== "" || (toList(value.args) || []).length > 0
}

// A theme icon name: letters, digits and . _ + - (IconSource.themeName's
// rule, kept here so this file stands alone). An icon the settings file
// names is only ever one: a path or a URL there would let a file synced
// from elsewhere point the shell's image decoder at any file, or make
// Quickshell read a folder on the main thread (image://icon/x?path=).
function themeName(value) {
  var text = trimmed(value)
  return /^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(text) ? text : ""
}

// One element of the apps setting, made uniform:
//   "google-chrome"                    an app, by desktop entry id or name
//   "terminal" | "agent" | "browser"   Omarchy's launchers (SPECIALS)
//   { "app": "google-chrome", "name": "...", "icon": "..." }   its own name or
//                                                     icon (a theme name)
// Returns { at, app, special, name, icon }, at being its index in the
// setting, or null when it isn't an app (runsCommand: no button).
function normalizeItem(value, index) {
  var item = { at: index, app: "", special: "", name: "", icon: "" }
  if (typeof value === "string") {
    item.app = value.trim()
  } else if (value && typeof value === "object" && !Array.isArray(value)) {
    // undefined, not null: skipped without a parse problem (logged on every
    // read otherwise); Service's notice says it once.
    if (runsCommand(value)) return undefined
    item.app = trimmed(value.app)
    item.name = trimmed(value.name)
    item.icon = themeName(value.icon)
  } else {
    return null
  }
  if (!item.app) return null
  var lower = item.app.toLowerCase()
  if (Object.prototype.hasOwnProperty.call(SPECIALS, lower)) item.special = lower
  return item
}

// The elements runsCommand skips, as labels for the notice: each one's own
// name, else its app, else "a command" (never the command itself).
function skipped(apps) {
  var list = toList(apps) || []
  var out = []
  for (var i = 0; i < list.length; i++) {
    if (!runsCommand(list[i])) continue
    var label = trimmed(list[i].name) || trimmed(list[i].app) || "a command"
    out.push(label.length > 40 ? label.slice(0, 39) + "…" : label)
  }
  return out
}

// Every quick launch setting, for Settings.parse. The README explains each.
var SETTINGS = {
  apps: { default: [], item: normalizeItem },       // the buttons, in order
  iconSize: { default: 16, min: 8, max: 32 },       // px, like the tray's
  tooltip: { default: true },                       // the app's name on hover
  tooltipDelay: { default: 600, min: 0, max: 5000 },
  reorder: { default: true }                        // drag to reorder
}

// A desktop entry id as written anywhere: case and ".desktop" don't matter.
function appKey(id) {
  return String(id || "").trim().toLowerCase().replace(/\.desktop$/, "")
}

// Whether an element of the apps setting launches the app with this id.
function launches(value, id) {
  var key = appKey(id)
  if (!key) return false
  if (typeof value === "string") return appKey(value) === key
  return !!value && typeof value === "object" && !runsCommand(value) && appKey(value.app) === key
}

function isPinned(apps, id) {
  var list = toList(apps) || []
  for (var i = 0; i < list.length; i++) if (launches(list[i], id)) return true
  return false
}

// The apps setting with the app added at the end (unless it's there).
function appsAfterPin(apps, id) {
  var list = (toList(apps) || []).slice()
  if (!appKey(id) || isPinned(list, id)) return list
  // As written, minus ".desktop": desktop entry ids are case-sensitive.
  list.push(String(id).trim().replace(/\.desktop$/i, ""))
  return list
}

// The apps setting without any element that launches the app.
function appsAfterUnpin(apps, id) {
  return (toList(apps) || []).filter(function(value) { return !launches(value, id) })
}

// The apps setting without the element removed: the one equal to item
// (what was at index at when it was clicked) nearest at. The list is the
// file's as read when the change is saved, which a hand edit may have
// changed since: another element now at that index stays, and an item
// already gone changes nothing.
function appsAfterRemove(apps, at, item) {
  var list = (toList(apps) || []).slice()
  var key = JSON.stringify(item)
  var found = -1
  for (var i = 0; i < list.length; i++) {
    if (JSON.stringify(list[i]) === key && (found < 0 || Math.abs(i - at) < Math.abs(found - at))) found = i
  }
  if (found >= 0) list.splice(found, 1)
  return list
}

// Whether two apps settings hold the same elements in the same order.
function sameApps(a, b) {
  return JSON.stringify(toList(a) || []) === JSON.stringify(toList(b) || [])
}

// The apps setting after the shown buttons were dragged into a new order.
// shownAt: the shown buttons' indexes in the setting, in their old order;
// newAt: the same indexes in the new order. Elements that aren't shown
// (ones the bar skipped as invalid) keep their places. Indexes only mean
// something in the list the drag was made on (madeOn): the setting
// unchanged (apps as given) when the file holds another list by now.
function appsAfterReorder(apps, shownAt, newAt, madeOn) {
  if (!sameApps(apps, madeOn)) return apps
  var list = toList(apps) || []
  var out = list.slice()
  var slots = shownAt.slice().sort(function(a, b) { return a - b })
  for (var i = 0; i < slots.length; i++) out[slots[i]] = list[newAt[i]]
  return out
}

// What a helper printed for a desktop entry id (xdg-terminal-exec
// --print-id, omarchy-cmd-default-browser): the id without ".desktop", or ""
// for an answer over 4 KB (the helper's output is cut at 4097 bytes, so a
// longer one was cut: no answer) or one that isn't a single id.
var HELPER_CAP = 4096
function helperId(text) {
  var value = String(text || "")
  if (value.length > HELPER_CAP) return ""
  value = value.trim().replace(/\.desktop$/, "")
  return /^[^\s\/]+$/.test(value) ? value : ""
}

// A desktop entry's command line (an action's: "New window") without its
// field codes (%U, %f...).
function commandWith(command) {
  return (toList(command) || []).filter(function(word) { return !/^%[a-zA-Z]$/.test(String(word)) })
}

// A button's pictures, best first: its own icon, then the agent's logos
// (Omarchy's own files, by a checked id), its launcher's icon, its app
// name as a theme icon, a generic one. Everything from the settings file
// is a theme name only: an app given as a path or a URL there would point
// the shell's image decoder at a file the synced file chose (or make
// Quickshell read a folder on the main thread: image://icon/x?path=).
// item: normalizeItem's; entryIcon: the launcher's Icon=; agentIcons:
// Service.agentIcons().
function icons(item, entryIcon, agentIcons) {
  var out = []
  if (item.icon) out.push(item.icon)
  if (item.special === "agent") out = out.concat(agentIcons || [])
  if (entryIcon) out.push(String(entryIcon))
  var name = item.special ? "" : themeName(item.app)
  if (name) out.push(name, name.toLowerCase())
  out.push(item.special === "terminal" || item.special === "agent" ? "utilities-terminal" : "application-x-executable")
  return out
}

// Omarchy's default agent id, from its file (~/.config/omarchy/defaults/
// agent), or "" when it isn't one: it becomes part of a logo's path, so
// nothing like "../" may pass.
function agentIdFrom(text) {
  var id = String(text || "").trim()
  return /^[a-z0-9][a-z0-9_-]*$/.test(id) ? id : ""
}

// The agent's name for the tooltip: Omarchy's default agent id, as a name.
function agentName(id) {
  var names = { claude: "Claude Code", codex: "Codex", opencode: "OpenCode", copilot: "GitHub Copilot", "cursor-agent": "Cursor CLI", agy: "Antigravity" }
  var key = String(id || "").trim()
  if (!key) return "Agent"
  if (Object.prototype.hasOwnProperty.call(names, key)) return names[key]
  return key.charAt(0).toUpperCase() + key.slice(1)
}

if (typeof module !== "undefined") {
  module.exports = {
    SPECIALS: SPECIALS, SETTINGS: SETTINGS, normalizeItem: normalizeItem, appKey: appKey, launches: launches,
    isPinned: isPinned, appsAfterPin: appsAfterPin, appsAfterUnpin: appsAfterUnpin, appsAfterRemove: appsAfterRemove,
    appsAfterReorder: appsAfterReorder, sameApps: sameApps, commandWith: commandWith, agentName: agentName, helperId: helperId,
    runsCommand: runsCommand, skipped: skipped, themeName: themeName, agentIdFrom: agentIdFrom, icons: icons
  }
}
