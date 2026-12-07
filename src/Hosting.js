// Which of Omarchy's bar widgets the bottom bar can host (tests/run.js).
//
// widgets is the catalogue Omarchy hands a service (barWidgetRegistry
// .widgets): id -> { component, metadata }, metadata.firstParty true for
// Omarchy's own.

var OWN_ID = "io.github.cwilliams5.transom"

// Omarchy widgets that read Omarchy's own services (firstPartyServiceFor),
// which Omarchy gives only to plugins of kind "bar": on Transom's bar media
// never appears and most indicators never light. Not
// offered in the menu; typed into transom.json they still load.
var NEEDS_BAR_SERVICES = ["omarchy.media", "omarchy.indicators"]

// Whether an id in transom.json may be loaded as a hosted widget. Never
// Transom's own: on its own bar it would hide with the taskbar it's the
// way back to.
function canHost(id, widgets) {
  var key = String(id || "")
  if (key === OWN_ID || !widgets) return false
  return Object.prototype.hasOwnProperty.call(widgets, key) && !!widgets[key]
}

// What the bar menu's "Omarchy widgets" page offers, as [{ id, name }]
// sorted by name: Omarchy's own widgets only. Another plugin's widget gets
// no service of its own on a bar that isn't Omarchy's, and
// Omarchy's tray is replaced here by Transom's.
function menuList(widgets) {
  var out = []
  if (!widgets) return out
  for (var id in widgets) {
    if (!Object.prototype.hasOwnProperty.call(widgets, id) || id === "omarchy.tray" || !canHost(id, widgets)) continue
    if (NEEDS_BAR_SERVICES.indexOf(id) >= 0) continue
    var meta = (widgets[id] && widgets[id].metadata) || {}
    if (meta.firstParty !== true) continue
    out.push({ id: id, name: String(meta.displayName || id) })
  }
  out.sort(function(a, b) { return a.name.localeCompare(b.name) })
  return out
}

// The payload a hosted widget's summon or toggle may carry on the command
// line. Omarchy's own bar summons in-process; Transom can't (a service may
// summon only its own panels), so it runs omarchy-shell, whose arguments
// any account on the machine can read (/proc/<pid>/cmdline). Only payloads
// known to be display data pass (an OSD's icon and value, a menu's name);
// every other one is sent as {}. The network panel's Wi-Fi QR card and
// speed test get the network's name in theirs, and both find it themselves
// with none (Omarchy's network panel says so), and a panel added later
// can't put anything private on a command line either.
var DISPLAY_PAYLOADS = { "omarchy.osd": true, "omarchy.menu": true }
function argvPayload(id, payloadJson) {
  if (!Object.prototype.hasOwnProperty.call(DISPLAY_PAYLOADS, String(id || ""))) return "{}"
  return String(payloadJson || "{}")
}

if (typeof module !== "undefined") {
  module.exports = { OWN_ID: OWN_ID, NEEDS_BAR_SERVICES: NEEDS_BAR_SERVICES, canHost: canHost, menuList: menuList, argvPayload: argvPayload }
}
