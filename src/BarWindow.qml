import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Ui
import "Reorder.js" as Reorder
import "ui" as TransomUi

// One screen's bottom bar: a strip as tall as the top bar along the bottom
// edge, reserving its height so tiled windows stop above it.
PanelWindow {
  id: window

  // The Transom service (Service.qml): look, layout, widget files.
  property var bar: null

  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property var workspace: monitor ? monitor.activeWorkspace : null

  // A real fullscreen window (not a maximized one) on this screen's
  // workspace hides the bar, as the top bar fades out. Same test as Omarchy's
  // BarModel.fullscreenOn.
  readonly property bool underFullscreen: {
    var current = window.workspace
    if (!current) return false
    var list = window.bar ? window.bar.toplevels : Hyprland.toplevels.values
    for (var i = 0; i < list.length; i++) {
      var toplevel = list[i]
      if (!toplevel || !toplevel.workspace || toplevel.workspace.id !== current.id) continue
      var ipc = toplevel.lastIpcObject
      if (ipc && (Number(ipc.fullscreen) & 2) !== 0) return true
    }
    return false
  }

  // Hidden too while the user has hidden the taskbar (bar option visible,
  // from the top-bar widget), and then reserves no space either.
  visible: !!bar && bar.taskbarShown && !bar.hidden && !underFullscreen

  anchors {
    bottom: true
    left: true
    right: true
  }

  implicitHeight: bar ? bar.barSize : 26
  // Auto-hidden, the bar reserves no space: windows reach the bottom edge,
  // and the bar shows over them when it comes up, without moving them.
  exclusionMode: autohide ? ExclusionMode.Ignore : ExclusionMode.Normal
  exclusiveZone: autohide ? 0 : implicitHeight
  color: "transparent"
  surfaceFormat.opaque: false

  // ---------------------------------------------------------------- mist

  // On a clear bar whose wallpaper strip no theme color reads on, a soft
  // band of the bar's color behind it (Service.mist), as Omarchy 4.6 draws
  // behind its clear top bar: 1.5 times the bar's height, on the bottom
  // layer, so it only ever softens the wallpaper, never a window, and it
  // takes no input. Mapped while the bar is clear, since a remap would lose
  // the fade's first frames; the band fades with the bar's showing.
  PanelWindow {
    screen: window.screen
    visible: window.visible && !!window.bar && window.bar.clear
    anchors {
      bottom: true
      left: true
      right: true
    }
    implicitHeight: Math.round((window.bar ? window.bar.barSize : 26) * 1.5)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    surfaceFormat.opaque: false
    mask: Region {}
    WlrLayershell.namespace: "omarchy-bar-mist"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    EdgeMist {
      anchors.fill: parent
      tint: window.bar ? window.bar.themeBackground : "black"
      edge: "bottom"
      opacity: !!window.bar && window.bar.mist && window.shown ? 1 : 0
      visible: opacity > 0
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic }
      }
    }
  }

  // ----------------------------------------------------------- auto-hide

  // Windows' "Automatically hide the taskbar" (bar option autohide). The
  // window stays mapped; hidden, its content sits below the screen edge and
  // only a 2px strip along the edge takes input. The pointer reaching it
  // brings the bar up. It goes again autohideDelay ms after the pointer
  // leaves, but never while one of its menus or panels is open, or while
  // something is being dragged.
  readonly property bool autohide: !!bar && bar.settings.autohide === true
  property bool revealed: false
  // One of this bar's popups is open (not another screen's).
  readonly property bool popupHere: !!bar && bar.popupOpen && (!bar.popupWindow || bar.popupWindow === window)
  readonly property bool shown: !autohide || revealed || popupHere || dragId !== ""
  onAutohideChanged: revealed = false

  mask: Region { item: window.shown ? content : trigger }

  // When the pointer last reached the bar: a window that became active just
  // before (focus following the mouse on the way down) isn't minimized by a
  // click on its button (TasksModel.activeClickMinimizes).
  property double pointerEnteredAt: 0

  HoverHandler {
    id: barHover
    onHoveredChanged: {
      if (hovered) {
        window.pointerEnteredAt = Date.now()
        hideTimer.stop()
        window.revealed = true
      } else if (window.autohide) {
        hideTimer.restart()
      }
    }
  }

  Timer {
    id: hideTimer
    interval: window.bar ? window.bar.settings.autohideDelay : 600
    onTriggered: {
      if (barHover.hovered) return
      // Something is open or being dragged: look again later.
      if (window.popupHere || window.dragId !== "") restart()
      else window.revealed = false
    }
  }

  // The edge strip that brings the bar up.
  Item {
    id: trigger
    anchors.bottom: parent.bottom
    width: parent.width
    height: 2
  }

  // Omarchy's own bar namespace, on purpose: Hyprland's layer rules for the
  // top bar (glassy blur, no slide-in animation, the window-glassy toggle)
  // then apply to this bar too, so it always looks like the top one.
  WlrLayershell.namespace: "omarchy-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  readonly property int gutter: Style.spacing.md
  readonly property bool endsWithShowDesktop: {
    var right = window.bar ? window.bar.shownLayout.right : []
    return right.length > 0 && right[right.length - 1].id === "showdesktop"
  }

  // Each section's widgets follow a model keyed by widget id, so saving the
  // settings file (a menu change, a drag) keeps the widgets that are still
  // there: a moved one is moved, not rebuilt, and changed settings reach
  // the widget in place. Rebuilding every widget on each save made Omarchy's
  // own widgets re-register their panels.
  ListModel { id: leftModel }
  ListModel { id: centerModel }
  ListModel { id: rightModel }

  readonly property var shownLayout: window.bar ? window.bar.shownLayout : ({})
  onShownLayoutChanged: {
    window.syncSections()
    // A save that took away the widget being dragged (a menu, another
    // screen): its drag handler is gone, so end the drag here, or auto-hide
    // would wait for it for ever.
    if (window.dragId !== "" && !window.entryIn("left", window.dragId) && !window.entryIn("right", window.dragId)) window.endDrag(false)
  }
  Component.onCompleted: window.syncSections()

  function syncSections() {
    window.syncModel(leftModel, window.shownLayout.left || [])
    window.syncModel(centerModel, window.shownLayout.center || [])
    window.syncModel(rightModel, window.shownLayout.right || [])
  }

  function syncModel(model, entries) {
    var keys = entries.map(function(entry) { return entry.id })
    for (var i = 0; i < keys.length; i++) {
      if (i < model.count && model.get(i).widgetId === keys[i]) continue
      var found = -1
      for (var j = i + 1; j < model.count; j++) {
        if (model.get(j).widgetId === keys[i]) { found = j; break }
      }
      if (found >= 0) model.move(found, i, 1)
      else model.insert(i, { widgetId: keys[i] })
    }
    if (model.count > keys.length) model.remove(keys.length, model.count - keys.length)
  }

  // A widget's entry (its settings) in a section of the shown layout.
  function entryIn(section, id) {
    var list = window.shownLayout[section] || []
    for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
    return null
  }

  BarMenu {
    id: barMenu
    bar: window.bar
    panel: window
  }

  // The top-bar widget's "Bar menu" button: the menu opens in the middle of
  // this screen's bar (Service.openBarMenu picks the screen).
  Connections {
    target: window.bar
    function onBarMenuRequested(screenName) {
      if (!window.screen || String(window.screen.name) !== screenName) return
      menuAnchor.x = window.width / 2
      barMenu.show(menuAnchor)
    }
  }

  // Everything the bar draws. Auto-hidden, it moves below the edge.
  Item {
    id: content
    width: window.width
    height: window.height
    y: window.shown ? 0 : height
    Behavior on y {
      enabled: !!window.bar && window.bar.settings.reveal === "slide"
      // Exits shorter than entrances (Omarchy's motion guidance).
      NumberAnimation { duration: Style.duration(window.shown ? 150 : 100); easing.type: Easing.OutCubic }
    }

    Rectangle {
      anchors.fill: parent
      color: window.bar ? window.bar.background : "transparent"
    }

    // A click on empty bar space closes whatever popup is open; a right click
    // opens the bar's own menu there (BarMenu.qml), like Windows' taskbar
    // menu. Widgets sit on top of this, so their own clicks never reach it;
    // empty space inside a widget (the taskbar's sides) does.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      onPressed: function(event) {
        if (!window.bar) return
        if (event.button === Qt.RightButton) {
          menuAnchor.x = event.x
          barMenu.show(menuAnchor)
        } else {
          window.bar.dismissPopups()
        }
      }
    }

    // Where the bar menu opens: the point that was right-clicked.
    Item {
      id: menuAnchor
      width: 1
      height: parent.height
    }

    // Left and right sections are as wide as their widgets.
    Row {
      id: leftSection
      // A widget dragged out of here is drawn over the taskbar buttons.
      z: window.dragSection === "left" ? 2 : 0
      anchors.left: parent.left
      anchors.leftMargin: window.gutter
      height: parent.height
      // No gap between widgets, as on Omarchy's top bar: every icon sits on
      // the same grid (Style.bar.iconSlot).
      spacing: 0

      Repeater {
        id: leftRepeater
        model: leftModel
        delegate: WidgetSlot { height: leftSection.height; section: "left" }
      }
    }

    Row {
      id: rightSection
      z: window.dragSection === "right" ? 2 : 0
      anchors.right: parent.right
      // Show desktop sits in the very corner, as on Windows.
      anchors.rightMargin: window.endsWithShowDesktop ? 0 : window.gutter
      height: parent.height
      spacing: 0

      Repeater {
        id: rightRepeater
        model: rightModel
        delegate: WidgetSlot { height: rightSection.height; section: "right" }
      }
    }

    // The center section takes the width between them. A widget that sets
    // fills: true (the taskbar) gets whatever its neighbours leave.
    RowLayout {
      id: centerSection
      anchors.left: leftSection.right
      anchors.right: rightSection.left
      anchors.leftMargin: window.gutter
      anchors.rightMargin: window.gutter
      height: parent.height
      spacing: Style.spacing.sm

      Repeater {
        model: centerModel
        delegate: WidgetSlot {
          Layout.fillWidth: !!item && item.fills === true
          Layout.fillHeight: true
          Layout.preferredWidth: item ? item.implicitWidth : 0
        }
      }
    }

  }

  // ------------------------------------------------- dragging a widget

  // Omarchy's widgets (the start button, network, battery...) can be dragged
  // along the bar, within a side section or to the other side, unless the
  // bar is locked (Service.canDragWidget). The one being dragged follows the
  // pointer; the others step aside to show where it would land
  // (Reorder.dropSpot). Dropping saves the new layout.
  property string dragId: ""
  // The section it was dragged out of.
  property string dragSection: ""
  property real dragOffset: 0
  property real dragWidth: 0
  // Its x on the bar when the drag began.
  property real dragStartX: 0
  property var dragSpot: null
  // How far each other side widget moves aside, by widget id.
  property var dragShifts: Object.create(null)
  // A drop holds every widget where it's seen until the layout lands (a
  // widget dropped in the other section is a new item there), then eases
  // each into place (ui/DragSettle.qml). Positions are along the whole bar
  // (its section's x plus its own), since a widget can change sections.
  TransomUi.DragSettle { id: settler }

  // A side section's widgets as { id, x, width } in bar coordinates,
  // leaving out the one being dragged.
  function sideWidgets(side) {
    var repeater = side === "left" ? leftRepeater : rightRepeater
    var section = side === "left" ? leftSection : rightSection
    var out = []
    for (var i = 0; i < repeater.count; i++) {
      var slot = repeater.itemAt(i)
      if (!slot || slot.widgetId === window.dragId) continue
      out.push({ id: slot.widgetId, x: section.x + slot.x, width: slot.width })
    }
    return out
  }

  function beginDrag(slot) {
    if (window.bar) window.bar.dismissPopups()
    if (slot.item && typeof slot.item.dragStarted === "function") slot.item.dragStarted()
    var section = slot.section === "left" ? leftSection : rightSection
    window.dragId = slot.widgetId
    window.dragSection = slot.section
    window.dragWidth = slot.width
    window.dragStartX = section.x + slot.x
    window.dragOffset = 0
    window.updateDrag()
  }

  function moveDrag(offset) {
    if (!window.dragId) return
    // Keep it on the bar.
    var min = -window.dragStartX
    var max = window.width - window.dragWidth - window.dragStartX
    window.dragOffset = Math.max(min, Math.min(max, offset))
    window.updateDrag()
  }

  function updateDrag() {
    var sides = { left: window.sideWidgets("left"), right: window.sideWidgets("right") }
    var spot = Reorder.dropSpot(sides, window.dragStartX + window.dragOffset + window.dragWidth / 2, window.width / 2)
    // Keyed by widget ids from the settings file: no prototype.
    var shifts = Object.create(null)
    var edges = { left: leftSection.x, right: rightSection.x + rightSection.width }
    for (var side in sides) {
      var list = sides[side]
      var plan = Reorder.sidePositions(list.map(function(widget) { return widget.width }), side, edges[side],
        spot.section === side ? spot.index : -1, window.dragWidth)
      for (var i = 0; i < list.length; i++) shifts[list[i].id] = plan.xs[i] - list[i].x
    }
    window.dragSpot = spot
    window.dragShifts = shifts
  }

  function endDrag(commit) {
    if (!window.dragId) return
    var id = window.dragId
    var spot = window.dragSpot
    var list = spot ? window.sideWidgets(spot.section) : []
    // Where every side widget is seen now, before anything changes.
    var seen = Object.create(null)
    var repeaters = [leftRepeater, rightRepeater]
    for (var r = 0; r < repeaters.length; r++) {
      for (var i = 0; i < repeaters[r].count; i++) {
        var other = repeaters[r].itemAt(i)
        if (other) seen[String(other.widgetId)] = other.barX + other.shownOffset
      }
    }
    settler.start(seen, id)
    window.dragId = ""
    window.dragSection = ""
    window.dragSpot = null
    window.dragShifts = Object.create(null)
    window.dragOffset = 0
    if (!commit || !spot || !window.bar) return
    window.bar.moveWidget(id, spot.section, spot.index < list.length ? list[spot.index].id : "")
  }

  // Loads one widget from the layout and hands it the bar. A widget can
  // declare any of: bar (the service), panel (this window), settings (its
  // layout entry), screenCenterX (the screen's center in its own
  // coordinates, for centering on the screen rather than in its section).
  component WidgetSlot: Loader {
    id: slot

    required property string widgetId
    // "left", "center" or "right".
    property string section: "center"
    // Its layout entry: the id plus its settings.
    readonly property var entry: window.entryIn(section, widgetId)

    source: window.bar ? window.bar.widgetUrl(widgetId) : ""

    readonly property bool dragged: window.dragId !== "" && window.dragId === widgetId
    // Stepping aside for a widget being dragged past.
    readonly property real shift: window.dragId !== "" && !dragged ? (window.dragShifts[widgetId] || 0) : 0
    // Its place along the whole bar: its section's x plus its own.
    readonly property real barX: (parent ? parent.x : 0) + x
    // Its one offset from its place: following the pointer, stepping
    // aside, or (as a drop lands) held where it's seen.
    readonly property real offset: settler.holding ? settler.offset(widgetId, barX) : (dragged ? window.dragOffset : shift)
    property real shownOffset: offset
    Behavior on shownOffset {
      enabled: (window.dragId !== "" && !slot.dragged) || settler.easing
      NumberAnimation { duration: Style.duration(settler.easing ? 140 : 120); easing.type: Easing.OutCubic }
    }
    z: dragged || (settler.active && widgetId === settler.dropped) ? 1 : 0
    transform: Translate { x: slot.shownOffset }

    // Past a few pixels a press becomes a drag; below that the widget gets
    // its click as usual (its MouseArea gives up the press once this takes
    // over). Positions are in scene coordinates, which don't move with the
    // widget.
    DragHandler {
      id: dragger
      enabled: slot.section !== "center" && !!window.bar && window.bar.canDragWidget(slot.widgetId)
      target: null
      acceptedButtons: Qt.LeftButton
      yAxis.enabled: false
      dragThreshold: Style.space(6)
      cursorShape: Qt.ClosedHandCursor
      // A drag that's cut short (something else grabs the pointer) still
      // lands where it was shown.
      onActiveChanged: {
        if (active) window.beginDrag(slot)
        else window.endDrag(true)
      }
      onCentroidChanged: if (active) window.moveDrag(centroid.scenePosition.x - centroid.scenePressPosition.x)
    }

    onLoaded: {
      if ("bar" in item) item.bar = window.bar
      if ("panel" in item) item.panel = window
      if ("settings" in item) item.settings = Qt.binding(function() { return slot.entry || ({ id: slot.widgetId }) })
      if ("screenCenterX" in item) {
        item.screenCenterX = Qt.binding(function() {
          // Read so the binding follows the slot as the sections move.
          var follow = slot.x + slot.width + centerSection.x + leftSection.width + window.width
          return window.width / 2 - slot.mapToItem(window.contentItem, 0, 0).x
        })
      }
    }
  }
}
