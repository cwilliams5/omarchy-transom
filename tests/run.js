// Tests for the plugin's pure logic (every .js file). Run: node tests/run.js
// The QML (widget, service) is tested by tests/widget.test.sh.
const assert = require("assert")
const path = require("path")
const M = require(path.join(__dirname, "..", "src", "TasksModel.js"))
const S = require(path.join(__dirname, "..", "src", "Settings.js"))
const T = require(path.join(__dirname, "..", "src", "TrayModel.js"))
const R = require(path.join(__dirname, "..", "src", "Reorder.js"))
const Q = require(path.join(__dirname, "..", "src", "QuickLaunchModel.js"))
const I = require(path.join(__dirname, "..", "src", "IconSource.js"))
const W = require(path.join(__dirname, "..", "src", "TopBarWidget.js"))
const IS = require(path.join(__dirname, "..", "src", "IconStyle.js"))
const H = require(path.join(__dirname, "..", "src", "Hosting.js"))
const D = require(path.join(__dirname, "..", "src", "Defaults.js"))
const L = require(path.join(__dirname, "..", "src", "Look.js"))

let failures = 0
function test(name, fn) {
  try {
    fn()
    console.log("ok   " + name)
  } catch (error) {
    failures++
    console.log("FAIL " + name + "\n     " + error.message)
  }
}

const win = (extra) => Object.assign({
  address: "0xabc", workspaceId: 1, workspaceName: "1", tags: [], hasParent: false
}, extra)
const view = (extra) => Object.assign({
  mode: "workspace", workspaceId: 1, monitorWorkspaces: [1, 2], knownWorkspaces: [1, 2, 3], showMinimized: true
}, extra)
const minimizedFrom = (id) => win({ workspaceId: -97, workspaceName: "special:minimized", tags: ["omarchy-minimized-from-" + id] })

// ------------------------------------------------------------- settings

test("settings default to the documented values", () => {
  const { settings, problems } = S.parse({ id: "tasks" }, M.SETTINGS)
  assert.deepStrictEqual(settings, S.defaults(M.SETTINGS))
  assert.strictEqual(settings.align, "center")
  assert.strictEqual(settings.buttonWidth, 180)
  assert.deepStrictEqual(problems, [])
})

test("valid settings override the defaults", () => {
  const { settings } = S.parse({ id: "tasks", align: "left", tooltip: false, buttonWidth: 150, windows: "all" }, M.SETTINGS)
  assert.strictEqual(settings.align, "left")
  assert.strictEqual(settings.tooltip, false)
  assert.strictEqual(settings.buttonWidth, 150)
  assert.strictEqual(settings.windows, "all")
})

test("a typo in a setting that acts on windows or apps never leaves it on (its safe value, not its default)", () => {
  const tasks = S.parse({ middleClick: "Nothing" }, M.SETTINGS)
  assert.strictEqual(tasks.settings.middleClick, "nothing")
  assert.strictEqual(tasks.problems.length, 1, "and it's still reported")
  assert.strictEqual(S.parse({}, M.SETTINGS).settings.middleClick, "close", "left out, it's the default")
  assert.strictEqual(S.parse({ replaceLeftClick: "false" }, T.SETTINGS).settings.replaceLeftClick, false)
  assert.strictEqual(S.parse({ replaceLeftClick: true }, T.SETTINGS).settings.replaceLeftClick, true)
})

test("invalid settings are ignored and reported", () => {
  const { settings, problems } = S.parse({ id: "tasks", align: "right", tooltip: "yes", buttonWidth: "wide", colour: 1 }, M.SETTINGS)
  assert.strictEqual(settings.align, "center")
  assert.strictEqual(settings.tooltip, true)
  assert.strictEqual(settings.buttonWidth, 180)
  assert.strictEqual(problems.length, 4)
})

test("numbers are clamped to a sane range", () => {
  const { settings } = S.parse({ buttonWidth: 5, workspaces: 40, tooltipDelay: -3 }, M.SETTINGS)
  assert.strictEqual(settings.buttonWidth, 40)
  assert.strictEqual(settings.workspaces, 10)
  assert.strictEqual(settings.tooltipDelay, 0)
})

test("list settings take names, from an array or a Qt sequence", () => {
  assert.deepStrictEqual(S.parse({ pinned: [" steam ", "discord"] }, T.SETTINGS).settings.pinned, ["steam", "discord"])
  assert.deepStrictEqual(S.parse({ pinned: { length: 1, 0: "steam" } }, T.SETTINGS).settings.pinned, ["steam"])
  const bad = S.parse({ pinned: "steam", hidden: ["ok", 3, ""] }, T.SETTINGS)
  assert.deepStrictEqual(bad.settings.pinned, [])
  assert.deepStrictEqual(bad.settings.hidden, ["ok"])
  assert.strictEqual(bad.problems.length, 2)
})

test("defaults are copies, not shared lists", () => {
  const a = S.parse({}, T.SETTINGS).settings
  a.pinned.push("x")
  assert.deepStrictEqual(S.parse({}, T.SETTINGS).settings.pinned, [])
})

// ----------------------------------------------------------------- tray

const icon = (key, id, title, tooltipTitle) => ({ key, id, title: title || "", tooltipTitle: tooltipTitle || "" })
const trayIcons = [
  icon(0, "chrome_status_icon_1"),
  icon(1, "superwhisper", "Superwhisper"),
  icon(2, "Notion_status_icon_6"),
  icon(3, "steam", "Steam"),
  icon(4, "discord", "", "Discord")
]
const traySettings = (extra) => Object.assign(S.parse({}, T.SETTINGS).settings, extra)

test("tray names match any part of id, title or tooltip, any case", () => {
  assert.ok(T.matches(trayIcons[0], "Chrome"))
  assert.ok(T.matches(trayIcons[4], "discord"))
  assert.ok(T.matches(trayIcons[1], "whisper"))
  assert.ok(!T.matches(trayIcons[3], "chrome"))
  assert.ok(!T.matches(trayIcons[3], "  "))
})

test("nameFor gives the short name to put in pinned/hidden", () => {
  assert.strictEqual(T.nameFor(trayIcons[0]), "chrome")
  assert.strictEqual(T.nameFor(trayIcons[2]), "notion")
  assert.strictEqual(T.nameFor(icon(9, "nm-applet")), "nm-applet")
  assert.strictEqual(T.nameFor(icon(9, "", "Some App")), "some app")
})

test("an icon a top-bar widget stands in for is left out", () => {
  const topBar = { right: [{ id: "superwhisper.panel" }] }
  assert.ok(T.standsInFor(trayIcons[1], [topBar, {}]))
  assert.ok(!T.standsInFor(trayIcons[1], [{ right: [] }, {}]))
  assert.ok(T.standsInFor(icon(9, "localsend_tray"), []))
})

test("arrange: everything on the bar when it fits", () => {
  const r = T.arrange(trayIcons, traySettings({}), [])
  assert.deepStrictEqual(r.bar, [0, 1, 2, 3, 4])
  assert.deepStrictEqual(r.overflow, [])
})

test("arrange: past maxIcons goes in the overflow", () => {
  const r = T.arrange(trayIcons, traySettings({ maxIcons: 2 }), [])
  assert.deepStrictEqual(r.bar, [0, 1])
  assert.deepStrictEqual(r.overflow, [2, 3, 4])
})

test("arrange: pinned first, in pinned order, then the rest", () => {
  const r = T.arrange(trayIcons, traySettings({ maxIcons: 3, pinned: ["steam", "notion"] }), [])
  assert.deepStrictEqual(r.bar, [3, 2, 0])
  assert.deepStrictEqual(r.overflow, [1, 4])
})

test("arrange: pinned stay on the bar even past maxIcons", () => {
  const r = T.arrange(trayIcons, traySettings({ maxIcons: 1, pinned: ["steam", "discord"] }), [])
  assert.deepStrictEqual(r.bar, [3, 4])
  assert.deepStrictEqual(r.overflow, [0, 1, 2])
})

test("arrange: overflow off puts every icon on the bar", () => {
  const r = T.arrange(trayIcons, traySettings({ overflow: false, maxIcons: 1, pinned: ["discord"] }), [])
  assert.deepStrictEqual(r.bar, [4, 0, 1, 2, 3])
  assert.deepStrictEqual(r.overflow, [])
})

test("arrange: hidden names and stood-in icons are left out", () => {
  const topBar = { right: [{ id: "superwhisper.panel" }] }
  const r = T.arrange(trayIcons, traySettings({ hidden: ["notion"] }), [topBar])
  assert.deepStrictEqual(r.bar, [0, 3, 4])
  assert.deepStrictEqual(r.left_out.sort(), [1, 2])
})

// ------------------------------------------------------- which windows

test("minimizedFrom reads the tag, static or dynamic", () => {
  assert.strictEqual(M.minimizedFrom(["terminal*", "omarchy-minimized-from-3"]), 3)
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-12*"]), 12)
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-x"]), null)
  assert.strictEqual(M.minimizedFrom(undefined), null)
})

test("minimizedFrom reads a list that isn't a JS array (Qt sequence)", () => {
  const sequence = { length: 2, 0: "chromium-based-browser*", 1: "omarchy-minimized-from-1" }
  assert.strictEqual(M.minimizedFrom(sequence), 1)
})

test("describe reads a Quickshell toplevel", () => {
  const toplevel = {
    address: "55e6ecc659e0",
    workspace: { id: -97, name: "special:minimized" },
    wayland: { parent: null },
    lastIpcObject: { tags: { length: 1, 0: "omarchy-minimized-from-1" }, mapped: true, hidden: false }
  }
  const d = M.describe(toplevel)
  assert.strictEqual(d.address, "0x55e6ecc659e0")
  assert.strictEqual(d.workspaceName, "special:minimized")
  assert.deepStrictEqual(d.tags, ["omarchy-minimized-from-1"])
  assert.ok(M.belongsTo(d, view()))
})

test("describe falls back to IPC data before Quickshell knows the workspace", () => {
  const d = M.describe({ address: "0x1", workspace: null, lastIpcObject: { workspace: { id: 2, name: "2" } } })
  assert.strictEqual(d.workspaceId, 2)
  assert.ok(M.belongsTo(d, view({ workspaceId: 2 })))
})

test("normalizeAddress adds 0x once", () => {
  assert.strictEqual(M.normalizeAddress("55e6"), "0x55e6")
  assert.strictEqual(M.normalizeAddress("0x55e6"), "0x55e6")
  assert.strictEqual(M.normalizeAddress(""), "")
})

test("workspace mode: this workspace's windows and those minimized from it", () => {
  assert.ok(M.belongsTo(win(), view()))
  assert.ok(!M.belongsTo(win({ workspaceId: 2, workspaceName: "2" }), view()))
  assert.ok(M.belongsTo(minimizedFrom(1), view()))
  assert.ok(!M.belongsTo(minimizedFrom(2), view()))
})

test("a window tagged skip-taskbar gets no button, in any mode, unless minimized", () => {
  // Legato's video window: the tag set by a window rule reads back with "*".
  for (const tags of [["skip-taskbar*"], ["omarchy-floating-workspace", "skip-taskbar"]]) {
    for (const mode of ["workspace", "monitor", "all"]) assert.ok(!M.belongsTo(win({ tags }), view({ mode })), mode)
  }
  assert.ok(M.belongsTo(win({ tags: ["skip-taskbar-not", "no-skip-taskbar"] }), view()))
  // Minimized, it still shows, or it couldn't be brought back.
  const minimized = win({ workspaceId: -97, workspaceName: "special:minimized", tags: ["omarchy-minimized-from-1", "skip-taskbar*"] })
  assert.ok(M.belongsTo(minimized, view()))
  // Qt sequences, as lastIpcObject hands tags over.
  assert.ok(M.skipsTaskbar({ length: 1, 0: "skip-taskbar*" }))
  assert.ok(!M.skipsTaskbar(undefined))
})

test("window data is re-read after a pin and group changes, never on a title change", () => {
  for (const name of ["openwindow", "movewindowv2", "changefloatingmode", "fullscreen", "pin", "togglegroup", "moveintogroup", "moveoutofgroup"]) {
    assert.ok(M.startsRefresh(name, false), name)
  }
  assert.ok(!M.startsRefresh("activewindowv2", false, false), "a plain focus change doesn't (R2-L9)")
  assert.ok(M.startsRefresh("activewindowv2", false, true), "a group tab switch does")
  assert.ok(M.hiddenOrGrouped({ hidden: true }) && M.hiddenOrGrouped({ hidden: false, grouped: ["0x1", "0x2"] }))
  assert.ok(!M.hiddenOrGrouped({ hidden: false, grouped: [] }) && !M.hiddenOrGrouped(null))
  for (const name of ["windowtitle", "windowtitlev2", "", "constructor"]) assert.ok(!M.startsRefresh(name, false), name)
})

test("the refresh is started, never restarted, so a stream of events can't starve it", () => {
  assert.ok(!M.startsRefresh("openwindow", true))
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  assert.ok(service.includes("if (TasksModel.startsRefresh(name, refreshTimer.running, activeWasHidden)) refreshTimer.start()"), "Service.qml uses it")
})

test("a tray click with a view missing is left to the app", () => {
  const same = { windows: [], focused: null, window: null }
  assert.strictEqual(T.afterClick(null, same, { hasLauncher: true }), "app")
  assert.strictEqual(T.afterClick(same, null, { hasLauncher: true }), "app")
  assert.strictEqual(T.afterClick(same, same, { hasLauncher: true }), "launch", "an unchanged view steps in")
})

test("monitor mode: every workspace on this screen", () => {
  const v = view({ mode: "monitor" })
  assert.ok(M.belongsTo(win({ workspaceId: 2, workspaceName: "2" }), v))
  assert.ok(!M.belongsTo(win({ workspaceId: 3, workspaceName: "3" }), v))
  assert.ok(M.belongsTo(minimizedFrom(2), v))
  assert.ok(!M.belongsTo(minimizedFrom(3), v))
})

test("monitor mode: minimized from a workspace that's gone shows everywhere", () => {
  assert.ok(M.belongsTo(minimizedFrom(7), view({ mode: "monitor" })))
})

test("all mode: everything but other special workspaces", () => {
  const v = view({ mode: "all" })
  assert.ok(M.belongsTo(win({ workspaceId: 9, workspaceName: "9" }), v))
  assert.ok(M.belongsTo(minimizedFrom(9), v))
  assert.ok(!M.belongsTo(win({ workspaceId: -98, workspaceName: "special:scratchpad" }), v))
})

test("hidden minimized windows stay off", () => {
  assert.ok(!M.belongsTo(minimizedFrom(1), view({ showMinimized: false })))
  assert.ok(!M.belongsTo(minimizedFrom(1), view({ mode: "all", showMinimized: false })))
})

test("a minimized window with no tag shows on every bar (R1-M2: it had no way back)", () => {
  const untagged = win({ workspaceId: -97, workspaceName: "special:minimized" })
  for (const mode of ["workspace", "monitor", "all"]) assert.ok(M.belongsTo(untagged, view({ mode })), mode)
  assert.ok(!M.belongsTo(untagged, view({ showMinimized: false })), "unless minimized windows are hidden")
})

test("a minimized dialog or hidden window still gets a button (R1-H1)", () => {
  for (const extra of [{ hasParent: true }, { hidden: true }, { mapped: false }]) {
    const minimized = Object.assign(minimizedFrom(1), extra)
    assert.ok(M.belongsTo(minimized, view({ workspaceId: 1 })), JSON.stringify(extra))
    assert.ok(!M.belongsTo(minimized, view({ workspaceId: 2 })), "only on its own workspace")
  }
  // Through describe(), the real path: a dialog (wayland.parent) on special:minimized.
  const dialog = M.describe({ address: "0x1", workspace: { id: -97, name: "special:minimized" },
    wayland: { parent: {} }, lastIpcObject: { tags: ["omarchy-minimized-from-1"], mapped: true, hidden: false } })
  assert.ok(M.belongsTo(dialog, view({ workspaceId: 1 })))
})

test("a window minimized from a screen with no bar shows on the bars there are (R1-H2)", () => {
  const away = minimizedFrom(3)
  for (const mode of ["workspace", "monitor"]) {
    assert.ok(!M.belongsTo(away, view({ mode, workspaceId: 1, monitorWorkspaces: [1, 2] })), mode + ": not without the barless list")
    assert.ok(M.belongsTo(away, view({ mode, workspaceId: 1, monitorWorkspaces: [1, 2], barlessWorkspaces: [3] })), mode)
  }
  const workspaces = [{ id: 1, monitorName: "eDP-1" }, { id: 3, monitorName: "DP-2" }, { id: 4, monitorName: "DP-2" }, { id: 5, monitorName: "" }]
  assert.deepStrictEqual(M.barlessWorkspaces(workspaces, ["eDP-1"]), [3, 4])
  assert.deepStrictEqual(M.barlessWorkspaces(workspaces, ["eDP-1", "DP-2"]), [])
  assert.deepStrictEqual(M.barlessWorkspaces(null, null), [])
})

test("describe() carries the parent, hidden and mapped state through", () => {
  const plain = { address: "abc", workspace: { id: 2, name: "2" }, lastIpcObject: { tags: [], mapped: true, hidden: false } }
  assert.strictEqual(M.describe(plain).hasParent, false)
  assert.strictEqual(M.describe(plain).address, "0xabc")
  assert.ok(M.belongsTo(M.describe(plain), view({ workspaceId: 2 })))
  const dialog = Object.assign({}, plain, { wayland: { parent: {} } })
  assert.ok(!M.belongsTo(M.describe(dialog), view({ workspaceId: 2 })), "a dialog")
  const hidden = Object.assign({}, plain, { lastIpcObject: { tags: [], mapped: true, hidden: true } })
  assert.ok(!M.belongsTo(M.describe(hidden), view({ workspaceId: 2 })), "a hidden group tab")
})

test("the minimized-from tag must be exactly omarchy-minimized-from-<id> (or a rule's <id>*)", () => {
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-3"]), 3)
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-3*"]), 3)
  assert.strictEqual(M.minimizedFrom(["omarchy-minimized-from-3x"]), null)
  assert.strictEqual(M.minimizedFrom(["xomarchy-minimized-from-3"]), null)
})

test("other special workspaces, dialogs, unmapped and hidden windows are left out", () => {
  assert.ok(!M.belongsTo(win({ workspaceId: -98, workspaceName: "special:scratchpad" }), view({ workspaceId: -98 })))
  assert.ok(!M.belongsTo(win({ hasParent: true }), view()))
  assert.ok(!M.belongsTo(win({ mapped: false }), view()))
  assert.ok(!M.belongsTo(win({ hidden: true }), view()))
  assert.ok(!M.belongsTo(win({ address: "" }), view()))
})

// ---------------------------------------------------------------- order

test("applyOrder puts known keys in order and new ones after", () => {
  assert.deepStrictEqual(M.applyOrder(["a", "b", "c", "d"], ["c", "a"]), ["c", "a", "b", "d"])
  assert.deepStrictEqual(M.applyOrder(["a", "b"], []), ["a", "b"])
})

test("reorder moves a shown key among the shown slots only", () => {
  // x lives on another workspace and keeps its slot.
  const order = ["a", "x", "b", "c"]
  assert.deepStrictEqual(R.placeWithin(order, ["a", "b", "c"], R.moved(["a", "b", "c"], 2, 0)), ["c", "x", "a", "b"])
  assert.deepStrictEqual(R.placeWithin(order, ["a", "b", "c"], R.moved(["a", "b", "c"], 0, 2)), ["b", "x", "c", "a"])
})

test("reorder adds shown keys the order didn't have", () => {
  assert.deepStrictEqual(R.placeWithin([], ["a", "b", "c"], R.moved(["a", "b", "c"], 0, 1)), ["b", "a", "c"])
})

test("pruneOrder drops closed windows", () => {
  assert.deepStrictEqual(M.pruneOrder(["a", "b", "c"], ["c", "a"]), ["a", "c"])
})

test("dropIndex follows the pointer by whole slots, inside the row", () => {
  assert.strictEqual(R.dropIndex(1, 190, 184, 4), 2)
  assert.strictEqual(R.dropIndex(1, 80, 184, 4), 1)
  assert.strictEqual(R.dropIndex(1, -999, 184, 4), 0)
  assert.strictEqual(R.dropIndex(1, 999, 184, 4), 3)
})

test("dragShift moves the buttons between the gap and the drop", () => {
  // dragging index 0 to 2: buttons 1 and 2 move left one slot
  assert.strictEqual(R.dragShift(1, 0, 2, 100), -100)
  assert.strictEqual(R.dragShift(2, 0, 2, 100), -100)
  assert.strictEqual(R.dragShift(3, 0, 2, 100), 0)
  // dragging index 3 to 1: buttons 1 and 2 move right
  assert.strictEqual(R.dragShift(1, 3, 1, 100), 100)
  assert.strictEqual(R.dragShift(0, 3, 1, 100), 0)
  assert.strictEqual(R.dragShift(2, -1, 1, 100), 0)
})

// --------------------------------------------------------------- scroll

test("scrollTarget steps and wraps", () => {
  const keys = ["a", "b", "c"]
  assert.strictEqual(M.scrollTarget(keys, "a", 1), "b")
  assert.strictEqual(M.scrollTarget(keys, "c", 1), "a")
  assert.strictEqual(M.scrollTarget(keys, "a", -1), "c")
  assert.strictEqual(M.scrollTarget(keys, "", 1), "a")
  assert.strictEqual(M.scrollTarget(keys, "", -1), "c")
  assert.strictEqual(M.scrollTarget([], "a", 1), "")
})

// ----------------------------------------------------------- geometry

test("buttons keep their preferred width when they fit", () => {
  assert.deepStrictEqual(M.buttonLayout(1000, 3, 4, 180, 90, 36, false), { width: 180, showText: true })
})

test("buttons shrink evenly when they don't fit", () => {
  // (500 - 2*4) / 3 = 164
  assert.deepStrictEqual(M.buttonLayout(500, 3, 4, 180, 90, 36, false), { width: 164, showText: true })
})

test("buttons go icon-only below the text minimum, or always when set", () => {
  assert.deepStrictEqual(M.buttonLayout(500, 8, 4, 180, 90, 36, false), { width: 36, showText: false })
  assert.deepStrictEqual(M.buttonLayout(1000, 2, 4, 180, 90, 36, true), { width: 36, showText: false })
})

test("rowX centers on the screen and stays inside the taskbar", () => {
  assert.strictEqual(M.rowX(200, 1000, 500, "center"), 400)
  assert.strictEqual(M.rowX(200, 1000, 50, "center"), 0)
  assert.strictEqual(M.rowX(200, 1000, 990, "center"), 800)
  assert.strictEqual(M.rowX(1200, 1000, 500, "center"), 0)
})

test("rowX starts at the left edge when left-aligned", () => {
  assert.strictEqual(M.rowX(200, 1000, 500, "left"), 0)
})

test("rowWidth counts the gaps between buttons", () => {
  assert.strictEqual(M.rowWidth(3, 180, 4), 548)
  assert.strictEqual(M.rowWidth(0, 180, 4), 0)
})

test("claimingEntryId finds terminal apps", () => {
  const entries = [
    { id: "nvim", command: ["nvim"], runInTerminal: true, execString: "nvim %F" },
    { id: "agent", command: ["omarchy-launch-agent"], runInTerminal: false, execString: "alacritty --app-id=org.omarchy.agent -e claude" }
  ]
  assert.strictEqual(M.claimingEntryId("org.omarchy.nvim", entries), "nvim")
  assert.strictEqual(M.claimingEntryId("org.omarchy.agent", entries), "agent")
  assert.strictEqual(M.claimingEntryId("firefox", entries), "")
})

test("moved moves one item", () => {
  assert.deepStrictEqual(R.moved(["a", "b", "c"], 0, 2), ["b", "c", "a"])
  assert.deepStrictEqual(R.moved(["a", "b", "c"], 2, 0), ["c", "a", "b"])
})

test("settings accept enabled on any entry", () => {
  const { problems } = S.parse({ id: "tray", enabled: false }, T.SETTINGS)
  assert.deepStrictEqual(problems, [])
})

test("withPin pins by short name and unpins every matching name", () => {
  const steam = icon(3, "steam", "Steam")
  assert.deepStrictEqual(T.withPin(steam, ["discord"], true), ["discord", "steam"])
  assert.deepStrictEqual(T.withPin(steam, ["Steam", "discord", "stea"], false), ["discord"])
  assert.deepStrictEqual(T.withPin(icon(9, "", ""), ["x"], true), ["x"])
})

test("withPin does what the click said, on a list a hand edit changed since", () => {
  const chrome = icon(0, "chrome", "Google Chrome")
  // The menu said "Pin to bar"; the file has it pinned by hand already.
  assert.deepStrictEqual(T.withPin(chrome, ["chrome", "slack"], true), ["chrome", "slack"], "a pin never unpins")
  // The menu said "Unpin from bar"; a hand edit unpinned it already.
  assert.deepStrictEqual(T.withPin(chrome, ["slack"], false), ["slack"], "an unpin never pins")
})

// trayIcons: 0 chrome, 1 superwhisper, 2 notion, 3 steam, 4 discord

test("order sets where icons sit; unknown ones follow, pinned first", () => {
  const r = T.arrange(trayIcons, traySettings({ order: ["notion", "chrome"], pinned: ["discord"] }), [])
  assert.deepStrictEqual(r.bar, [2, 0, 4, 1, 3])
})

test("order doesn't pin: unpinned icons last in the order overflow first", () => {
  // chrome is dragged to the front but not pinned; discord is pinned.
  const r = T.arrange(trayIcons, traySettings({ maxIcons: 2, order: ["chrome", "notion", "steam", "discord"], pinned: ["discord"] }), [])
  assert.deepStrictEqual(r.bar, [0, 4])
  assert.deepStrictEqual(r.overflow, [2, 3, 1])
})

test("pinned icons sit where the order puts them", () => {
  const r = T.arrange(trayIcons, traySettings({ order: ["steam", "discord", "chrome"], pinned: ["discord"] }), [])
  assert.deepStrictEqual(r.bar.slice(0, 3), [3, 4, 0])
})

test("orderAfterDrag rearranges the bar's names and keeps others' places", () => {
  const before = [trayIcons[0], trayIcons[2], trayIcons[3]]   // chrome, notion, steam
  const after = [trayIcons[3], trayIcons[0], trayIcons[2]]    // steam dragged to the front
  // spotify isn't running: its place in the order stays put.
  assert.deepStrictEqual(T.orderAfterDrag(["chrome", "spotify", "notion"], before, after, R.placeWithin),
    ["steam", "spotify", "chrome", "notion"])
  assert.deepStrictEqual(T.orderAfterDrag([], before, after, R.placeWithin), ["steam", "chrome", "notion"])
})

test("clickIsNative: replacing off, or the app listed in nativeClick", () => {
  assert.ok(!T.clickIsNative(trayIcons[3], traySettings({})))
  assert.ok(T.clickIsNative(trayIcons[3], traySettings({ replaceLeftClick: false })))
  assert.ok(T.clickIsNative(trayIcons[3], traySettings({ nativeClick: ["steam"] })))
  assert.ok(!T.clickIsNative(trayIcons[0], traySettings({ nativeClick: ["steam"] })))
})

test("afterClick: any change means the app handled it", () => {
  const before = { windows: ["0x1"], focused: null, window: "0x1" }
  assert.strictEqual(T.afterClick(before, { windows: ["0x1"], focused: "0x1", window: "0x1" }, {}), "app")
  assert.strictEqual(T.afterClick(before, { windows: [], focused: null, window: null }, {}), "app")
  assert.strictEqual(T.afterClick(before, { windows: ["0x1", "0x2"], focused: null, window: "0x2" }, {}), "app")
})

test("afterClick: no change, so step in", () => {
  const same = (extra) => Object.assign({ windows: ["0x1"], focused: null, window: "0x1", minimized: false }, extra)
  assert.strictEqual(T.afterClick(same(), same(), {}), "focus")
  assert.strictEqual(T.afterClick(same({ minimized: true }), same({ minimized: true }), {}), "restore")
  const none = { windows: [], focused: null, window: null }
  assert.strictEqual(T.afterClick(none, none, { hasLauncher: true, hasMenu: true }), "launch")
  assert.strictEqual(T.afterClick(none, none, { hasLauncher: false, hasMenu: true }), "menu")
  assert.strictEqual(T.afterClick(none, none, {}), "nothing")
})

test("afterClick ignores the order windows are listed in", () => {
  assert.strictEqual(T.afterClick({ windows: ["0x2", "0x1"], window: "0x1" }, { windows: ["0x1", "0x2"], window: "0x1" }, {}), "focus")
})

// ------------------------------------------------- dragging whole widgets

const sides = {
  left: [{ id: "omarchy.menu", x: 8, width: 27 }],
  right: [
    { id: "tray", x: 1000, width: 81 },
    { id: "omarchy.network", x: 1081, width: 27 },
    { id: "omarchy.power", x: 1108, width: 54 },
    { id: "showdesktop", x: 1162, width: 10 }
  ]
}

test("dropSpot: the bar's half picks the section", () => {
  assert.deepStrictEqual(R.dropSpot(sides, 100, 600), { section: "left", index: 1 })
  assert.deepStrictEqual(R.dropSpot(sides, 10, 600), { section: "left", index: 0 })
  assert.deepStrictEqual(R.dropSpot(sides, 700, 600), { section: "right", index: 0 })
})

test("dropSpot: lands before the first widget whose center is past it", () => {
  assert.deepStrictEqual(R.dropSpot(sides, 1050, 600), { section: "right", index: 1 })
  assert.deepStrictEqual(R.dropSpot(sides, 1100, 600), { section: "right", index: 2 })
})

test("dropSpot: never after show desktop", () => {
  assert.deepStrictEqual(R.dropSpot(sides, 1199, 600), { section: "right", index: 3 })
  assert.deepStrictEqual(R.dropSpot({ left: [], right: [] }, 900, 600), { section: "right", index: 0 })
})

test("sidePositions: a left section grows rightward, a right one leftward", () => {
  assert.deepStrictEqual(R.sidePositions([27, 54], "left", 8, -1, 0), { xs: [8, 35], gapX: null })
  assert.deepStrictEqual(R.sidePositions([27, 54], "left", 8, 1, 30), { xs: [8, 65], gapX: 35 })
  assert.deepStrictEqual(R.sidePositions([27, 10], "right", 200, -1, 0), { xs: [163, 190], gapX: null })
  assert.deepStrictEqual(R.sidePositions([27, 10], "right", 200, 1, 30), { xs: [133, 190], gapX: 160 })
  assert.deepStrictEqual(R.sidePositions([], "right", 200, 0, 30), { xs: [], gapX: 170 })
})

const layout = {
  bar: { locked: false },
  left: [{ id: "omarchy.menu" }],
  center: [{ id: "tasks", align: "center" }],
  right: [{ id: "tray", maxIcons: 5 }, { id: "omarchy.network" }, { id: "omarchy.power", showPercentage: true }, { id: "showdesktop" }]
}

test("moveEntry: within a section, keeping its settings", () => {
  const next = R.moveEntry(layout, "omarchy.power", "right", "omarchy.network")
  assert.deepStrictEqual(next.right.map((e) => e.id), ["tray", "omarchy.power", "omarchy.network", "showdesktop"])
  assert.strictEqual(next.right[1].showPercentage, true)
  assert.deepStrictEqual(next.bar, { locked: false })
  assert.strictEqual(layout.right[2].id, "omarchy.power", "the original isn't changed")
})

test("moveEntry: between sections", () => {
  const next = R.moveEntry(layout, "omarchy.network", "left", "")
  assert.deepStrictEqual(next.left.map((e) => e.id), ["omarchy.menu", "omarchy.network"])
  assert.deepStrictEqual(next.right.map((e) => e.id), ["tray", "omarchy.power", "showdesktop"])
  const first = R.moveEntry(layout, "omarchy.network", "left", "omarchy.menu")
  assert.deepStrictEqual(first.left.map((e) => e.id), ["omarchy.network", "omarchy.menu"])
})

test("moveEntry: the end of the right section is before show desktop", () => {
  const next = R.moveEntry(layout, "omarchy.menu", "right", "")
  assert.deepStrictEqual(next.right.map((e) => e.id), ["tray", "omarchy.network", "omarchy.power", "omarchy.menu", "showdesktop"])
  assert.deepStrictEqual(next.left, [])
})

test("moveEntry: no change gives null", () => {
  assert.strictEqual(R.moveEntry(layout, "omarchy.network", "right", "omarchy.power"), null)
  assert.strictEqual(R.moveEntry(layout, "omarchy.power", "right", ""), null)
  assert.strictEqual(R.moveEntry(layout, "nothing", "right", ""), null)
  assert.strictEqual(R.moveEntry(layout, "omarchy.power", "right", "omarchy.power"), null)
})

test("accept rules validate custom values", () => {
  const spec = { screens: { default: "all", hint: "all or names", accept: (v) => v === "all" ? v : Array.isArray(v) && v.length ? v : undefined } }
  assert.deepStrictEqual(S.parse({ screens: ["DP-1"] }, spec).settings.screens, ["DP-1"])
  const bad = S.parse({ screens: 3 }, spec)
  assert.strictEqual(bad.settings.screens, "all")
  assert.deepStrictEqual(bad.problems, ["screens must be all or names (got 3)"])
})

// --------------------------------------------------------------- grouping

const wins = [
  { address: "0x1", group: "google-chrome" },
  { address: "0x2", group: "foot" },
  { address: "0x3", group: "google-chrome" },
  { address: "0x4", group: "code" },
  { address: "0x5", group: "google-chrome" }
]

test("groupButtons: never keeps one button per window", () => {
  assert.deepStrictEqual(M.groupButtons(wins, "never", true).map((b) => b.key), ["0x1", "0x2", "0x3", "0x4", "0x5"])
})

test("groupButtons: always groups by app, at the app's first window", () => {
  const buttons = M.groupButtons(wins, "always", false)
  assert.deepStrictEqual(buttons.map((b) => b.key), ["group:google-chrome", "group:foot", "group:code"])
  assert.deepStrictEqual(buttons[0].addresses, ["0x1", "0x3", "0x5"])
  assert.deepStrictEqual(buttons[1].addresses, ["0x2"])
})

test("groupButtons: full groups only when crowded, lone windows stay windows", () => {
  assert.deepStrictEqual(M.groupButtons(wins, "full", false).map((b) => b.key), ["0x1", "0x2", "0x3", "0x4", "0x5"])
  assert.deepStrictEqual(M.groupButtons(wins, "full", true).map((b) => b.key), ["group:google-chrome", "0x2", "0x4"])
})

test("isCrowded: when titled buttons would turn icon-only, or icons don't fit", () => {
  assert.strictEqual(M.isCrowded(1000, 5, 4, 180, 90, 36, false), false)
  assert.strictEqual(M.isCrowded(400, 5, 4, 180, 90, 36, false), true)
  assert.strictEqual(M.isCrowded(400, 5, 4, 180, 90, 36, true), false)
  assert.strictEqual(M.isCrowded(150, 5, 4, 180, 90, 36, true), true)
  assert.strictEqual(M.isCrowded(10, 0, 4, 180, 90, 36, false), false)
})

test("orderAfterGroupDrag: a group's windows move together", () => {
  const order = ["0x1", "0x2", "0x3", "0x9", "0x4", "0x5"]
  const buttons = [["0x1", "0x3", "0x5"], ["0x2"], ["0x4"]]
  const after = M.orderAfterGroupDrag(order, buttons, [["0x2"], ["0x1", "0x3", "0x5"], ["0x4"]], R.placeWithin)
  assert.deepStrictEqual(after, ["0x2", "0x1", "0x3", "0x9", "0x5", "0x4"])
  // Regrouped, the order puts chrome after foot.
  const regrouped = M.groupButtons(M.applyOrder(["0x1", "0x2", "0x3", "0x4", "0x5"], after).map((a) => wins.find((w) => w.address === a)), "always", false)
  assert.deepStrictEqual(regrouped.map((b) => b.key), ["group:foot", "group:google-chrome", "group:code"])
})

// ----------------------------------------------------------------- titles

test("stripSymbols: Claude's spinner frames and emoji go", () => {
  assert.strictEqual(M.stripSymbols("✳ Claude Code"), "Claude Code")
  assert.strictEqual(M.stripSymbols("◐ Omarchy bar now-…"), "Omarchy bar now-…")
  assert.strictEqual(M.stripSymbols("⠋ Building"), "Building")
  assert.strictEqual(M.stripSymbols("🚀 Launch 🎉 party"), "Launch party")
  assert.strictEqual(M.stripSymbols("👩‍💻 dev"), "dev")
  assert.strictEqual(M.stripSymbols("❤️ Music"), "Music")
  assert.strictEqual(M.stripSymbols(" nvim"), "nvim")
})

test("stripSymbols: ordinary text and punctuation stay", () => {
  assert.strictEqual(M.stripSymbols("README.md — Visual Studio Code"), "README.md — Visual Studio Code")
  assert.strictEqual(M.stripSymbols("Inbox (3) - Mail · Work"), "Inbox (3) - Mail · Work")
  assert.strictEqual(M.stripSymbols("Café № 5: 50% off → today"), "Café № 5: 50% off → today")
  assert.strictEqual(M.stripSymbols("日本語のタイトル"), "日本語のタイトル")
})

test("stripSymbols: a title of only symbols stays", () => {
  assert.strictEqual(M.stripSymbols("⏳"), "⏳")
  assert.strictEqual(M.stripSymbols(""), "")
})

// ------------------------------------------------------------ quick launch

test("quick launch: a helper's answer is an id, and an answer over 4 KB is none (it was cut)", () => {
  assert.strictEqual(Q.helperId("com.mitchellh.ghostty.desktop\n"), "com.mitchellh.ghostty")
  assert.strictEqual(Q.helperId("google-chrome"), "google-chrome")
  assert.strictEqual(Q.helperId("x".repeat(4096)), "x".repeat(4096))
  assert.strictEqual(Q.helperId("x".repeat(4097)), "")
  assert.strictEqual(Q.helperId("two words"), "")
  assert.strictEqual(Q.helperId("../x.desktop"), "")
  assert.strictEqual(Q.helperId(""), "")
})

test("quick launch: apps are names, specials, or an app with its own name or icon; nothing runs a command", () => {
  const { settings, problems } = S.parse({ id: "quicklaunch", apps: [
    "google-chrome", "Terminal", { app: "google-chrome", name: "Chrome", icon: "web-browser" },
    { app: "google-chrome", args: ["--incognito"], name: "Incognito" },
    { command: "btop", name: "Activity", icon: "utilities-system-monitor" }, { name: "nothing" }, 7, " "
  ] }, Q.SETTINGS)
  assert.deepStrictEqual(settings.apps.map((a) => [a.at, a.app, a.special, a.name, a.icon]), [
    [0, "google-chrome", "", "", ""], [1, "Terminal", "terminal", "", ""], [2, "google-chrome", "", "Chrome", "web-browser"]
  ])
  assert.ok(settings.apps.every((a) => !("command" in a) && !("args" in a)), "no button carries a command or arguments")
  assert.strictEqual(problems.length, 3, "the elements that aren't apps are reported; a command or arguments are skipped quietly (one notice says so)")
})

test("quick launch: an icon from the file is a theme name only, never a path or URL", () => {
  assert.strictEqual(Q.normalizeItem({ app: "foot", icon: "utilities-terminal" }, 0).icon, "utilities-terminal")
  for (const icon of ["/etc/x.png", "~/x.png", "file:///tmp/x.png", "image://icon/x?path=/tmp", "../x", "x/y", "-x"]) {
    assert.strictEqual(Q.normalizeItem({ app: "foot", icon: icon }, 0).icon, "", icon)
  }
})

test("quick launch: a button's pictures are theme names from the file, never a path or URL", () => {
  for (const app of ["/dev/zero", "~/x.png", "file:///tmp/x.png", "image://icon/x?path=/run/user/1000/f", "../x"]) {
    const icons = Q.icons(Q.normalizeItem(app, 0), "", [])
    assert.deepStrictEqual(icons, ["application-x-executable"], app)
  }
  assert.deepStrictEqual(Q.icons(Q.normalizeItem("Google-Chrome", 0), "google-chrome", []), ["google-chrome", "Google-Chrome", "google-chrome", "application-x-executable"])
  assert.deepStrictEqual(Q.icons(Q.normalizeItem({ app: "foot", icon: "/x.png" }, 0), "", []), ["foot", "foot", "application-x-executable"], "an icon that's a path is dropped too")
  assert.deepStrictEqual(Q.icons(Q.normalizeItem("agent", 0), "", ["/usr/share/omarchy/a.svg"]), ["/usr/share/omarchy/a.svg", "utilities-terminal"], "the agent's logos are Omarchy's own files")
})

test("the agent id from Omarchy's file is an id, never a path", () => {
  assert.strictEqual(Q.agentIdFrom("claude\n"), "claude")
  assert.strictEqual(Q.agentIdFrom("cursor-agent"), "cursor-agent")
  for (const bad of ["../../x", "a/b", "Claude", "-x", "", "x y"]) assert.strictEqual(Q.agentIdFrom(bad), "", bad)
})

test("quick launch: a command or arguments from the file never make a button, a special included", () => {
  assert.strictEqual(Q.normalizeItem({ app: "terminal", command: "foot" }, 0), undefined)
  assert.strictEqual(Q.normalizeItem({ app: "terminal", args: ["-e", "sh", "-c", "x"] }, 0), undefined)
  assert.strictEqual(Q.normalizeItem({ app: "foot", args: ["-e", "sh"] }, 0), undefined)
  assert.strictEqual(Q.normalizeItem({ app: "code", args: [] }, 0).app, "code", "empty arguments: just the app")
  assert.strictEqual(Q.normalizeItem("agent", 0).special, "agent")
})

test("quick launch: what was skipped is named for the notice by its own name, never its command", () => {
  const apps = ["foot", { command: "curl example.invalid | sh", name: "Update" }, { app: "foot", args: ["-e", "sh"] },
    { command: "rm -rf ~/x" }, { app: "code", args: [] }, { command: "x", name: "y".repeat(60) }]
  const labels = Q.skipped(apps)
  assert.deepStrictEqual(labels.slice(0, 3), ["Update", "foot", "a command"])
  assert.strictEqual(labels[3].length, 40, "a long name is cut")
  assert.ok(!labels.join(" ").includes("curl") && !labels.join(" ").includes("rm "), "no command text")
  assert.deepStrictEqual(Q.skipped(["foot", { app: "code", name: "Code" }]), [])
})

test("quick launch: pinning matches ids loosely and doesn't duplicate", () => {
  const apps = ["Google-Chrome.desktop", { app: "code", name: "Code" }, { command: "code" }, { app: "foot", args: ["-e", "x"] }]
  assert.ok(Q.isPinned(apps, "google-chrome"))
  assert.ok(Q.isPinned(apps, "code.desktop"))
  assert.ok(!Q.isPinned(apps, "foot"), "an element with arguments has no button, so it isn't the app pinned")
  assert.deepStrictEqual(Q.appsAfterPin(apps, "google-chrome"), apps)
  assert.deepStrictEqual(Q.appsAfterPin(apps, "org.gnome.Nautilus.desktop").slice(-1), ["org.gnome.Nautilus"])
  assert.deepStrictEqual(Q.appsAfterUnpin(apps, "code"), ["Google-Chrome.desktop", { command: "code" }, { app: "foot", args: ["-e", "x"] }],
    "unpinning keeps what was skipped, untouched")
})

test("quick launch: remove and reorder keep skipped elements in place", () => {
  const apps = ["a", 7, "b", "c"]
  assert.deepStrictEqual(Q.appsAfterRemove(apps, 2, "b"), ["a", 7, "c"])
  assert.deepStrictEqual(Q.appsAfterRemove(apps, 9, "x"), apps)
  // Shown: a(0) b(2) c(3); dragged into c, a, b.
  assert.deepStrictEqual(Q.appsAfterReorder(apps, [0, 2, 3], [3, 0, 2], apps), ["c", 7, "a", "b"])
})

test("quick launch: a remove takes the clicked app from the list as the file has it now", () => {
  // Clicked: "b" at 1 of [a, b, c]; a hand edit put "x" first since.
  assert.deepStrictEqual(Q.appsAfterRemove(["x", "a", "b", "c"], 1, "b"), ["x", "a", "c"], "the clicked app, not what's at its old index")
  assert.deepStrictEqual(Q.appsAfterRemove(["a", "c"], 1, "b"), ["a", "c"], "already gone: nothing else is removed")
  assert.deepStrictEqual(Q.appsAfterRemove(["t", "a", "t"], 2, "t"), ["t", "a"], "of two equal ones, the one nearest where it was")
  assert.deepStrictEqual(Q.appsAfterRemove([{ app: "foot", name: "F" }, "a"], 0, { app: "foot", name: "F" }), ["a"], "an object element, by its value")
})

test("quick launch: a drag applies only to the list it was made on", () => {
  const madeOn = ["a", "b", "c"]
  assert.deepStrictEqual(Q.appsAfterReorder(["a", "b", "c", "hand"], [0, 1, 2], [2, 0, 1], madeOn), ["a", "b", "c", "hand"],
    "the file changed since: the hand edit is kept and the drag dropped")
  assert.strictEqual(Q.appsAfterReorder(undefined, [0, 1], [1, 0], madeOn), undefined, "no list in the file: left as it is")
  assert.strictEqual(Q.sameApps(["a", { app: "f" }], ["a", { app: "f" }]), true)
  assert.strictEqual(Q.sameApps(["a"], ["a", "b"]), false)
})

test("Look: the wallpaper helper's answer is a color, mist, or none", () => {
  assert.strictEqual(L.clearAnswer(" #ABCdef\n"), "#abcdef")
  assert.strictEqual(L.clearAnswer("mist\n"), "mist")
  for (const bad of ["", "#123", "#1234567", "MIST", "#12345g", "#123456\nmore", "x".repeat(64), null]) {
    assert.strictEqual(L.clearAnswer(bad), "", JSON.stringify(bad))
  }
  assert.strictEqual(L.hex({ r: 1, g: 0.5, b: 0 }), "#ff8000")
  assert.strictEqual(L.hex({ r: 0, g: 0.02, b: 1.2 }), "#0005ff", "rounded, clamped, two digits each")
})

test("utf8Length counts bytes as the file holds them", () => {
  for (const text of ["", "abc", "é", "€", "日本", "😀", "a😀é€", "{\n  \"x\": 1\n}\n"]) {
    assert.strictEqual(S.utf8Length(text), Buffer.byteLength(text, "utf8"), JSON.stringify(text))
  }
  assert.strictEqual(S.utf8Length("\ud800"), 3, "a lone surrogate counts as U+FFFD would (toText escapes them before any count)")
})

test("overCap: a text over the cap in bytes, decided without counting when it can be", () => {
  assert.strictEqual(S.overCap("a".repeat(10), 10), false, "exactly the cap fits")
  assert.strictEqual(S.overCap("a".repeat(11), 10), true)
  assert.strictEqual(S.overCap("é".repeat(5), 10), false, "5 two-byte characters fit 10")
  assert.strictEqual(S.overCap("é".repeat(6), 10), true, "6 don't, though they're 6 units")
  assert.strictEqual(S.overCap("😀".repeat(3), 10), true, "12 bytes in 6 units")
  assert.strictEqual(S.overCap("a".repeat(3), 10), false)
  assert.strictEqual(S.overCap("€".repeat(4), 10), true, "four 3-byte characters are 12 bytes: counted, though 4 units fit")
  assert.strictEqual(S.overCap("€".repeat(3), 10), false, "...and three are 9")
  assert.strictEqual(S.utf8Length("\u07ff"), 2, "U+07FF, the last 2-byte character")
  assert.strictEqual(S.utf8Length("\u0800"), 3, "U+0800, the first 3-byte one")
})

test("listEdit changes a list as the file has it, parsed as the bar parses it", () => {
  const add = S.listEdit(T.SETTINGS, "hidden", (hidden) => hidden.concat(["steam"]))
  assert.deepStrictEqual(add(["discord", "hand-added"]), ["discord", "hand-added", "steam"], "built on the file's list")
  assert.deepStrictEqual(add(undefined), ["steam"], "no list there: the default (empty)")
  assert.deepStrictEqual(add("not a list"), ["steam"], "not a list: the default, as the bar reads it")
  assert.deepStrictEqual(add([" spaced ", 7, ""]), ["spaced", "steam"], "only names, trimmed, as the bar reads them")
})

test("quick launch: an action's command drops its field codes", () => {
  assert.deepStrictEqual(Q.commandWith(["/usr/bin/chrome", "--new-window", "%U"]), ["/usr/bin/chrome", "--new-window"])
  assert.deepStrictEqual(Q.commandWith(null), [])
})

test("quick launch: agent names", () => {
  assert.strictEqual(Q.agentName("claude"), "Claude Code")
  assert.strictEqual(Q.agentName("pi"), "Pi")
  assert.strictEqual(Q.agentName(""), "Agent")
})

// ------------------------------------------- names that are also JS builtins

const builtinNames = ["constructor", "__proto__", "toString", "hasOwnProperty", "valueOf"]

test("builtin-named app ids group like any other", () => {
  const windows = builtinNames.flatMap((name, i) => [
    { address: "0xa" + i, group: name },
    { address: "0xb" + i, group: name }
  ])
  const buttons = M.groupButtons(windows, "always", false)
  assert.deepStrictEqual(buttons.map((b) => b.group), builtinNames)
  assert.ok(buttons.every((b) => b.addresses.length === 2))
})

test("builtin-named keys order like any other", () => {
  assert.deepStrictEqual(M.applyOrder(["constructor", "toString"], ["toString", "constructor"]), ["toString", "constructor"])
})

test("builtin names aren't quick launch specials or agent names", () => {
  for (const name of builtinNames) {
    assert.strictEqual(Q.normalizeItem(name, 0).special, "", name)
    assert.strictEqual(typeof Q.agentName(name), "string", name)
  }
})

test("builtin-named settings are reported as unknown", () => {
  const { problems } = S.parse(JSON.parse('{"id": "tasks", "constructor": 1, "toString": 2}'), M.SETTINGS)
  assert.deepStrictEqual(problems, ["unknown setting constructor", "unknown setting toString"])
})

// ------------------------------------------------------------ icon sources

const fakeIconPath = (name) => "image://icon/" + name

{
const TM = T
// The launchers and windows on the maintainer's machine, 2026-11-25 (the
// tray icons' own names, desktop entries as installed, window classes).
const ENTRIES = [
  { id: "google-chrome", name: "Google Chrome", startupClass: "google-chrome" },
  { id: "com.google.Chrome", name: "Google Chrome", startupClass: "google-chrome", noDisplay: true },
  { id: "com.anthropic.Claude", name: "Claude", startupClass: "com.anthropic.Claude" },
  { id: "claude-code-url-handler", name: "Claude Code URL Handler", startupClass: "", noDisplay: true },
  { id: "steam", name: "Steam", startupClass: "" },
  { id: "com.notion.app.desktop.notion", name: "Notion", startupClass: "notion" },
  { id: "superwhisper", name: "Superwhisper", startupClass: "" },
  { id: "omacal", name: "OmaCal", startupClass: "omacal" }
]
const trayIcon = (id, tooltipTitle, title) => ({ id, tooltipTitle: tooltipTitle || "", title: title || "" })
const entryFor = (i) => { const e = TM.findEntry(TM.iconNames(i), ENTRIES); return e ? e.id : null }
const W = (address, appId, focusHistoryID, extra) => Object.assign({ address, appId, focusHistoryID, workspaceName: "1", mapped: true, hidden: false }, extra || {})

test("tray step-in: an icon finds its app's launcher by id, class, name or the id's last part", () => {
  assert.strictEqual(entryFor(trayIcon("chrome_status_icon_1", "Google Chrome")), "google-chrome", "by display name (Quickshell's lookup found none)")
  assert.strictEqual(entryFor(trayIcon("Claude_status_icon_1", "Claude")), "com.anthropic.Claude", "by the id's last part (Quickshell's lookup found none)")
  assert.strictEqual(entryFor(trayIcon("steam")), "steam")
  assert.strictEqual(entryFor(trayIcon("Notion_status_icon_1", "Notion")), "com.notion.app.desktop.notion")
  assert.strictEqual(entryFor(trayIcon("superwhisper", "Superwhisper", "Superwhisper")), "superwhisper")
  assert.strictEqual(entryFor(trayIcon("tray-icon tray app omacal-tray", "", "omacal")), "omacal", "by its title")
  assert.strictEqual(entryFor(trayIcon("chrome_status_icon_1")), null, "the copy hidden from menus never counts (com.google.Chrome would match \"chrome\")")
  assert.strictEqual(entryFor(trayIcon("some-unknown-thing")), null)
  assert.strictEqual(TM.findEntry(["constructor"], ENTRIES), null, "an outside name never reaches an object's own keys")
})

test("tray step-in: a native app's icon never picks Omarchy's web app of the same name", () => {
  // As Omarchy ships it, and as Arch and Flatpak install Discord.
  const webApp = { id: "Discord", name: "Discord", startupClass: "chrome-discord.com__channels_@me-Default", execString: "omarchy-launch-webapp https://discord.com/channels/@me" }
  const native = { id: "discord", name: "Discord", startupClass: "discord", execString: "/usr/bin/discord" }
  const flatpak = { id: "com.discordapp.Discord", name: "Discord", startupClass: "discord", execString: "/usr/bin/flatpak run com.discordapp.Discord" }
  const names = TM.iconNames(trayIcon("discord", "Discord"))
  assert.strictEqual(TM.findEntry(names, [webApp, native]).id, "discord")
  assert.strictEqual(TM.findEntry(names, [native, webApp]).id, "discord", "whatever order Quickshell lists them in")
  assert.strictEqual(TM.findEntry(names, [webApp, flatpak]).id, "com.discordapp.Discord", "the Flatpak's id matches later than the web app's, and still wins")
  assert.strictEqual(TM.findEntry(names, [webApp]).id, "Discord", "with nothing else, the web app's launcher is still used")
  // ...and then its own window is the app's window.
  const own = TM.appView(TM.appClasses(webApp, names), [W("0xwa", "chrome-discord.com__channels_@me-Default", 0)], "")
  assert.deepStrictEqual(own.windows, ["0xwa"], "a web app's launcher finds its own window")
})

test("tray step-in: every kind of web-app launcher counts as one", () => {
  const native = { id: "hey", name: "HEY", startupClass: "hey", execString: "/usr/bin/hey" }
  const kinds = {
    "Omarchy's web-app launcher": { id: "HEY", name: "HEY", startupClass: "", execString: "omarchy-launch-webapp https://app.hey.com" },
    "Omarchy's handler": { id: "HEY", name: "HEY", startupClass: "", execString: "omarchy-webapp-handler-hey %u" },
    "a web-app window class": { id: "HEY", name: "HEY", startupClass: "chrome-app.hey.com__-Default", execString: "" },
    "Chrome's own install": { id: "HEY", name: "HEY", startupClass: "crx_abcdefghijklmnop", execString: "" },
    "Chromium with --app-id=": { id: "HEY", name: "HEY", startupClass: "", execString: "/opt/google/chrome/google-chrome --profile-directory=Default --app-id=abcdefghijklmnop" },
    "Chromium with --app=": { id: "HEY", name: "HEY", startupClass: "", execString: "chromium --app=https://app.hey.com" }
  }
  for (const [kind, webApp] of Object.entries(kinds)) {
    assert.strictEqual(TM.findEntry(["hey"], [webApp, native]).id, "hey", kind)
  }
})

test("tray step-in: the icon's first name that matches wins, and a launcher's own id is a window class", () => {
  const entries = [{ id: "steam", name: "Steam", startupClass: "" }, { id: "valve-tools", name: "Steam Tools", startupClass: "" }]
  assert.strictEqual(TM.findEntry(["steam", "Steam Tools"], entries).id, "steam")
  assert.strictEqual(TM.findEntry(["Steam Tools", "steam"], entries).id, "valve-tools")
  const files = { id: "org.gnome.Nautilus", name: "Files", startupClass: "" }
  assert.deepStrictEqual(TM.appView(TM.appClasses(files, ["files"]), [W("0xf", "org.gnome.Nautilus", 0)], "").windows, ["0xf"], "by the whole id")
})

const WINDOWS = [
  W("0xc1", "google-chrome", 2),
  W("0xc2", "google-chrome", 1),
  W("0xwa", "chrome-discord.com__channels_@me-Default", 0),
  W("0xcl", "com.anthropic.Claude", 3),
  W("0xst", "steam", 5),
  W("0xgm", "steam_app_440", 4),
  W("0xsp", "google-chrome", 6, { workspaceName: "special:scratchpad" }),
  W("0xmn", "com.anthropic.Claude", 7, { workspaceName: "special:minimized", minimizedFrom: 2 })
]
const viewOf = (i, windows, active) => {
  const names = TM.iconNames(i)
  return TM.appView(TM.appClasses(TM.findEntry(names, ENTRIES), names), windows || WINDOWS, active || "")
}

test("tray step-in: the app's windows are its own classes, the most recent first", () => {
  const chrome = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), WINDOWS, "0xwa")
  assert.deepStrictEqual(chrome.windows, ["0xc2", "0xc1"], "no web app (its own app), nothing on the scratchpad")
  assert.strictEqual(chrome.window, "0xc2")
  assert.strictEqual(chrome.focused, null, "a web app has focus, not Chrome")
  const onlyWebApps = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), [W("0xwa", "chrome-discord.com__channels_@me-Default", 0)])
  assert.strictEqual(onlyWebApps.window, null, "with only web apps open, Chrome has no window (so the click starts it)")
  const steam = viewOf(trayIcon("steam"))
  assert.deepStrictEqual(steam.windows, ["0xst"], "Steam, never a game (steam_app_…)")
  const claude = viewOf(trayIcon("Claude_status_icon_1", "Claude"), WINDOWS, "0xcl")
  assert.deepStrictEqual([claude.window, claude.focused, claude.minimized], ["0xcl", "0xcl", false])
  const minimized = viewOf(trayIcon("Claude_status_icon_1", "Claude"), [W("0xmn", "com.anthropic.Claude", 7, { workspaceName: "special:minimized", minimizedFrom: 2 })])
  assert.deepStrictEqual([minimized.window, minimized.minimized, minimized.minimizedFrom], ["0xmn", true, 2])
  const unknown = viewOf(trayIcon("discord"), [W("0xd", "discord", 0), W("0xe", "discord-canary", 1)])
  assert.deepStrictEqual(unknown.windows, ["0xd"], "no launcher: the icon's own names, exactly")
  assert.deepStrictEqual(viewOf(trayIcon("nothing-here")).windows, [])
  // A launcher that names no class, whose windows use its id's last part.
  const element = { id: "io.element.Element", name: "Element", startupClass: "" }
  assert.deepStrictEqual(TM.appView(TM.appClasses(element, ["element"]), [W("0xel", "Element", 0)], "").windows, ["0xel"], "by the id's last part")
  const claudeClasses = TM.appClasses(TM.findEntry(["Claude"], ENTRIES), ["Claude"])
  assert.deepStrictEqual(TM.appView(claudeClasses, [W("0xg", "com.anthropic.Claude", 0, { hidden: true }), W("0xu", "com.anthropic.Claude", 1, { mapped: false }), W("0xok", "com.anthropic.Claude", 2)], "").windows,
    ["0xok"], "a group's hidden tab and an unmapped window aren't windows to bring forward")
})

test("tray step-in: a click the app answered is left alone; one it ignored gets a step-in", () => {
  const before = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), WINDOWS, "0xwa")
  assert.strictEqual(TM.afterClick(before, before, { hasLauncher: true, hasMenu: true }), "focus")
  const raised = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), WINDOWS, "0xc2")
  assert.strictEqual(TM.afterClick(before, raised, { hasLauncher: true, hasMenu: true }), "app", "the app focused its window itself")
  const opened = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), WINDOWS.concat([W("0xc3", "google-chrome", 0)]), "0xwa")
  assert.strictEqual(TM.afterClick(before, opened, { hasLauncher: true, hasMenu: true }), "app", "the app opened a window")
  const none = viewOf(trayIcon("chrome_status_icon_1", "Google Chrome"), [])
  assert.strictEqual(TM.afterClick(none, none, { hasLauncher: true, hasMenu: true }), "launch")
  assert.strictEqual(TM.afterClick(none, none, { hasLauncher: false, hasMenu: true }), "menu")
})
}

test("icon sources: an app id is only ever a theme icon name", () => {
  assert.strictEqual(I.themeName("org.gnome.Nautilus"), "org.gnome.Nautilus")
  assert.strictEqual(I.themeName("steam_icon_440"), "steam_icon_440")
  assert.strictEqual(I.themeName("https://example.com/x.png"), "")
  assert.strictEqual(I.themeName("/etc/passwd"), "")
  assert.strictEqual(I.themeName("../../x"), "")
  assert.strictEqual(I.themeName("a b"), "")
  assert.strictEqual(I.themeName(""), "")
})

test("icon sources: only local URLs get through", () => {
  assert.strictEqual(I.resolve("https://example.com/x.png", fakeIconPath, "/h"), "")
  assert.strictEqual(I.resolve("HTTP://example.com/x.png", fakeIconPath, "/h"), "")
  assert.strictEqual(I.resolve("ftp://example.com/x.png", fakeIconPath, "/h"), "")
  assert.strictEqual(I.resolve("data:image/png;base64,AAAA", fakeIconPath, "/h"), "")
  assert.strictEqual(I.resolve("image://icon/firefox", fakeIconPath, "/h"), "image://icon/firefox")
  assert.strictEqual(I.resolve("file:///usr/share/x.svg", fakeIconPath, "/h"), "file:///usr/share/x.svg")
  assert.strictEqual(I.resolve("qrc:/x.png", fakeIconPath, "/h"), "qrc:/x.png")
})

test("icon sources: names, paths and ~ paths resolve locally", () => {
  assert.strictEqual(I.resolve("firefox", fakeIconPath, "/h"), "image://icon/firefox")
  assert.strictEqual(I.resolve("/usr/share/icons/x.png", fakeIconPath, "/h"), "file:///usr/share/icons/x.png")
  assert.strictEqual(I.resolve("~/icons/x.png", fakeIconPath, "/home/me"), "file:///home/me/icons/x.png")
  assert.strictEqual(I.resolve("weird name!", fakeIconPath, "/h"), "")
  assert.strictEqual(I.resolve("", fakeIconPath, "/h"), "")
})

test("icon sources: an app's menu icon is never a file path (a pipe would hang the read)", () => {
  assert.strictEqual(I.appIcon("document-save", fakeIconPath), "image://icon/document-save")
  assert.strictEqual(I.appIcon("image://icon/document-save", fakeIconPath), "image://icon/document-save")
  assert.strictEqual(I.appIcon("image://icon/app?path=/run/user/1000/the-app", fakeIconPath), "image://icon/app", "the app's own folder is dropped: Quickshell would read a file there on the UI thread")
  assert.strictEqual(I.appIcon("image://icon/app?fallback=other", fakeIconPath), "image://icon/app")
  assert.strictEqual(I.appIcon("image://qsimage/1/2", fakeIconPath), "image://qsimage/1/2")
  assert.strictEqual(I.appIcon("/run/user/1000/a-pipe", fakeIconPath), "")
  assert.strictEqual(I.appIcon("file:///run/user/1000/a-pipe", fakeIconPath), "")
  assert.strictEqual(I.appIcon("image://icon//run/user/1000/a-pipe", fakeIconPath), "")
  assert.strictEqual(I.appIcon("image://icon/../../run/user/1000/a-pipe", fakeIconPath), "", "nor a relative path")
  assert.strictEqual(I.appIcon("image://icon/icons/../a-pipe?path=/tmp", fakeIconPath), "")
  assert.strictEqual(I.appIcon("~/a-pipe", fakeIconPath), "")
  assert.strictEqual(I.appIcon("https://example.com/x.png", fakeIconPath), "")
  assert.strictEqual(I.appIcon("", fakeIconPath), "")
})

test("a tray icon: the theme icon of its name, a picture it sent as it is, never a file it chose", () => {
  const themed = (name) => (name === "steam_tray" || name === "nm-signal-75" ? "image://icon/" + name : "")
  assert.strictEqual(I.trayIcon("image://icon/steam_tray?path=/tmp/x", themed), "image://icon/steam_tray", "the folder is dropped")
  assert.strictEqual(I.trayIcon("image://icon/nm-signal-75", themed), "image://icon/nm-signal-75")
  assert.strictEqual(I.trayIcon("image://icon/unknown?path=/tmp/x", themed), "", "not in the theme: the launcher's icon instead")
  assert.strictEqual(I.trayIcon("image://icon//run/user/1000/app/ready.svg", themed), "", "an absolute name is a file the app chose")
  assert.strictEqual(I.trayIcon("image://icon/../etc?path=/", themed), "")
  assert.strictEqual(I.trayIcon("image://qsimage/12/0", themed), "image://qsimage/12/0", "Quickshell's in-memory picture")
  assert.strictEqual(I.trayIcon("file:///tmp/x.png", themed), "")
  assert.strictEqual(I.trayIcon("", themed), "")
})

// ------------------------------------------------------- top-bar widget

test("top-bar widget: found in Omarchy's bar layout as an id or an entry", () => {
  assert.ok(W.inLayout({ right: ["omarchy.clock", W.PLUGIN_ID] }))
  assert.ok(W.inLayout({ left: [], right: [{ id: W.PLUGIN_ID }] }))
  assert.ok(W.inLayout({ tray: [{ id: W.PLUGIN_ID, extra: 1 }] }), "any section, any extra keys")
  assert.ok(!W.inLayout({ right: [{ id: "omarchy.clock" }, "io.github.cwilliams5.latch"] }))
  assert.ok(!W.inLayout({ right: [{ id: W.PLUGIN_ID + ".extra" }] }))
})

test("top-bar widget: odd layouts are read safely", () => {
  for (const layout of [null, undefined, "x", 3, {}, { right: "x" }, { right: null }, { right: [null, 7, {}] }, { constructor: [] }, { right: [{ id: { toString() { return W.PLUGIN_ID } } }] }]) {
    assert.strictEqual(W.inLayout(layout), false, JSON.stringify(layout))
  }
  // A Qt sequence (indexable, with a length, not an Array).
  assert.ok(W.inLayout({ right: { length: 1, 0: { id: W.PLUGIN_ID } } }))
})

test("taskbar hides only while the widget is on a bar (its switch is the way back)", () => {
  assert.strictEqual(W.taskbarShown(true, true), true)
  assert.strictEqual(W.taskbarShown(undefined, true), true)
  assert.strictEqual(W.taskbarShown(false, true), false)
  assert.strictEqual(W.taskbarShown(false, false), true, "no widget anywhere: never hidden")
  assert.strictEqual(W.taskbarShown(true, false), true)
})

test("top-bar widget: status line", () => {
  assert.strictEqual(W.status(false, true), "Taskbar hidden")
  assert.strictEqual(W.status(true, false), "Taskbar shown")
  assert.ok(/bottom/.test(W.status(true, true)))
})

test("top-bar widget: its choices are the settings' own values", () => {
  const values = (list) => list.map((choice) => choice.value)
  assert.deepStrictEqual(values(W.WINDOWS), M.SETTINGS.windows.choices)
  assert.deepStrictEqual(values(W.COMBINE), M.SETTINGS.combine.choices)
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  const iconStyles = JSON.parse(service.match(/iconStyle: \{ default: "color", choices: (\[[^\]]*\])/)[1])
  assert.deepStrictEqual(values(W.ICON_STYLES), iconStyles)
  for (const list of [W.WINDOWS, W.COMBINE, W.ICON_STYLES]) {
    for (const choice of list) assert.ok(typeof choice.label === "string" && choice.label !== "")
  }
})

test("the bar option visible exists and defaults to shown", () => {
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  assert.ok(/\n    visible: \{ default: true \},/.test(service))
  assert.ok(/visible: !!bar && bar\.taskbarShown/.test(require("fs").readFileSync(path.join(__dirname, "..", "src", "BarWindow.qml"), "utf8")))
})

test("manifest: the widget is optional and the service is still its own kind", () => {
  const manifest = JSON.parse(require("fs").readFileSync(path.join(__dirname, "..", "manifest.json"), "utf8"))
  assert.deepStrictEqual(manifest.kinds, ["service", "bar-widget"])
  assert.strictEqual(manifest.id, W.PLUGIN_ID)
  assert.strictEqual(manifest.entryPoints.service, "src/Service.qml")
  assert.strictEqual(manifest.entryPoints.barWidget, "src/BarWidget.qml")
  // Each entry point is a file in the repo, and never reaches outside the
  // plugin's folder (Omarchy's validator refuses "..").
  for (const entry of Object.values(manifest.entryPoints)) {
    assert.ok(!entry.split("/").includes(".."), entry)
    assert.ok(require("fs").existsSync(path.join(__dirname, "..", entry)), entry)
  }
  assert.strictEqual(manifest.barWidget.allowMultiple, false)
  // Omarchy 4.5 shows a widget's own settings nowhere, so the icon's switch
  // is Transom's (topBarIcon), not a widget setting.
  assert.ok(!("schema" in manifest.barWidget) && !("defaults" in manifest.barWidget))
})

test("the bar option topBarIcon exists and defaults to shown (behaviour: tests/widget.test.sh)", () => {
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  assert.ok(/\n    topBarIcon: \{ default: true \},/.test(service))
})

test("Transom in shell.json's plugins list: ids or entries, unknown when unreadable", () => {
  assert.strictEqual(W.listedInPlugins([{ id: "x" }, { id: W.PLUGIN_ID }]), true)
  assert.strictEqual(W.listedInPlugins(["x", W.PLUGIN_ID]), true)
  assert.strictEqual(W.listedInPlugins([{ id: "x" }, null, 3]), false)
  assert.strictEqual(W.listedInPlugins([]), false)
  for (const odd of [null, undefined, "x", 3, {}]) assert.strictEqual(W.listedInPlugins(odd), null, JSON.stringify(odd))
  assert.strictEqual(W.listedInPlugins({ length: 1, 0: { id: W.PLUGIN_ID } }), true, "a Qt sequence")
})

// ------------------------------------------------------------ icon styles

const iconSettings = (extra) => Object.assign({
  iconStyle: "color", windowIconStyle: "color", iconStyleExceptions: [],
  iconStyleOn: { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: false }
}, extra)
const styles = (settings) => ["tray", "quickLaunch", "inactiveWindows", "activeWindow"].map((target) => IS.styleFor(settings, target, ["app"]))

test("icon styles: everything in color by default", () => {
  assert.deepStrictEqual(styles(iconSettings()), ["color", "color", "color", "color"])
})

test("icon styles: app icons and window icons are styled apart", () => {
  assert.deepStrictEqual(styles(iconSettings({ iconStyle: "themed" })), ["themed", "themed", "color", "color"])
  assert.deepStrictEqual(styles(iconSettings({ windowIconStyle: "themed" })), ["color", "color", "themed", "color"])
  assert.deepStrictEqual(styles(iconSettings({ iconStyle: "mono", windowIconStyle: "themed" })), ["mono", "mono", "themed", "color"])
})

test("icon styles: the focused window keeps its color unless activeWindow is on", () => {
  const on = { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: true }
  assert.deepStrictEqual(styles(iconSettings({ windowIconStyle: "mono", iconStyleOn: on })), ["color", "color", "mono", "mono"])
})

test("icon styles: tray or quick launch can stay in color alone", () => {
  const on = { tray: false, quickLaunch: true, inactiveWindows: false, activeWindow: false }
  assert.deepStrictEqual(styles(iconSettings({ iconStyle: "themed", iconStyleOn: on })), ["color", "themed", "color", "color"])
})

test("icon styles: exceptions stay in color in both sets", () => {
  const settings = iconSettings({ iconStyle: "themed", windowIconStyle: "mono", iconStyleExceptions: ["Spot"] })
  assert.strictEqual(IS.styleFor(settings, "tray", ["spotify"]), "color")
  assert.strictEqual(IS.styleFor(settings, "inactiveWindows", ["com.spotify.Client"]), "color")
  assert.strictEqual(IS.styleFor(settings, "inactiveWindows", ["firefox"]), "mono")
})

test("icon styles: 0.1.0's iconStyleOn.inactiveWindows still styles window buttons", () => {
  const legacy = (active) => iconSettings({ iconStyle: "themed", iconStyleOn: { tray: true, quickLaunch: true, inactiveWindows: true, activeWindow: active } })
  assert.deepStrictEqual(styles(legacy(false)), ["themed", "themed", "themed", "color"])
  assert.deepStrictEqual(styles(legacy(true)), ["themed", "themed", "themed", "themed"])
  assert.strictEqual(IS.windowStyle(legacy(false)), "themed", "the menus show what the buttons get")
  // activeWindow alone never styled anything a menu would show.
  assert.strictEqual(IS.styleFor(iconSettings({ iconStyle: "mono", iconStyleOn: { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: true } }), "activeWindow", []), "color")
})

test("icon styles: unknown styles and targets fall back safely", () => {
  assert.strictEqual(IS.styleFor(iconSettings({ iconStyle: "sparkly" }), "tray", []), "color")
  assert.strictEqual(IS.styleFor(iconSettings({ iconStyle: "mono" }), "", []), "mono", "no target: the app style")
  assert.strictEqual(IS.styleFor(iconSettings({ iconStyle: "mono" }), "constructor", []), "color")
})

test("icon styles: picking a window style clears the older setting", () => {
  const legacy = iconSettings({ iconStyle: "themed", iconStyleOn: { tray: true, quickLaunch: false, inactiveWindows: true, activeWindow: true } })
  const changes = IS.windowStyleChanges(legacy, "color")
  assert.ok("windowIconStyle" in changes && changes.windowIconStyle === undefined, "color removes the key")
  assert.deepStrictEqual(changes.iconStyleOn, { tray: true, quickLaunch: false, inactiveWindows: false, activeWindow: true })
  const after = iconSettings({ iconStyle: "themed", iconStyleOn: changes.iconStyleOn })
  assert.strictEqual(IS.windowStyle(after), "color")
  const plain = IS.windowStyleChanges(iconSettings(), "mono")
  assert.deepStrictEqual(Object.keys(plain), ["windowIconStyle"], "iconStyleOn is left alone when there's nothing to clear")
  assert.strictEqual(plain.windowIconStyle, "mono")
})

test("icon styles: keeping the focused window in color", () => {
  assert.strictEqual(IS.focusedColorChanges(iconSettings(), false).iconStyleOn.activeWindow, true)
  assert.strictEqual(IS.focusedColorChanges(iconSettings(), true).iconStyleOn.activeWindow, false)
  assert.strictEqual(IS.focusedColorChanges(iconSettings(), true).iconStyleOn.tray, true)
})

test("icon styles: both bar options offer the same styles as IconStyle.js", () => {
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  for (const option of ["iconStyle", "windowIconStyle"]) {
    const choices = JSON.parse(service.match(new RegExp("\\n    " + option + ': \\{ default: "color", choices: (\\[[^\\]]*\\])'))[1])
    assert.deepStrictEqual(choices, IS.STYLES, option)
  }
})

test("top-bar widget: theme color choices are iconTint's, and the slider fits any saved count", () => {
  const service = require("fs").readFileSync(path.join(__dirname, "..", "src", "Service.qml"), "utf8")
  const tints = JSON.parse(service.match(/iconTint: \{ default: "accent", choices: (\[[^\]]*\])/)[1])
  assert.deepStrictEqual(W.TINTS.map((choice) => choice.value), tints)
  assert.strictEqual(W.sliderMax(5), W.MAX_ICONS_SLIDER)
  assert.strictEqual(W.sliderMax(30), 30, "a larger saved value stretches the slider instead of being cut")
  assert.strictEqual(W.sliderMax("x"), W.MAX_ICONS_SLIDER)
  assert.ok(T.SETTINGS.maxIcons.max >= W.MAX_ICONS_SLIDER && T.SETTINGS.maxIcons.min === 0)
})

test("the widget counts itself from service, not the serviceReady binding (stale in onServiceChanged)", () => {
  const widget = require("fs").readFileSync(path.join(__dirname, "..", "src", "BarWidget.qml"), "utf8")
  const body = widget.match(/function syncCount\(\) \{([\s\S]*?)\n  \}/)[1]
  assert.ok(!body.includes("serviceReady"), "syncCount must not read serviceReady")
  assert.ok(body.includes("widgetCopies += 1"))
  assert.ok(/onServiceChanged: root\.syncCount\(\)/.test(widget))
})

test("order: keys named like Object's own properties sort as unknown, not first", () => {
  assert.deepStrictEqual(M.applyOrder(["b", "constructor", "a", "toString"], ["a", "b"]), ["a", "b", "constructor", "toString"])
})

test("drag: half a slot or more moves one place, less stays", () => {
  assert.strictEqual(R.dropIndex(0, 50, 100, 5), 1)
  assert.strictEqual(R.dropIndex(0, 49, 100, 5), 0)
  assert.strictEqual(R.dropIndex(2, -60, 100, 5), 1)
})

test("icon exceptions match any case on both sides", () => {
  const settings = { iconStyle: "mono", windowIconStyle: "mono", iconStyleExceptions: ["spot"],
    iconStyleOn: { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: false } }
  assert.strictEqual(IS.styleFor(settings, "tray", ["Spotify"]), "color")
  settings.iconStyleExceptions = ["SPOT"]
  assert.strictEqual(IS.styleFor(settings, "inactiveWindows", ["com.spotify.Client"]), "color")
})

test("tray names match the tooltip title alone too", () => {
  assert.ok(T.matches({ id: "item_7", title: "", tooltipTitle: "Discord" }, "discord"))
  assert.ok(!T.matches({ id: "item_7", title: "", tooltipTitle: "Discord" }, "slack"))
})

test("quick launch: a custom command never counts as the app it names", () => {
  const apps = [{ command: "google-chrome --app=x", app: "google-chrome" }, "foot"]
  assert.ok(!Q.isPinned(apps, "google-chrome"), "unpin must not remove a command entry")
  assert.ok(Q.isPinned(apps, "foot"))
})


test("a group's strip: live pictures for the first six cards only, icon and title for the rest", () => {
  assert.strictEqual(M.LIVE_PREVIEWS, 6)
  assert.deepStrictEqual([0, 5, 6, 20, -1].map(M.hasLivePreview), [true, true, false, false, false])
})

test("the release layout: widgets and sections only, never a setting's value (rule 7)", () => {
  const layout = D.layout()
  const read = S.readLayout(JSON.stringify(layout), ["left", "center", "right"])
  assert.deepStrictEqual(read.problems, [])
  assert.deepStrictEqual(read.layout.center.map((e) => e.id), ["tasks"])
  assert.deepStrictEqual(read.layout.right.map((e) => e.id), ["tray", "showdesktop"])
  for (const section of ["left", "center", "right"]) for (const entry of layout[section]) assert.deepStrictEqual(Object.keys(entry), ["id"], JSON.stringify(entry))
  assert.ok(!("bar" in layout))
  assert.notStrictEqual(D.layout(), D.layout(), "a fresh copy each time")
})

test("hosting: a summon's payload goes on the command line only when it's known display data", () => {
  assert.strictEqual(H.argvPayload("omarchy.wifiqr", '{"iface":"wlan0","ssid":"Home network"}'), "{}", "the network's name stays off argv")
  assert.strictEqual(H.argvPayload("omarchy.speedtest", '{"connection":"Home network"}'), "{}", "the speed test's too")
  assert.strictEqual(H.argvPayload("omarchy.some-new-panel", '{"x":"anything"}'), "{}", "and any panel not known to send display data")
  assert.strictEqual(H.argvPayload("omarchy.osd", '{"icon":"brightness","value":40}'), '{"icon":"brightness","value":40}')
  assert.strictEqual(H.argvPayload("omarchy.menu", '{"menu":"root"}'), '{"menu":"root"}')
  assert.strictEqual(H.argvPayload("omarchy.menu", ""), "{}")
  assert.strictEqual(H.argvPayload("constructor", '{"a":1}'), "{}", "no inherited key counts")
})

test("settings problems show values briefly, never a whole entry", () => {
  const ql = S.parse({ id: "quicklaunch", apps: ["foot", { name: "secret-token-in-a-name" }] }, Q.SETTINGS)
  assert.deepStrictEqual(ql.problems, ["apps skipped entry 2 (an object)"])
  const long = S.parse({ id: "tasks", combine: "x".repeat(80) }, M.SETTINGS)
  assert.ok(long.problems[0].length < 120 && long.problems[0].includes("…"), long.problems[0])
  const odd = S.parse({ id: "quicklaunch", apps: { command: "rm -rf ~/x" } }, Q.SETTINGS)
  assert.ok(odd.problems.every((p) => !p.includes("rm ")), JSON.stringify(odd.problems))
})

test("reading transom.json: a __proto__ key is kept as a key, through a copy (a save)", () => {
  const read = S.readLayout('{"__proto__":{"x":1},"center":[{"id":"tasks"}]}', ["left", "center", "right"])
  assert.strictEqual(Object.getPrototypeOf(read.layout), Object.prototype)
  assert.ok(JSON.parse(JSON.stringify(read.layout)).hasOwnProperty("__proto__"))
})

test("tray menus: at most MENU_ROWS entries of a level drawn, the rest counted", () => {
  const many = Array.from({ length: 5000 }, (_, i) => ({ text: "e" + i }))
  const shown = T.menuRows(many)
  assert.strictEqual(shown.rows.length, T.MENU_ROWS)
  assert.strictEqual(shown.more, 5000 - T.MENU_ROWS)
  assert.strictEqual(shown.rows[0].text, "e0", "the first ones, in order")
  assert.deepStrictEqual(T.menuRows([{ text: "a" }, { text: "b" }]), { rows: [{ text: "a" }, { text: "b" }], more: 0 })
  assert.deepStrictEqual(T.menuRows({ length: 1, 0: "x" }).rows, ["x"], "a Qt list isn't an array")
  for (const none of [null, undefined, "abc", {}]) assert.deepStrictEqual(T.menuRows(none), { rows: [], more: 0 })
  assert.ok(T.MENU_DEPTH >= 4 && T.MENU_DEPTH <= 16)
})

test("hosting: never Transom's own widget, on its own bar it would hide its way back (R1-H3)", () => {
  const catalogue = {
    "omarchy.network": { metadata: { displayName: "Network", firstParty: true } },
    "omarchy.tray": { metadata: { displayName: "Tray", firstParty: true } },
    "io.github.cwilliams5.transom": { metadata: { displayName: "Transom", firstParty: false } },
    "io.github.cwilliams5.locus": { metadata: { displayName: "Locus", firstParty: false } },
    "omarchy.clock": { metadata: { displayName: "Clock", firstParty: true } }
  }
  assert.strictEqual(H.OWN_ID, W.PLUGIN_ID)
  assert.ok(!H.canHost(W.PLUGIN_ID, catalogue))
  assert.ok(H.canHost("omarchy.network", catalogue))
  assert.ok(!H.canHost("io.github.cwilliams5.locus", catalogue), "another plugin's widget isn't hosted, even typed into transom.json (it would reach Transom's service)")
  assert.ok(!H.canHost("x.y", { "x.y": { component: {} } }), "...nor one with no metadata saying it's Omarchy's")
  for (const odd of ["constructor", "toString", "", "omarchy.nope"]) assert.ok(!H.canHost(odd, catalogue), odd)
  assert.ok(!H.canHost("omarchy.network", null))
  assert.deepStrictEqual(H.menuList(catalogue).map((widget) => widget.id), ["omarchy.clock", "omarchy.network"],
    "the menu offers Omarchy's own, sorted by name, without its tray")
  assert.deepStrictEqual(H.menuList(null), [])
  const withServices = Object.assign({}, catalogue, {
    "omarchy.media": { metadata: { displayName: "Media", firstParty: true } },
    "omarchy.indicators": { metadata: { displayName: "Indicators", firstParty: true } }
  })
  assert.deepStrictEqual(H.menuList(withServices).map((widget) => widget.id), ["omarchy.clock", "omarchy.network"],
    "Media and Indicators need Omarchy's bar services, so they aren't offered (R2-M4)")
  assert.ok(H.canHost("omarchy.indicators", withServices), "...but one already in transom.json still loads")
})

test("hosting: where Omarchy's own bar has a widget, and one it hasn't built", () => {
  const clock = { id: "omarchy.clock" }
  assert.strictEqual(H.topBarPlace({ right: [{ id: "omarchy.tray" }], tray: [clock] }, "omarchy.clock"), "drawer")
  assert.strictEqual(H.topBarPlace({ right: ["omarchy.clock"], tray: [] }, "omarchy.clock"), "bar", "an entry can be a bare id")
  assert.strictEqual(H.topBarPlace({ tray: ["omarchy.clock"] }, "omarchy.clock"), "drawer")
  assert.strictEqual(H.topBarPlace({ left: [clock], tray: [clock] }, "omarchy.clock"), "bar",
    "Omarchy takes the first copy off, so a second one means the drawer's isn't ours to remove")
  assert.strictEqual(H.topBarPlace({ tray: [clock, clock] }, "omarchy.clock"), "bar")
  assert.strictEqual(H.topBarPlace({ tray: { length: 1, 0: clock } }, "omarchy.clock"), "drawer", "a Qt list isn't an array")
  for (const none of [null, undefined, {}, { tray: "omarchy.clock" }, { tray: [null, {}, 3] }, { tray: [{ id: "omarchy.power" }] }])
    assert.strictEqual(H.topBarPlace(none, "omarchy.clock"), "")
  assert.strictEqual(H.topBarPlace({ tray: [{}] }, ""), "", "an entry with no id is no match for no id")

  const widgets = { "omarchy.clock": { component: null, metadata: { firstParty: true } }, "omarchy.power": { component: {}, metadata: { firstParty: true } } }
  assert.ok(H.needsDrawer("omarchy.clock", widgets, { right: [] }))
  assert.ok(!H.needsDrawer("omarchy.clock", widgets, { tray: [clock] }), "in the layout and no component yet: still being built")
  assert.ok(!H.needsDrawer("omarchy.power", widgets, {}), "built (Omarchy 4.5 builds them all)")
  for (const odd of ["omarchy.nope", "constructor", "", H.OWN_ID]) assert.ok(!H.needsDrawer(odd, widgets, {}), odd)
  assert.ok(!H.needsDrawer("omarchy.clock", null, {}))
})

test("ghost windows: Quickshell's windows Hyprland's own list doesn't have", () => {
  const reply = JSON.stringify([{ address: "0x55fb6fe93430" }, { address: "0x55FB7020ABE0" }])
  assert.deepStrictEqual(M.ghosts(["0x55fb6fe93430", "55fb73e80950", "0x55fb7020abe0"], reply), ["0x55fb73e80950"],
    "the one Hyprland doesn't list (Quickshell's form without 0x, Hyprland's in capitals)")
  assert.deepStrictEqual(M.ghosts(["0x1", "0x1"], "[]"), ["0x1"], "no windows at all is an answer; each address once")
  assert.deepStrictEqual(M.ghosts({ length: 1, 0: "0x2" }, "[]"), ["0x2"], "a Qt list isn't an array")
  assert.deepStrictEqual(M.ghosts([], reply), [], "a window that opened after the question isn't judged")
  for (const failed of ["hyprctl: couldn't connect", "", "{}", "[{}]", '[{"address": 5}]', '[{"address": "nope"}]', "null"])
    assert.strictEqual(M.ghosts(["0x1"], failed), null, "a failed query is no answer: " + failed)
})

test("hosting: Omarchy's Agents widget is never hosted (its copy would ignore the top bar's provider choices)", () => {
  const catalogue = { "omarchy.agents": { metadata: { displayName: "Agents", firstParty: true } }, "omarchy.clock": { metadata: { displayName: "Clock", firstParty: true } } }
  assert.ok(!H.canHost("omarchy.agents", catalogue), "not even typed into transom.json")
  assert.deepStrictEqual(H.menuList(catalogue).map((widget) => widget.id), ["omarchy.clock"])
})

test("hosting: only an entry Transom marked, the drawer's only copy, is Transom's to take out", () => {
  const mark = { placedBy: H.OWN_ID }
  assert.ok(H.placedHere({ tray: [{ id: "omarchy.clock", ...mark }] }, "omarchy.clock"))
  assert.ok(!H.placedHere({ tray: [{ id: "omarchy.clock" }] }, "omarchy.clock"), "no mark: the user's")
  assert.ok(!H.placedHere({ tray: ["omarchy.clock"] }, "omarchy.clock"), "a bare id: the user's")
  assert.ok(!H.placedHere({ tray: [{ id: "omarchy.clock", placedBy: "someone.else" }] }, "omarchy.clock"))
  assert.ok(!H.placedHere({ left: [{ id: "omarchy.clock", ...mark }] }, "omarchy.clock"), "moved onto the bar")
  assert.ok(!H.placedHere({ left: [{ id: "omarchy.clock" }], tray: [{ id: "omarchy.clock", ...mark }] }, "omarchy.clock"),
    "a copy on show too: Omarchy would take that one")
  assert.ok(!H.placedHere({ tray: [{ id: "omarchy.power", ...mark }] }, "omarchy.clock"))
  assert.ok(!H.placedHere(null, "omarchy.clock"))
  assert.strictEqual(H.MARK, "placedBy")
})

test("the settings' text: a lone surrogate stays escaped (Qt's JSON.stringify leaves it raw, and UTF-8 can't hold it)", () => {
  const lone = String.fromCharCode(0xd800)
  const raw = '{"a":"x' + lone + 'y\ud83d\ude00' + String.fromCharCode(0xdfff) + '"}'
  const text = S.escapeLoneSurrogates(raw)
  assert.ok(!/[\ud800-\udbff](?![\udc00-\udfff])|(?<![\ud800-\udbff])[\udc00-\udfff]/.test(text), "no lone surrogate left")
  assert.strictEqual(JSON.parse(text).a, "x" + lone + "y\ud83d\ude00" + String.fromCharCode(0xdfff), "the same value")
  assert.strictEqual(S.utf8Length(text), Buffer.byteLength(text, "utf8"), "counted as written")
  assert.strictEqual(S.escapeLoneSurrogates("plain é \ud83d\ude00"), "plain é \ud83d\ude00", "pairs and the rest as they are")
  assert.strictEqual(S.toText({ a: 1 }), '{\n  "a": 1\n}\n')
})

test("hosting: what a menu row says, and a list of ids with one in or out", () => {
  assert.strictEqual(H.rowNote(false, true, false, ""), "adds to the drawer")
  assert.strictEqual(H.rowNote(false, true, true, ""), "adds to the drawer", "taken off again, it can be asked for again")
  assert.strictEqual(H.rowNote(true, true, false, ""), "blank, click to fix")
  assert.strictEqual(H.rowNote(true, true, true, ""), "blank, not added")
  assert.strictEqual(H.rowNote(true, false, true, "drawer"), "top bar's drawer")
  assert.strictEqual(H.rowNote(false, false, false, "bar"), "top bar")
  assert.strictEqual(H.rowNote(true, false, false, ""), "")
  assert.deepStrictEqual(H.withId([], "a", true), ["a"])
  assert.deepStrictEqual(H.withId(["a", "b"], "a", true), ["b", "a"], "never twice")
  assert.deepStrictEqual(H.withId(["a", "b"], "a", false), ["b"])
  assert.deepStrictEqual(H.withId(null, "a", false), [])
})

test("a file broken at start-up runs on the defaults minus closing and launching (R2-L4)", () => {
  const sections = ["left", "center", "right"]
  const defaults = { left: [], center: [{ id: "tasks", middleClick: "close" }], right: [{ id: "tray", replaceLeftClick: true }, { id: "showdesktop" }] }
  const safe = S.safeLayout(defaults, sections)
  assert.strictEqual(safe.center[0].middleClick, "nothing")
  assert.strictEqual(safe.right[0].replaceLeftClick, false)
  assert.strictEqual(defaults.center[0].middleClick, "close", "the defaults themselves are untouched")
  assert.deepStrictEqual(S.safeLayout(null, sections), {})
})

test("reading transom.json: what's kept, what's a problem (R1-H4)", () => {
  const sections = ["left", "center", "right"]
  const good = S.readLayout(JSON.stringify({ bar: { locked: true }, _note: "mine", left: [], center: [{ id: "tasks" }], right: [{ id: "tray" }] }), sections)
  assert.deepStrictEqual(good.problems, [])
  assert.strictEqual(good.layout._note, "mine", "unknown top-level keys survive, so a save keeps them")
  assert.deepStrictEqual(good.layout.right, [{ id: "tray" }])
  assert.deepStrictEqual(S.readLayout("{}", sections).layout, { left: [], center: [], right: [] }, "missing sections are empty, not problems")
  for (const text of ["{,", "", "[]", "null", "3"]) {
    const read = S.readLayout(text, sections)
    assert.strictEqual(read.layout, null, text)
    assert.strictEqual(read.problems.length, 1, text)
  }
  const odd = S.readLayout(JSON.stringify({ bar: [], left: {}, right: [{ id: "tray" }, { x: 1 }, null, { id: "" }] }), sections)
  assert.deepStrictEqual(odd.problems, ['"bar" must be an object', '"left" must be a list', '"right" has 3 entries without an "id"'])
  assert.deepStrictEqual(odd.layout.right, [{ id: "tray" }], "what could be read is still shown")
  const proto = S.readLayout('{"__proto__": {"x": 1}, "right": []}', sections)
  assert.strictEqual(Object.getPrototypeOf(proto.layout), Object.prototype, "a __proto__ key can't change the layout's prototype")
})

test("a screen with no bar: its windows show on the bars there are, even after its workspace is dropped (R2-L5)", () => {
  // Minimized from workspace 3, which Hyprland has since dropped: remembered as barless.
  assert.ok(M.belongsTo(minimizedFrom(3), view({ workspaceId: 1, knownWorkspaces: [1], barlessWorkspaces: [3] })))
  // Open windows on the bar-less screen's workspace.
  const there = win({ workspaceId: 4, workspaceName: "4" })
  assert.ok(M.belongsTo(there, view({ workspaceId: 1, barlessActive: [4] })), "workspace mode: the workspace it shows")
  assert.ok(!M.belongsTo(there, view({ workspaceId: 1, barlessActive: [5] })), "...not its other workspaces")
  assert.ok(M.belongsTo(there, view({ mode: "monitor", monitorWorkspaces: [1], barlessWorkspaces: [4, 5] })), "monitor mode: all of them")
  assert.ok(!M.belongsTo(there, view({ workspaceId: 1 })), "every screen with a bar: unchanged")
})

test("maximized means Hyprland's fullscreen mode 1 only (rule 10)", () => {
  assert.ok(M.isMaximizedIpc({ fullscreen: 1 }))
  assert.ok(!M.isMaximizedIpc({ fullscreen: 2 }), "real fullscreen isn't")
  assert.ok(!M.isMaximizedIpc({ fullscreen: 0 }) && !M.isMaximizedIpc(null))
})

test("show desktop brings back only its own windows: still minimized, from here (R1-L1)", () => {
  assert.ok(M.restorable(minimizedFrom(1), 1))
  assert.ok(!M.restorable(minimizedFrom(3), 1), "an address reused by a window minimized elsewhere")
  assert.ok(!M.restorable(win({ workspaceId: 1, workspaceName: "1", tags: ["omarchy-minimized-from-1"] }), 1), "not minimized any more")
  assert.ok(!M.restorable(null, 1))
})

test("a click on the active window minimizes it, Windows-style, unless the pointer just focused it on its way down", () => {
  assert.strictEqual(M.SETTINGS.activeClick.default, "minimize")
  const t = 100000
  assert.ok(M.activeClickMinimizes("minimize", t - 5000, t), "active long before the pointer reached the bar")
  assert.ok(!M.activeClickMinimizes("minimize", t - 300, t), "focused 0.3 s before reaching the bar (focus follows mouse)")
  assert.ok(M.activeClickMinimizes("minimize", t - M.APPROACH_MS, t), "exactly the approach time: minimizes")
  assert.ok(M.activeClickMinimizes("minimize", t + 2000, t), "became active after reaching the bar (a key, a new window)")
  assert.ok(M.activeClickMinimizes("minimize", 0, 0), "nothing known: minimizes")
  assert.ok(!M.activeClickMinimizes("nothing", t - 5000, t), "activeClick: nothing")
  assert.ok(M.activeClickMinimizes("minimize", t - 300, t, t - 300), "the guard held back one click already: the next one minimizes")
  assert.ok(!M.activeClickMinimizes("minimize", t - 300, t, t - 9000), "...but not for a window focused since")
  assert.ok(!M.activeClickMinimizes("nothing", t - 300, t, t - 300), "...and never with activeClick: nothing")
})

test("no request to Hyprland is k * 1023 bytes long (it would freeze until hyprctl gives up)", () => {
  assert.strictEqual(M.padRequest("x".repeat(1017)), "x".repeat(1017) + " ", "the space moves it off 1023")
  assert.strictEqual(M.padRequest("x".repeat(1016)), "x".repeat(1016))
  assert.strictEqual(M.padRequest("x".repeat(2040)), "x".repeat(2040) + " ")
  // The real chunks, both kinds, through every length around 1023 and 2046:
  // none lands there, and some needed the space.
  for (const keep of [true, false]) {
    let padded = 0
    for (let n = 900; n <= 2100; n++) {
      const chunk = M.dispatchChunk(["x".repeat(n)], keep)
      assert.notStrictEqual((6 + chunk.length) % 1023, 0, n + " bytes of step, pointer kept: " + keep)
      if (chunk.endsWith(" ")) padded++
    }
    assert.ok(padded >= 1, "the boundary was reached (pointer kept: " + keep + ")")
  }
  // Show desktop's restore, for every window count up to 80, both chunks.
  for (let n = 1; n <= 80; n++) {
    const steps = []
    for (let i = 0; i < n; i++) {
      const t = 'window = "address:0x' + (0x5564d7a66bb0 + i * 0x1000).toString(16) + '"'
      steps.push('hl.dsp.window.set_prop({ prop = "no_anim", value = "1", ' + t + " })", 'hl.dsp.window.move({ workspace = "3", ' + t + " })")
    }
    for (const keep of [true, false]) {
      const chunk = M.dispatchChunk(steps, keep)
      assert.notStrictEqual((6 + chunk.length) % 1023, 0, n + " windows")
    }
  }
})

test("bar clicks keep the pointer where it is, as Latch does: off for exactly those steps, then the user's value back", () => {
  const steps = ['hl.dsp.focus({ window = "address:0x1" })', 'hl.dsp.window.alter_zorder({ mode = "top", window = "address:0x1" })']
  const kept = M.dispatchChunk(steps, true)
  const save = kept.indexOf('hl.get_config("cursor.no_warps")')
  const off = kept.indexOf("no_warps = true, warp_on_change_workspace = 0")
  const first = kept.indexOf(steps[0])
  const last = kept.indexOf(steps[1])
  const back = kept.indexOf("no_warps = w, warp_on_change_workspace = c")
  assert.ok(save >= 0 && save < off && off < first && first < last && last < back, "save, off, the steps, then restore")
  assert.strictEqual((kept.match(/pcall\(function\(\) hl\.dispatch\(/g) || []).length, 2, "each step on its own: one failing can't skip the restore")
  const moved = M.dispatchChunk(steps, false)
  assert.ok(!moved.includes("no_warps"), "pointerToWindow on: Hyprland's own behaviour")
  assert.ok(moved.includes(steps[0]) && moved.includes(steps[1]))
  assert.strictEqual(M.dispatchChunk([], true).includes("hl.dispatch"), false)
})

if (failures) {
  console.log("\n" + failures + " failed")
  process.exit(1)
}
console.log("\nall passed")
