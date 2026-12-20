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
// output is cut at the source (CLAUDE.md rule 20).
//
// Only a still picture is asked about: Omarchy's current wallpaper, if it's
// a regular file of at most 64 MB that starts as a JPEG, PNG or WebP does
// (by its bytes, as ImageMagick goes by content, not by the name), handed to
// the helper as that same open file. A video wallpaper (Omarchy can set one) or anything
// else gets no answer, so the text keeps the theme's color. The helper
// bounds ImageMagick's memory, disk, time and threads and reads one frame;
// its width, height and area limits are set here.
//
// ask(question) asks (question: what the caller asks about, handed back);
// answered(answer, question) gives Look.clearAnswer's result ("" when the
// run failed, timed out, or said anything else) and the question it
// answers, so the caller can ignore one it has moved on from.
Item {
  id: sampler
  visible: false

  property int barSize: 26
  property color text: "white"
  property color contrast: "black"
  signal answered(string answer, string question)

  // The picture is opened once (fd 3) after a first look at the path (so
  // a pipe there is never opened), and everything after works on that one
  // file: its type, size and first bytes, and Omarchy's helper, handed
  // /dev/fd/3 (it and ImageMagick reopen the same file through it). A file
  // put at the path after the checks is never the one handed on.
  readonly property string script: 'set -o pipefail\n'
    + 'bg=$(readlink -e -- "$HOME/.local/state/omarchy/current/background") && [ -f "$bg" ] || exit 0\n'
    + 'exec 3< "$bg" || exit 0\n'
    + '[ -f /dev/fd/3 ] && [ "$(stat -L -c %s /dev/fd/3)" -le 67108864 ] || exit 0\n'
    + 'case $(head -c 12 <&3 | od -An -tx1 | tr -d " \\n") in ffd8ff*|89504e470d0a1a0a*|52494646????????57454250) ;; *) exit 0 ;; esac\n'
    + 'MAGICK_WIDTH_LIMIT=16384 MAGICK_HEIGHT_LIMIT=16384 MAGICK_AREA_LIMIT=128MP "$@" --background /dev/fd/3 | head -c 64'

  property bool waiting: false
  property bool again: false
  // The newest question, and the one the run now going answers.
  property string latest: ""
  property string asked: ""
  // Exits still owed by runs the backstop gave up on: each belongs to an
  // old run, never to the one waiting now.
  property int staleExits: 0

  function ask(question) {
    sampler.latest = String(question)
    if (sampler.waiting) {
      sampler.again = true
      return
    }
    sampler.waiting = true
    sampler.asked = sampler.latest
    proc.command = ["timeout", "-k", "1", "8", "bash", "-c", sampler.script, "sample",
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
      sampler.ask(sampler.latest)
      return
    }
    sampler.answered(Look.clearAnswer(text), sampler.asked)
  }
}
