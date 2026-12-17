import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../Reorder.js" as Reorder
import "../Settings.js" as Settings
import "../QuickLaunchModel.js" as QuickLaunchModel
import "../ui"

// Quick launch, as on Windows: a row of app buttons, by default left of the
// taskbar buttons.
//
//   left click    a NEW window of the app, on this workspace (the app's
//                 own "New window" action when it has one; apps that only
//                 ever have one window just come forward)
//   middle click  the same
//   right click   menu: the app, its own actions (e.g. Chrome's New
//                 Incognito Window), Remove from quick launch
//   drag          reorder
//
// Which apps: the apps setting on its entry in transom.json (see
// QuickLaunchModel.normalizeItem and the README). The taskbar buttons'
// menu has "Pin to quick launch" too.
Item {
  id: launcher

  // Set by the bar (BarWindow.qml).
  property var bar: null
  property var panel: null
  property var settings: ({})

  readonly property var parsedSettings: Settings.parse(settings, QuickLaunchModel.SETTINGS)
  readonly property var cfg: parsedSettings.settings

  onParsedSettingsChanged: {
    var problems = parsedSettings.problems
    for (var i = 0; i < problems.length; i++) console.warn("transom: quick launch setting ignored: " + problems[i])
  }

  // Every icon sits on the bar's icon grid, like the tray's.
  readonly property int slot: Style.bar.iconSlot
  readonly property int iconSize: Style.space(cfg.iconSize)
  readonly property bool canDrag: cfg.reorder && !(bar && bar.locked) && buttons.length > 1

  implicitWidth: buttons.length * slot
  implicitHeight: bar ? bar.barSize : Style.bar.sizeHorizontal

  // ----------------------------------------- Omarchy's terminal, browser, agent

  property string terminalId: ""
  property string browserId: ""

  // Each whole pipeline under one deadline (the reader too), its answer cut
  // at 4 KB (the output is buffered whole); a longer one is no answer
  // (QuickLaunchModel.helperId).
  // An answer counts only from a run that exited cleanly: the text is kept
  // when it arrives, and used a tick after the exit.
  Process {
    id: terminalLookup
    property string text: ""
    command: ["timeout", "-k", "1", "2", "bash", "-c", "set -o pipefail; xdg-terminal-exec --print-id | head -c 4097"]
    running: true
    stdout: StdioCollector { onStreamFinished: terminalLookup.text = text }
    onExited: function(code, status) {
      Qt.callLater(function() { if (code === 0 && status === 0) launcher.terminalId = QuickLaunchModel.helperId(terminalLookup.text) })
    }
  }

  Process {
    id: browserLookup
    property string text: ""
    command: ["timeout", "-k", "1", "2", "bash", "-c", "set -o pipefail; omarchy-cmd-default-browser | head -c 4097"]
    running: true
    stdout: StdioCollector { onStreamFinished: browserLookup.text = text }
    onExited: function(code, status) {
      Qt.callLater(function() { if (code === 0 && status === 0) launcher.browserId = QuickLaunchModel.helperId(browserLookup.text) })
    }
  }

  // ------------------------------------------------------------ the buttons

  function lookup(id) {
    if (!id) return null
    return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id)
  }

  // A button: the setting's item plus its desktop entry, name and icons.
  function describe(item) {
    var entry = null
    var name = item.name
    if (item.special === "terminal") entry = launcher.lookup(launcher.terminalId)
    else if (item.special === "browser") entry = launcher.lookup(launcher.browserId)
    else if (item.app && !item.special) entry = launcher.lookup(item.app)
    if (!name) {
      if (item.special === "agent") name = QuickLaunchModel.agentName(launcher.bar ? launcher.bar.agentId : "")
      else if (entry && entry.name) name = String(entry.name)
      else if (item.special) name = QuickLaunchModel.SPECIALS[item.special].name
      else name = item.app
    }
    // Theme names only from the settings file (QuickLaunchModel.icons).
    var icons = QuickLaunchModel.icons(item, entry && entry.icon ? entry.icon : "",
      item.special === "agent" && launcher.bar ? launcher.bar.agentIcons() : [])
    return { item: item, entry: entry, name: name, icons: icons }
  }

  readonly property var buttons: {
    // Read so the buttons follow apps being installed or removed.
    var installed = DesktopEntries.applications.values.length
    return launcher.cfg.apps.map(launcher.describe)
  }

  // ----------------------------------------------------------- launching

  // The app's own "open a new window" action, if its desktop entry has one
  // (Chrome, Firefox, VS Code...).
  function newWindowAction(entry) {
    var actions = entry ? (Settings.toList(entry.actions) || []) : []
    for (var i = 0; i < actions.length; i++) {
      // new-window (Chrome, Firefox), new-empty-window (VS Code), and spellings of them.
      if (/^new[-_ ]?(empty[-_ ]?)?window$/i.test(String(actions[i].id || ""))) return actions[i]
    }
    return null
  }

  // Runs a command line as its own app (uwsm-app), like Omarchy's launchers.
  function runApp(argv) {
    if (!argv || argv.length === 0) return
    // detached-ok: an app, which outlives what started it.
    Util.execArgv(["uwsm-app", "--"].concat(argv))
  }

  function launch(button) {
    if (!button) return
    var item = button.item
    // Its place, not its name: names and commands from the file stay out of
    // the log.
    console.log("transom: quick launch button " + (item.at + 1))
    // Only apps and Omarchy's own launchers: nothing from the settings file
    // runs as a command (QuickLaunchModel.runsCommand).
    if (item.special) {
      // Omarchy's own launchers start their app themselves.
      // detached-ok: a launcher, which starts an app that outlives it.
      Util.execArgv(QuickLaunchModel.SPECIALS[item.special].command)
    } else if (!button.entry) {
      console.warn("transom: quick launch: button " + (item.at + 1) + " names no installed app")
    } else {
      var action = launcher.newWindowAction(button.entry)
      if (action) launcher.runApp(QuickLaunchModel.commandWith(action.command))
      else if (launcher.bar) launcher.bar.launchEntry(button.entry)
    }
  }

  function runAction(action) {
    console.log("transom: quick launch action chosen")
    launcher.runApp(QuickLaunchModel.commandWith(action.command))
  }

  function clicked(index, mouseButton, slotItem) {
    var button = launcher.buttons[index]
    if (!button) return
    tooltip.hide()
    if (mouseButton === Qt.RightButton) {
      launcher.openMenu(index, slotItem)
      return
    }
    if (launcher.bar) launcher.bar.dismissPopups()
    launcher.launch(button)
  }

  // ------------------------------------------------------------- editing

  function rawApps() {
    return Settings.toList(launcher.settings ? launcher.settings.apps : null) || []
  }

  // Both change the list as the file has it when saved (rule 19): a hand
  // edit the bar hasn't read yet is kept.
  function remove(at) {
    var item = launcher.rawApps()[at]
    if (launcher.bar && item !== undefined) launcher.bar.updateWidget("quicklaunch", { apps: function(apps) { return QuickLaunchModel.appsAfterRemove(apps, at, item) } })
  }

  property int dragFrom: -1
  // A drop holds every button where it's seen until the reorder lands, then
  // eases each into place (ui/DragSettle.qml). The row's slots are by
  // position, so a button is held by its app, which a reorder moves to
  // another slot.
  DragSettle { id: settler }
  function keyOf(button) {
    var item = button && button.item ? button.item : null
    return item ? String(item.special || item.app || button.name || "") : ""
  }
  property int dragDrop: -1

  function commitDrag(from, to) {
    if (!launcher.bar || from < 0 || to < 0 || from === to) return
    var shownAt = launcher.buttons.map(function(button) { return button.item.at })
    var newAt = Reorder.moved(shownAt, from, to)
    var madeOn = launcher.rawApps()
    launcher.bar.updateWidget("quicklaunch", { apps: function(apps) {
      if (!QuickLaunchModel.sameApps(apps, madeOn)) console.log("transom: quick launch: its list changed on disk before the drag was saved; the drag is dropped")
      return QuickLaunchModel.appsAfterReorder(apps, shownAt, newAt, madeOn)
    } })
  }

  // ---------------------------------------------------------------- row

  Row {
    height: parent.height

    Repeater {
      id: launchButtons
      model: launcher.buttons.length
      delegate: LaunchButton {
        required property int index
        height: parent.height
        buttonIndex: index
        button: launcher.buttons[index] || null
      }
    }
  }

  component LaunchButton: Item {
    id: slotItem

    property int buttonIndex: -1
    property var button: null
    readonly property string tipText: button ? button.name : ""

    property bool dragging: false
    property real dragOffset: 0
    property real pressX: 0
    property bool suppressClick: false
    readonly property real shift: Reorder.dragShift(buttonIndex, launcher.dragFrom, launcher.dragDrop, launcher.slot)
    readonly property string key: launcher.keyOf(button)
    // Its one offset from its place: following the pointer, stepping
    // aside, or (as a drop lands) held where it's seen.
    readonly property real offset: settler.holding ? settler.offset(key, x) : (dragging ? dragOffset : shift)
    property real shownOffset: offset
    Behavior on shownOffset {
      enabled: (launcher.dragFrom >= 0 && !slotItem.dragging) || settler.easing
      NumberAnimation { duration: Style.duration(settler.easing ? 140 : 120); easing.type: Easing.OutCubic }
    }

    width: launcher.slot
    z: dragging || (settler.active && key === settler.dropped) ? 1 : 0
    transform: Translate { x: slotItem.shownOffset }

    Rectangle {
      anchors.fill: parent
      anchors.topMargin: Style.spacing.xxs
      anchors.bottomMargin: Style.spacing.xxs
      radius: Style.cornerRadius
      color: mouse.containsMouse || slotItem.dragging ? Style.hoverFill : "transparent"
    }

    AppIcon {
      anchors.centerIn: parent
      width: launcher.iconSize
      height: launcher.iconSize
      sources: slotItem.button ? slotItem.button.icons : []
      iconStyle: launcher.bar && slotItem.button
        ? launcher.bar.iconStyleFor([slotItem.button.item.app, slotItem.button.item.special, slotItem.button.name], "quickLaunch") : "color"
      tint: launcher.bar ? launcher.bar.iconTintFor(iconStyle) : "white"
      backdrop: launcher.bar ? launcher.bar.barForegroundInverse : Commons.Color.bar.background
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (launcher.cfg.tooltip && !menuPopup.visible) tooltip.hovered(slotItem, containsMouse)

      onPressed: function(event) {
        slotItem.suppressClick = false
        slotItem.pressX = mouse.mapToItem(launcher, event.x, 0).x
        tooltip.hide()
      }

      onPositionChanged: function(event) {
        if (!(event.buttons & Qt.LeftButton) || !launcher.canDrag) return
        var count = launcher.buttons.length
        var offset = mouse.mapToItem(launcher, event.x, 0).x - slotItem.pressX
        if (!slotItem.dragging) {
          if (Math.abs(offset) < Style.space(6)) return
          slotItem.dragging = true
          launcher.dragFrom = slotItem.buttonIndex
          launcher.closePopups()
        }
        var min = -slotItem.buttonIndex * launcher.slot
        var max = (count - 1 - slotItem.buttonIndex) * launcher.slot
        slotItem.dragOffset = Math.max(min, Math.min(max, offset))
        launcher.dragDrop = Reorder.dropIndex(slotItem.buttonIndex, slotItem.dragOffset, launcher.slot, count)
      }

      onReleased: slotItem.endDrag(true)
      onCanceled: slotItem.endDrag(false)

      onClicked: function(event) {
        if (slotItem.suppressClick) {
          slotItem.suppressClick = false
          return
        }
        launcher.clicked(slotItem.buttonIndex, event.button, slotItem)
      }
    }

    // A drag ends in a release, which isn't a click.
    function endDrag(commit) {
      if (!slotItem.dragging) return
      var from = launcher.dragFrom
      var to = launcher.dragDrop
      // Where every button is seen now, before anything changes.
      var seen = Object.create(null)
      for (var i = 0; i < launchButtons.count; i++) {
        var other = launchButtons.itemAt(i)
        if (other) seen[other.key] = other.x + other.shownOffset
      }
      settler.start(seen, slotItem.key)
      launcher.dragFrom = -1
      launcher.dragDrop = -1
      slotItem.dragging = false
      slotItem.dragOffset = 0
      slotItem.suppressClick = true
      if (commit) launcher.commitDrag(from, to)
    }
  }

  // --------------------------------------------------- tooltip and menu

  TooltipPopup {
    id: tooltip
    delay: launcher.cfg.tooltipDelay
    fontFamily: launcher.bar ? launcher.bar.fontFamily : Style.font.family
  }

  // The bar calls this when another widget opens a popup.
  function closePopups() {
    launcher.closeMenu()
    tooltip.hide()
  }

  property int menuIndex: -1
  // Whether its menu is open (the bar stays up while it is).
  readonly property bool popupVisible: menuPopup.open
  readonly property var menuButton: menuIndex >= 0 ? (buttons[menuIndex] || null) : null
  // The app's own actions, except the new window the top row already is.
  readonly property var menuActions: {
    var entry = menuButton ? menuButton.entry : null
    var actions = entry ? (Settings.toList(entry.actions) || []) : []
    var skip = launcher.newWindowAction(entry)
    return actions.filter(function(action) { return action !== skip })
  }

  function openMenu(index, slotItem) {
    if (launcher.bar) launcher.bar.claimPopup(launcher)
    menuPopup.target = slotItem
    launcher.menuIndex = index
  }

  function closeMenu() {
    launcher.menuIndex = -1
  }

  // Runs a menu choice, then closes the menu.
  function choose(action) {
    var button = launcher.menuButton
    launcher.closeMenu()
    if (button) action(button)
  }

  AnchoredPopup {
    id: menuPopup
    open: !!launcher.menuButton
    onOutsideClicked: launcher.closeMenu()

    MenuCard {
      contentWidth: Style.space(220)

      MenuItemRow {
        text: launcher.menuButton ? launcher.menuButton.name : ""
        onTriggered: launcher.choose(launcher.launch)
      }

      Repeater {
        model: launcher.menuActions
        delegate: MenuItemRow {
          required property var modelData
          text: String(modelData.name || modelData.id || "")
          // Act first: closing the menu destroys this row.
          onTriggered: {
            launcher.runAction(modelData)
            launcher.closeMenu()
          }
        }
      }

      MenuItemRow {
        separator: true
      }

      MenuItemRow {
        text: "Remove from quick launch"
        onTriggered: launcher.choose(function(button) { launcher.remove(button.item.at) })
      }
    }
  }
}
