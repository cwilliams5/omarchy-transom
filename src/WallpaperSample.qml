import QtQuick
import Quickshell.Io
import "Look.js" as Look

// Asks Omarchy's omarchy-bar-text-color about the wallpaper strip under the
// bottom bar (Look.js): which of two theme colors reads best on it, or
// "mist". Omarchy's own clear top bar asks it the same about its strip.
//
// One run at a time: a question asked meanwhile is asked once more when the
// run ends, so the last change always gets an answer and an older question's
// answer is never used. The deadline wraps the whole pipeline, and the
// output is cut at the source (CLAUDE.md rule 20); the helper bounds its own
// image work (ImageMagick's time and memory limits).
//
// ask() asks; answered(answer) gives Look.clearAnswer's result ("" when the
// run failed, timed out, or said anything else).
Item {
  id: sampler
  visible: false

  property int barSize: 26
  property color text: "white"
  property color contrast: "black"
  signal answered(string answer)

  property bool waiting: false
  property bool again: false
  // Exits still owed by runs the backstop gave up on: each belongs to an
  // old run, never to the one waiting now.
  property int staleExits: 0

  function ask() {
    if (sampler.waiting) {
      sampler.again = true
      return
    }
    sampler.waiting = true
    proc.command = ["timeout", "-k", "1", "8", "bash", "-c", "\"$@\" | head -c 64", "sample",
      "omarchy-bar-text-color", "bottom", String(sampler.barSize), Look.hex(sampler.text), Look.hex(sampler.contrast)]
    proc.running = true
    backstop.restart()
  }

  // A Process that can't start sends no exit: give up on it after its
  // deadline and the kill.
  Timer {
    id: backstop
    interval: 12000
    onTriggered: {
      if (proc.running) sampler.staleExits++
      proc.running = false
      sampler.finish("")
    }
  }

  Process {
    id: proc
    stdout: StdioCollector { id: out }
    onExited: function(code, status) {
      if (sampler.staleExits > 0) {
        sampler.staleExits--
        return
      }
      backstop.stop()
      // After the collector has the whole output.
      Qt.callLater(sampler.finish, code === 0 && status === 0 ? String(out.text) : "")
    }
  }

  function finish(text) {
    if (!sampler.waiting) return
    sampler.waiting = false
    if (sampler.again) {
      sampler.again = false
      sampler.ask()
      return
    }
    sampler.answered(Look.clearAnswer(text))
  }
}
