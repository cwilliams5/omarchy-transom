import QtQuick
import qs.Commons

// Holds dragged items where they're seen as a drop lands, then eases them
// into place: the taskbar's buttons, quick launch, the tray and the bar's
// widgets. A drop resets the drag at once, but the reorder reaches the
// items a frame later (the model moves on a later event), so without this
// the dropped item showed one frame at its old place, then jumped to the
// new one, and the others jiggled the same way (seen live; the fix is
// Trill's).
//
// start(seen, key): seen maps each item's key to where it's seen at the
// drop (on its own axis, in the coordinates offset() is asked in); key is
// the dropped one, kept on top until it's in place. While holding,
// offset(key, at) is how far an item laid out at `at` is from where it was
// seen: a binding on its layout position, so when the reorder moves it
// nothing moves on screen. 40 ms later (the reorder has landed) holding
// ends with `easing` on, and each item eases from where it is to its own
// place: the others are already there, the dropped one glides the last
// pixels from where the pointer left it. Keys come from outside (window
// addresses, app and tray ids, widget ids): looked up in a map with no
// prototype (CLAUDE.md rule 3).
Item {
  id: settle
  visible: false

  property bool holding: false
  property bool easing: false
  property var seen: Object.create(null)
  property string dropped: ""
  readonly property bool active: holding || easing
  // How long the hold lasts (the reorder lands well within it), and the
  // ease after it (the items' own animation, plus a little). The tests
  // lengthen both.
  property int holdMs: 40
  property int easeMs: Style.duration(140) + 20

  function start(seenMap, key) {
    settle.seen = seenMap
    settle.dropped = String(key)
    settle.easing = false
    settle.holding = true
    hold.restart()
  }

  function offset(key, at) {
    var k = String(key)
    return k in settle.seen ? settle.seen[k] - at : 0
  }

  Timer {
    id: hold
    interval: settle.holdMs
    onTriggered: {
      settle.easing = true
      settle.holding = false
      ease.restart()
    }
  }
  Timer {
    id: ease
    interval: settle.easeMs
    onTriggered: settle.easing = false
  }
}
