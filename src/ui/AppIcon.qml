import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Commons as Commons
import "../IconSource.js" as IconSource

// An app's icon on the bar (taskbar buttons, tray, quick launch).
//
// sources lists candidates, best first (a theme icon name, a path, a
// file:// or image:// URL); the first one that loads is shown, so a missing
// icon falls back to the next instead of a blank.
//
// iconStyle (the bar options iconStyle and iconStyleOn decide it per icon):
//   "color"   as it is
//   "mono"    in grays
//   "themed"  in shades of tint (the theme's accent, or its bar text color:
//             the bar option iconTint), so it changes with the theme
// Symbolic icons ("-symbolic", made to be recolored) are always filled with
// tint, as Omarchy's own tray does.
//
// Mono and themed go through shaders/tint.frag: each pixel's brightness
// becomes a shade of one color, lifted so dark icons (Steam's) stay visible.
//
// Theme icons (image://, from Quickshell's icon provider) load synchronously,
// on the main thread; only files load in the background. Asynchronous, the
// provider runs on Qt's loader thread and shares Qt's icon cache, which has
// no lock, with every icon the main thread looks up (other plugins' icons,
// Quickshell.iconPath): the whole shell crashed as windows opened. The split
// is bound to each Image's own source, so it's decided before that source
// loads (bound to what source is worked out from, a load could start first).
Item {
  id: icon

  property var sources: []
  property string iconStyle: "color"
  property color tint: "white"

  // The candidates as loadable URLs, each once (several names often
  // resolve to the same file).
  readonly property var candidates: {
    var out = []
    var list = icon.sources || []
    for (var i = 0; i < list.length; i++) {
      var resolved = icon.resolve(list[i])
      if (resolved && out.indexOf(resolved) < 0) out.push(resolved)
    }
    return out
  }

  // Which candidate is showing; moves on when one fails to load.
  property int tried: 0
  onCandidatesChanged: tried = 0

  readonly property url current: icon.tried < icon.candidates.length ? icon.candidates[icon.tried] : ""
  readonly property bool symbolic: String(current).split("?")[0].slice(-9) === "-symbolic"
  readonly property bool restyled: !symbolic && (iconStyle === "mono" || iconStyle === "themed")

  // Shades go toward light on a dark bar, toward dark on a light one. The
  // backdrop is the theme's bar color, unless the icon sits on a clear bar
  // whose text took the theme's background (Service.barForegroundInverse).
  property color backdrop: Commons.Color.bar.background
  readonly property color barColor: backdrop
  readonly property bool darkBar: 0.2126 * barColor.r + 0.7152 * barColor.g + 0.0722 * barColor.b < 0.5

  // Past a candidate that failed to load, if it's still the one showing (the
  // candidates may have changed meanwhile).
  function skip(failed) {
    if (String(icon.current) === failed && icon.tried + 1 < icon.candidates.length) icon.tried++
  }

  // A theme icon name, a path or a local URL, as something Image can load.
  // Never a network URL (IconSource.js says why).
  function resolve(name) {
    return IconSource.resolve(name, function(iconName) { return Quickshell.iconPath(iconName, true) }, Quickshell.env("HOME"))
  }

  Image {
    id: image
    anchors.fill: parent
    source: icon.current
    sourceSize: Qt.size(icon.width * 2, icon.height * 2)
    fillMode: Image.PreserveAspectFit
    // async-image-ok: async only for file:// sources; theme icons load on the main thread
    asynchronous: !String(source).startsWith("image://")
    smooth: true
    mipmap: true
    visible: !icon.symbolic && !icon.restyled
    layer.enabled: icon.symbolic
    // Failed: on to the next candidate, once this load is over. A theme
    // icon loads synchronously, so a failure can come while source is still
    // being set, and moving on from there is a binding loop that leaves the
    // failed one showing.
    onStatusChanged: if (status === Image.Error) Qt.callLater(icon.skip, String(source))
  }

  // Symbolic: the icon's shape filled with tint.
  Rectangle {
    anchors.fill: image
    visible: icon.symbolic
    color: icon.tint
    layer.enabled: icon.symbolic
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: image
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }
  }

  // Mono and themed: the same picture, drawn through the tint shader.
  Image {
    anchors.fill: parent
    visible: icon.restyled
    source: icon.restyled ? icon.current : ""
    sourceSize: Qt.size(icon.width * 2, icon.height * 2)
    fillMode: Image.PreserveAspectFit
    // async-image-ok: async only for file:// sources; theme icons load on the main thread
    asynchronous: !String(source).startsWith("image://")
    smooth: true
    mipmap: true
    layer.enabled: icon.restyled
    layer.effect: ShaderEffect {
      // Mono: grays (white or black shades). Themed: shades of tint.
      property color tint: icon.iconStyle === "themed" ? icon.tint : "white"
      property real low: icon.iconStyle === "themed" ? (icon.darkBar ? 0.6 : 0.45) : (icon.darkBar ? 0.42 : 0.05)
      property real high: icon.iconStyle === "themed" ? (icon.darkBar ? 1.2 : 0.95) : (icon.darkBar ? 1.0 : 0.5)
      fragmentShader: Qt.resolvedUrl("../shaders/tint.frag.qsb")
    }
  }
}
