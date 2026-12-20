import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.Commons
import qs.Commons as Commons
import "../Reorder.js" as Reorder
import "../Settings.js" as Settings
import "../TrayModel.js" as TrayModel
import "../TasksModel.js" as TasksModel
import "../IconSource.js" as IconSource
import "../ui"

// A Windows-style system tray: the icons apps publish while running in the
// background (Steam, Discord, Notion, Chrome with "continue running"...),
// over Linux's StatusNotifierItem protocol, which Quickshell's SystemTray
// reads.
//
//   left click    the app's own action; if it does nothing, bring its window
//                 forward or start it, Windows-style (see leftClick)
//   middle click  its secondary action
//   right click   its menu, drawn here in the theme's style, plus our own
//                 Pin/Unpin and Hide rows
//   scroll        passed to the app (some use it, e.g. volume)
//   drag          reorder the icons on the bar (the order setting)
//
// Icons sit in the order setting (set by dragging). Pinned ones always stay
// on the bar; the rest fill up to maxIcons, and the unpinned icons last in
// the order wait behind a "^" button in a flyout. Icons an Omarchy widget already
// shows (Superwhisper's, with its widget on a bar) are left out, as Omarchy's
// own tray does. Settings: TrayModel.SETTINGS and the README.
Item {
  id: tray

  // Set by the bottom bar (BarWindow.qml).
  property var bar: null
  property var panel: null
  property var settings: ({})

  readonly property var parsedSettings: Settings.parse(settings, TrayModel.SETTINGS)
  readonly property var cfg: parsedSettings.settings

  onParsedSettingsChanged: {
    var problems = parsedSettings.problems
    for (var i = 0; i < problems.length; i++) console.warn("transom: tray setting ignored: " + problems[i])
  }

  // ---------------------------------------------------------------- icons

  // Every app icon that wants to be seen. Passive ones are asking not to be.
  readonly property var items: {
    var values = SystemTray.items.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      if (values[i].status !== Status.Passive) out.push(values[i])
    }
    return out
  }

  // The top bar's layout and this bar's (only the widgets switched on), to
  // spot icons a widget stands in for.
  readonly property var layouts: bar ? [bar.topBarLayout, bar.shownLayout] : []

  // { bar: [items], overflow: [items] }
  readonly property var arranged: {
    var icons = tray.items.map(function(item, index) {
      return { key: index, id: String(item.id || ""), title: String(item.title || ""), tooltipTitle: String(item.tooltipTitle || "") }
    })
    var result = TrayModel.arrange(icons, tray.cfg, tray.layouts)
    return {
      bar: result.bar.map(function(key) { return tray.items[key] }),
      overflow: result.overflow.map(function(key) { return tray.items[key] })
    }
  }

  readonly property bool hasOverflow: arranged.overflow.length > 0
  readonly property int slot: Style.bar.iconSlot
  readonly property int iconSize: Style.space(cfg.iconSize)
  readonly property color foreground: bar ? bar.barForeground : Commons.Color.foreground

  implicitWidth: (hasOverflow ? slot : 0) + arranged.bar.length * slot
  implicitHeight: bar ? bar.barSize : 26

  function nameOf(item) {
    return TrayModel.nameFor({ id: String(item.id || ""), title: String(item.title || ""), tooltipTitle: String(item.tooltipTitle || "") })
  }

  // ------------------------------------------------------------- clicks

  function clicked(button, which) {
    var item = button.trayItem
    if (!item) return
    tooltip.hide()
    // An icon in the flyout opens its menu from the "^" button instead,
    // since the flyout closes.
    var anchor = button.inFlyout ? overflowButton : button
    if (which === Qt.RightButton) {
      tray.openMenu(item, anchor)
      return
    }
    tray.closePopups()
    if (which === Qt.MiddleButton) {
      console.log("transom: tray secondary action for " + tray.nameOf(item))
      item.secondaryActivate()
    } else {
      tray.leftClick(item, anchor)
    }
  }

  // A left click. Each app decides what a click on its icon does; some do
  // something real (Discord toggles its window, Flameshot takes a
  // screenshot), others nothing at all (Chrome, Notion), and some icons are
  // only a menu. So the app goes first, and the tray steps in only if
  // nothing happened, Windows-style:
  //   1. the click goes to the app
  //   2. replaceLeftClickWaitMs later, if the app's windows or focus changed,
  //      the app handled it: done
  //   3. otherwise bring its window forward (restoring a minimized one),
  //      else start it from its launcher (a running single-instance app
  //      shows its window), else open its menu
  // replaceLeftClick: false, or the app in nativeClick, skips 2 and 3.
  // The app's windows are found through its launcher, in Hyprland's window
  // list as the shell has it (appView), at the moment: nothing to run and
  // nothing to wait for, so no answer can come late.
  function leftClick(item, anchor) {
    var icon = tray.iconOf(item)
    var name = tray.nameOf(item)
    // An icon that says it is only a menu: the menu is the app's own answer.
    if (item.onlyMenu && item.hasMenu) {
      tray.openMenu(item, anchor)
      return
    }
    if (TrayModel.clickIsNative(icon, tray.cfg)) {
      console.log("transom: tray " + name + " -> its own click only")
      item.activate()
      return
    }
    // One click is judged at a time; another meanwhile goes to its app only.
    if (clickTimer.running) {
      console.log("transom: tray " + name + " -> its own click (another is being judged)")
      item.activate()
      return
    }
    tray.clickItem = item
    tray.clickAnchor = anchor
    tray.clickBefore = tray.appView(item)
    // Which of the app's windows was used last comes from the window data
    // (focusHistoryID), which Quickshell only updates on a refresh: ask for
    // one now, so the view after the click has it fresh.
    Hyprland.refreshToplevels()
    console.log("transom: tray " + name + " -> its own click first")
    item.activate()
    clickTimer.interval = tray.cfg.replaceLeftClickWaitMs
    clickTimer.restart()
  }

  property var clickItem: null
  property Item clickAnchor: null
  property var clickBefore: null

  Timer {
    id: clickTimer
    onTriggered: if (tray.clickItem) tray.stepIn(tray.appView(tray.clickItem))
  }

  // Step 3, once the app has had its chance.
  function stepIn(after) {
    var item = tray.clickItem
    var anchor = tray.clickAnchor
    tray.clickItem = null
    if (!item) return
    var entry = tray.entryForIcon(item)
    var plan = TrayModel.afterClick(tray.clickBefore, after, { hasLauncher: !!entry, hasMenu: item.hasMenu })
    console.log("transom: tray " + tray.nameOf(item) + " -> " + (plan === "app" ? "the app handled it" : plan))
    if (plan === "focus") tray.bar.focusWindow(after.window)
    else if (plan === "restore") tray.bar.restoreWindow(after.window,
      tray.cfg.restoreTo === "origin" && after.minimizedFrom >= 1 ? after.minimizedFrom : tray.workspaceId)
    else if (plan === "launch") tray.bar.launchEntry(entry)
    else if (plan === "menu") tray.openMenu(item, anchor)
  }

  // The app's view right now (TrayModel.appView): its windows by the
  // classes its launcher names, the one a click would bring forward, the
  // focused one.
  function appView(item) {
    var names = TrayModel.iconNames(tray.iconOf(item))
    var classes = TrayModel.appClasses(tray.entryForIcon(item), names)
    // A loop, not map(): Quickshell's lists aren't JS arrays (rule 11).
    var list = tray.bar ? tray.bar.toplevels : Hyprland.toplevels.values
    var windows = []
    for (var i = 0; i < list.length; i++) {
      var toplevel = list[i]
      var window = TasksModel.describe(toplevel)
      var ipc = toplevel.lastIpcObject || {}
      windows.push({
        address: window.address,
        appId: toplevel.wayland && toplevel.wayland.appId ? String(toplevel.wayland.appId) : String(ipc.class || ipc.initialClass || ""),
        focusHistoryID: ipc.focusHistoryID,
        workspaceName: window.workspaceName,
        minimizedFrom: TasksModel.minimizedFrom(window.tags),
        mapped: window.mapped,
        hidden: window.hidden
      })
    }
    var active = Hyprland.activeToplevel ? TasksModel.normalizeAddress(Hyprland.activeToplevel.address) : ""
    return TrayModel.appView(classes, windows, active)
  }

  // Read at load, so the desktop entries are scanned before the first click.
  readonly property var desktopEntries: DesktopEntries.applications.values

  // The app's launcher (TrayModel.findEntry): an entry whose id, window
  // class, display name or the last part of its id is a name the icon goes
  // by ("Google Chrome" finds google-chrome, "Claude" com.anthropic.Claude).
  function entryForIcon(item) {
    return TrayModel.findEntry(TrayModel.iconNames(tray.iconOf(item)), tray.desktopEntries)
  }

  readonly property var monitor: panel ? Hyprland.monitorFor(panel.screen) : null
  readonly property int workspaceId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1

  // The icon as TrayModel sees it.
  // An icon's own picture by theme name only (IconSource.trayIcon: never a
  // file the app names over D-Bus).
  function ownIcon(item) {
    return IconSource.trayIcon(item.icon, function(name) { return Quickshell.iconPath(name, true) })
  }
  // The launcher's icon, for an icon whose own the theme lacks: found by id
  // and title only, so a tooltip that changes (progress, status) doesn't
  // search every launcher again.
  function launcherIcon(id, title) {
    var entry = TrayModel.findEntry(TrayModel.iconNames({ id: String(id || ""), title: String(title || ""), tooltipTitle: "" }), tray.desktopEntries)
    return entry && entry.icon ? String(entry.icon) : ""
  }

  function iconOf(item) {
    return { id: String(item.id || ""), title: String(item.title || ""), tooltipTitle: String(item.tooltipTitle || "") }
  }

  // Pins, hidden names and order change on the lists as the file has them
  // when saved, not as the bar shows them (Settings.listEdit, rule 19).
  function togglePin(item) {
    var icon = tray.iconOf(item)
    var on = !TrayModel.listed(icon, tray.cfg.pinned)
    tray.bar.updateWidget("tray", { pinned: Settings.listEdit(TrayModel.SETTINGS, "pinned", function(pinned) { return TrayModel.withPin(icon, pinned, on) }) })
  }

  function hideIcon(item) {
    var name = tray.nameOf(item)
    if (!name || tray.cfg.hidden.indexOf(name) >= 0) return
    tray.bar.updateWidget("tray", { hidden: Settings.listEdit(TrayModel.SETTINGS, "hidden", function(hidden) {
      return hidden.indexOf(name) < 0 ? hidden.concat([name]) : hidden
    }) })
  }

  // The bar calls this to close our popups when another widget opens one.
  function closePopups() {
    tray.menuOpen = false
    tray.flyoutOpen = false
  }

  // Whether one of its popups is open (the bar stays up while one is).
  readonly property bool popupVisible: flyout.open || menuPopup.open

  // ------------------------------------------------------------- the row

  Row {
    height: parent.height

    Item {
      id: overflowButton

      readonly property string tipText: tray.arranged.overflow.length === 1
        ? "1 more icon" : tray.arranged.overflow.length + " more icons"

      visible: tray.hasOverflow
      width: visible ? tray.slot : 0
      height: parent.height

      Rectangle {
        anchors.fill: parent
        anchors.topMargin: Style.spacing.xxs
        anchors.bottomMargin: Style.spacing.xxs
        radius: Style.cornerRadius
        color: tray.flyoutOpen ? Style.selectedFill : overflowMouse.containsMouse ? Style.hoverFill : "transparent"
      }

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        // Nerd Font chevrons: up when closed, down when open (Windows' ^).
        text: tray.flyoutOpen ? "" : ""
        color: tray.foreground
        font.family: tray.bar ? tray.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      MouseArea {
        id: overflowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (tray.cfg.tooltip) tooltip.hovered(overflowButton, containsMouse)
        onClicked: {
          tooltip.hide()
          var opening = !tray.flyoutOpen
          tray.closePopups()
          if (opening) {
            if (tray.bar) tray.bar.claimPopup(tray)
            tray.flyoutOpen = true
          }
        }
      }
    }

    Repeater {
      id: barButtons
      model: tray.arranged.bar
      delegate: TrayButton {
        required property var modelData
        required property int index
        trayItem: modelData
        barIndex: index
        height: tray.height
      }
    }
  }

  // ------------------------------------------------------------- flyout

  property bool flyoutOpen: false
  onHasOverflowChanged: if (!hasOverflow) flyoutOpen = false

  AnchoredPopup {
    id: flyout
    target: overflowButton
    open: tray.flyoutOpen && tray.hasOverflow
    onOutsideClicked: tray.flyoutOpen = false

    MenuCard {
      readonly property int columns: Math.max(1, Math.min(5, tray.arranged.overflow.length))
      contentWidth: columns * tray.slot

      Grid {
        columns: parent ? Math.max(1, Math.min(5, tray.arranged.overflow.length)) : 1

        Repeater {
          model: tray.arranged.overflow
          delegate: TrayButton {
            required property var modelData
            trayItem: modelData
            inFlyout: true
            height: tray.slot
          }
        }
      }
    }
  }

  // --------------------------------------------------------------- menu

  // The app's menu (DBusMenu), drawn in our own popup. Qt's native menus
  // can't open in Omarchy's shell, so submenus open in place, with a back
  // row on top: each level keeps its own QsMenuOpener, deepest destroyed
  // first (a child entry belongs to its parent's model). Same approach as
  // Omarchy's tray widget.
  property var menuItem: null
  property bool menuOpen: false
  property var submenuStack: []
  readonly property int submenuDepth: submenuStack.length
  readonly property string currentTitle: submenuDepth > 0 ? submenuStack[submenuDepth - 1].title : ""
  readonly property var currentEntries: submenuDepth > 0 ? submenuStack[submenuDepth - 1].opener.children : rootOpener.children
  // What's drawn of it: its first MENU_ROWS entries, worked out once a
  // burst of changes has landed (Qt.callLater), not at each: Quickshell
  // adds a menu's entries one at a time, and anything rebuilt or made per
  // entry made a big menu cost far more than its rows as it filled. The
  // rows are a plain list of at most that many, so the Repeater makes no
  // more than that, however many the app sends.
  property var shownEntries: []
  function showEntries() {
    tray.shownEntries = TrayModel.shownEntries(tray.currentEntries && tray.currentEntries.values ? tray.currentEntries.values : [])
  }
  onCurrentEntriesChanged: Qt.callLater(tray.showEntries)
  Connections {
    target: tray.currentEntries
    function onValuesChanged() { Qt.callLater(tray.showEntries) }
  }
  // How many of its entries aren't drawn.
  readonly property int menuMore: Math.max(0, (currentEntries && currentEntries.values ? currentEntries.values.length : 0) - TrayModel.MENU_ROWS)
  readonly property string menuAppTitle: menuItem ? String(menuItem.title || menuItem.id || "").toLowerCase() : ""
  readonly property bool checkColumn: {
    var values = shownEntries
    for (var i = 0; i < values.length; i++) {
      if (values[i].buttonType !== QsMenuButtonType.None) return true
    }
    return false
  }

  // Changing level swaps the rows under a pointer that hasn't moved; ignore
  // clicks for a beat so a double click doesn't fire the row that lands
  // there.
  property bool menuSettling: false

  QsMenuOpener {
    id: rootOpener
    menu: tray.menuItem ? tray.menuItem.menu : null
  }

  Component {
    id: openerComponent
    QsMenuOpener {}
  }

  Timer {
    id: settleTimer
    interval: 250
    onTriggered: tray.menuSettling = false
  }

  function settle() {
    tray.menuSettling = true
    settleTimer.restart()
  }

  function openMenu(item, anchor) {
    tray.closePopups()
    tray.resetSubmenus()
    console.log("transom: tray menu for " + tray.nameOf(item))
    if (tray.bar) tray.bar.claimPopup(tray)
    tray.menuItem = item
    menuPopup.target = anchor
    tray.menuOpen = true
  }

  function resetSubmenus() {
    var openers = tray.submenuStack
    tray.submenuStack = []
    for (var i = openers.length - 1; i >= 0; i--) openers[i].opener.destroy()
    tray.menuSettling = false
  }

  function enterSubmenu(entry, title) {
    if (tray.submenuDepth >= TrayModel.MENU_DEPTH) {
      console.warn("transom: a tray app's menu is nested deeper than " + TrayModel.MENU_DEPTH + " levels; not opened further")
      return
    }
    var opener = openerComponent.createObject(tray, { menu: entry })
    if (!opener) return
    var stack = tray.submenuStack.slice()
    stack.push({ opener: opener, title: title })
    tray.submenuStack = stack
    tray.settle()
  }

  function leaveSubmenu() {
    if (tray.submenuStack.length === 0) return
    var stack = tray.submenuStack.slice()
    var top = stack.pop()
    tray.submenuStack = stack
    top.opener.destroy()
    tray.settle()
  }

  function entryClicked(entry, label) {
    if (tray.menuSettling) return
    if (entry.hasChildren) {
      tray.enterSubmenu(entry, label)
      return
    }
    // The app's menu labels stay out of the log (they can name a person or a file).
    console.log("transom: tray menu item chosen for " + (tray.menuItem ? tray.nameOf(tray.menuItem) : "?"))
    entry.triggered()
    tray.menuOpen = false
  }

  AnchoredPopup {
    id: menuPopup
    open: tray.menuOpen && !!tray.menuItem
    onOutsideClicked: tray.menuOpen = false
    // Reset once hidden, not on close: the rows would change while it hides.
    onVisibleChanged: if (!visible) tray.resetSubmenus()

    MenuCard {
      contentWidth: Style.space(220)

      MenuItemRow {
        visible: tray.submenuDepth > 0
        text: "‹  " + tray.currentTitle
        onTriggered: if (!tray.menuSettling) tray.leaveSubmenu()
      }

      MenuItemRow {
        visible: tray.submenuDepth > 0
        separator: true
      }

      Repeater {
        model: tray.shownEntries

        delegate: MenuItemRow {
          required property var modelData
          required property int index

          readonly property string label: String(modelData.text || "")
          readonly property bool atRoot: tray.submenuDepth === 0
          // At the top level, some apps lead with an entry named after
          // themselves, or with separators; Omarchy's tray skips those too.
          readonly property bool titleEntry: atRoot && index === 0 && modelData.hasChildren && label.toLowerCase() === tray.menuAppTitle
          readonly property bool leadingSeparator: atRoot && modelData.isSeparator && index <= 1

          visible: !titleEntry && !leadingSeparator
          text: label
          separator: modelData.isSeparator
          interactive: modelData.enabled
          checkColumn: tray.checkColumn
          checked: modelData.checkState === Qt.Checked
          // The app supplies its menu's icons: a theme name or Quickshell's
          // own image providers, never a path (IconSource.appIcon).
          iconSource: IconSource.appIcon(modelData.icon, function(iconName) { return Quickshell.iconPath(iconName, true) })
          hasChildren: modelData.hasChildren
          onTriggered: tray.entryClicked(modelData, label)
        }
      }

      MenuItemRow {
        visible: tray.menuMore > 0
        text: tray.menuMore + " more not shown"
        interactive: false
      }

      // Ours, under the app's own entries (top level only).
      MenuItemRow {
        visible: tray.submenuDepth === 0 && tray.appEntryCount > 0
        separator: true
      }

      MenuItemRow {
        visible: tray.submenuDepth === 0
        text: tray.menuPinned ? "Unpin from bar" : "Pin to bar"
        checkColumn: tray.checkColumn
        onTriggered: {
          if (tray.menuItem) tray.togglePin(tray.menuItem)
          tray.menuOpen = false
        }
      }

      MenuItemRow {
        visible: tray.submenuDepth === 0
        text: "Hide this icon"
        checkColumn: tray.checkColumn
        onTriggered: {
          if (tray.menuItem) tray.hideIcon(tray.menuItem)
          tray.menuOpen = false
        }
      }
    }
  }

  readonly property int appEntryCount: currentEntries && currentEntries.values ? currentEntries.values.length : 0
  readonly property bool menuPinned: !!menuItem && TrayModel.listed(iconOf(menuItem), cfg.pinned)

  // ------------------------------------------------------------- tooltip

  TooltipPopup {
    id: tooltip
    delay: tray.cfg.tooltipDelay
    fontFamily: tray.bar ? tray.bar.fontFamily : Style.font.family
  }

  // ----------------------------------------------------------- components

  // Dragging an icon on the bar: its index there, and where it would land.
  property int dragFrom: -1
  // A drop holds every icon where it's seen until the reorder lands, then
  // eases each into place (ui/DragSettle.qml).
  DragSettle { id: settler }
  property int dragDrop: -1

  // A drag on the bar changes where icons sit (the order setting). It
  // doesn't pin them; pinning is the menu's Pin to bar.
  function commitDrag(from, to) {
    if (!tray.bar || from < 0 || to < 0 || from === to) return
    var before = tray.arranged.bar.map(tray.iconOf)
    var after = Reorder.moved(before, from, to)
    tray.bar.updateWidget("tray", { order: Settings.listEdit(TrayModel.SETTINGS, "order", function(order) {
      return TrayModel.orderAfterDrag(order, before, after, Reorder.placeWithin)
    }) })
  }

  component TrayButton: Item {
    id: button

    property var trayItem: null
    property bool inFlyout: false
    // Its position on the bar, or -1 in the flyout (which doesn't drag).
    property int barIndex: -1
    readonly property string tipText: trayItem
      ? String(trayItem.tooltipTitle || trayItem.title || tray.nameOf(trayItem) || "") : ""

    // Dragging: this icon follows the pointer; the ones it passes step
    // aside by one slot.
    property bool dragging: false
    property real dragOffset: 0
    property real pressX: 0
    property bool suppressClick: false
    readonly property real shift: barIndex >= 0 ? Reorder.dragShift(barIndex, tray.dragFrom, tray.dragDrop, tray.slot) : 0
    readonly property string key: trayItem ? String(trayItem.id || tray.nameOf(trayItem) || "") : ""
    // Its one offset from its place: following the pointer, stepping
    // aside, or (as a drop lands) held where it's seen. In the flyout it
    // never moves.
    readonly property real offset: inFlyout ? 0 : settler.holding ? settler.offset(key, x) : (dragging ? dragOffset : shift)
    property real shownOffset: offset
    Behavior on shownOffset {
      enabled: (tray.dragFrom >= 0 && !button.dragging) || settler.easing
      NumberAnimation { duration: Style.duration(settler.easing ? 140 : 120); easing.type: Easing.OutCubic }
    }

    width: tray.slot
    z: dragging || (!inFlyout && settler.active && key === settler.dropped) ? 1 : 0
    transform: Translate { x: button.shownOffset }

    Rectangle {
      anchors.fill: parent
      anchors.topMargin: button.inFlyout ? 0 : Style.spacing.xxs
      anchors.bottomMargin: button.inFlyout ? 0 : Style.spacing.xxs
      radius: Style.cornerRadius
      color: mouse.containsMouse || button.dragging ? Style.hoverFill : "transparent"
    }

    AppIcon {
      anchors.centerIn: parent
      width: tray.iconSize
      height: tray.iconSize
      // Best first: its own, by theme name; its launcher's; a generic one.
      readonly property string own: button.trayItem ? tray.ownIcon(button.trayItem) : ""
      // Only needed when its own isn't there.
      readonly property string launcher: button.trayItem && own === "" ? tray.launcherIcon(button.trayItem.id, button.trayItem.title) : ""
      sources: [own, launcher, "application-x-executable"].filter(function(s) { return s !== "" })
      iconStyle: tray.bar && button.trayItem
        ? tray.bar.iconStyleFor([button.trayItem.id, button.trayItem.title, tray.nameOf(button.trayItem)], "tray") : "color"
      tint: tray.bar ? tray.bar.iconTintFor(iconStyle, button.inFlyout) : tray.foreground
      backdrop: tray.bar && !button.inFlyout ? tray.bar.barForegroundInverse : Commons.Color.bar.background
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: {
        if (tray.cfg.tooltip) tooltip.hovered(button, containsMouse)
      }

      onPressed: function(event) {
        button.suppressClick = false
        button.pressX = mouse.mapToItem(tray, event.x, 0).x
        tooltip.hide()
      }

      onPositionChanged: function(event) {
        var count = tray.arranged.bar.length
        if (button.barIndex < 0 || !(event.buttons & Qt.LeftButton) || !tray.cfg.reorder || (tray.bar && tray.bar.locked) || count < 2) return
        var offset = mouse.mapToItem(tray, event.x, 0).x - button.pressX
        if (!button.dragging) {
          if (Math.abs(offset) < Style.space(6)) return
          button.dragging = true
          tray.dragFrom = button.barIndex
          tray.closePopups()
        }
        var min = -button.barIndex * tray.slot
        var max = (count - 1 - button.barIndex) * tray.slot
        button.dragOffset = Math.max(min, Math.min(max, offset))
        tray.dragDrop = Reorder.dropIndex(button.barIndex, button.dragOffset, tray.slot, count)
      }

      onReleased: button.endDrag(true)
      onCanceled: button.endDrag(false)

      onClicked: function(event) {
        if (button.suppressClick) {
          button.suppressClick = false
          return
        }
        tray.clicked(button, event.button)
      }

      onWheel: function(wheel) {
        if (button.trayItem) button.trayItem.scroll(wheel.angleDelta.y, false)
      }
    }

    // A drag ends in a release, which isn't a click.
    function endDrag(commit) {
      if (!button.dragging) return
      var from = tray.dragFrom
      var to = tray.dragDrop
      // Where every icon on the bar is seen now, before anything changes.
      var seen = Object.create(null)
      for (var i = 0; i < barButtons.count; i++) {
        var other = barButtons.itemAt(i)
        if (other) seen[other.key] = other.x + other.shownOffset
      }
      settler.start(seen, button.key)
      tray.dragFrom = -1
      tray.dragDrop = -1
      button.dragging = false
      button.dragOffset = 0
      button.suppressClick = true
      if (commit) tray.commitDrag(from, to)
    }
  }
}
