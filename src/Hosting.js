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

// Omarchy widgets never hosted, not even typed into transom.json: each copy
// of Agents runs its own usage updates (requests to the AI providers it's
// signed in to), with the providers its own settings switch off. A copy
// here would have Transom's entry for settings, not the choices made on
// the top bar's, and would ask every provider.
var NOT_HOSTED = ["omarchy.agents"]

// Whether an id in transom.json may be loaded as a hosted widget: only
// Omarchy's own (metadata.firstParty), typed in or picked from the menu.
// Another plugin's widget would get Transom's scoped shell, and through it
// Transom's own service (Omarchy's serviceFor answers a plugin for its own
// id): its settings and its Hyprland actions. Never Transom's own either:
// on its own bar it would hide with the taskbar it's the way back to.
function canHost(id, widgets) {
  var key = String(id || "")
  if (key === OWN_ID || !widgets || NOT_HOSTED.indexOf(key) >= 0) return false
  if (!Object.prototype.hasOwnProperty.call(widgets, key) || !widgets[key]) return false
  var meta = widgets[key].metadata
  return !!meta && meta.firstParty === true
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
    var meta = widgets[id].metadata
    out.push({ id: id, name: String(meta.displayName || id) })
  }
  out.sort(function(a, b) { return a.name.localeCompare(b.name) })
  return out
}

// Where Omarchy's own bar has a widget (layout: shell.json's bar.layout):
// "bar" when it's on show there, "drawer" when its one copy is in the tray's
// drawer (the "tray" section, hidden until hovered), "" when it's nowhere.
// Two copies count as "bar": Omarchy takes the first it finds off, so
// Transom may ask for that only while the drawer has the only one.
function topBarPlace(layout, id) {
  var key = String(id || "")
  var drawer = 0
  var others = 0
  if (!layout || typeof layout !== "object" || key === "") return ""
  for (var section in layout) {
    if (!Object.prototype.hasOwnProperty.call(layout, section)) continue
    var entries = layout[section]
    if (!entries || typeof entries === "string" || typeof entries.length !== "number") continue
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      if (String(typeof entry === "string" ? entry : (entry && entry.id) || "") !== key) continue
      if (section === "tray") drawer++
      else others++
    }
  }
  if (others > 0 || drawer > 1) return "bar"
  return drawer === 1 ? "drawer" : ""
}

// Whether a widget can't show here until Omarchy's own bar has it too.
// Omarchy 4.6 builds a widget only while it's in its own bar's layout;
// elsewhere its catalogue entry has no component, so there's nothing to
// load here. (4.5 builds every one.) One that's in the layout with no
// component yet is still being built: nothing to ask for.
function needsDrawer(id, widgets, layout) {
  return canHost(id, widgets) && !widgets[String(id)].component && topBarPlace(layout, id) === ""
}

// The key Transom sets, with Omarchy's own setBarWidget, on an entry it put
// in the top bar's drawer: the proof that it's Transom's to take out again.
// An entry without it is the user's, however it got there (by hand, or a
// shell.json from another machine).
var MARK = "placedBy"

// Whether the top bar's drawer has the only copy of a widget, and it's one
// Transom put there (it carries the mark).
function placedHere(layout, id) {
  if (topBarPlace(layout, id) !== "drawer") return false
  var entries = layout.tray
  for (var i = 0; i < entries.length; i++) {
    var entry = entries[i]
    if (entry && typeof entry === "object" && entry.id === String(id)) return entry[MARK] === OWN_ID
  }
  return false
}

// What a row of the bar menu's "Omarchy widgets" page adds to the name.
// here: ticked (on this bar). needs: needsDrawer. notAdded: Omarchy was
// asked, and didn't add it. place: topBarPlace.
function rowNote(here, needs, notAdded, place) {
  if (needs && here) return notAdded ? "blank, not added" : "blank, click to fix"
  if (needs) return "adds to the drawer"
  if (place === "drawer") return "top bar's drawer"
  return place === "bar" ? "top bar" : ""
}

// A list of ids with id in it, once, or without it.
function withId(list, id, on) {
  var out = (list || []).filter(function(other) { return other !== id })
  if (on) out.push(id)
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
  module.exports = { OWN_ID: OWN_ID, NEEDS_BAR_SERVICES: NEEDS_BAR_SERVICES, NOT_HOSTED: NOT_HOSTED, MARK: MARK, placedHere: placedHere, canHost: canHost, menuList: menuList, argvPayload: argvPayload,
    topBarPlace: topBarPlace, needsDrawer: needsDrawer, rowNote: rowNote, withId: withId }
}
