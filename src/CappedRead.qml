import QtQuick
import Quickshell.Io

// Reads one small file without the shell opening it (CLAUDE.md, rule 23):
// read-capped prints it if it's a regular file of at most `cap` bytes,
// under a deadline that wraps the whole read. The text it prints is the
// snapshot; nothing reopens the file. A watch-only FileView next to it
// says when to read again.
//
// read() starts a read; one already running is followed by one more
// (`again`), so the last change is always read. done(state, text) says how
// it went: "ok" (text is the file), "missing", "notfile" (a pipe, socket,
// device or folder, or a link to one), "large" (over the cap), "notutf8"
// (bytes that aren't UTF-8 text),
// "unreadable", or "slow" (past the deadline, or it never started); with
// `digest`, the SHA-256 of what was read and the file it came from,
// <sha256>@<dev>:<inode> (for write-swap: a save replaces only that file,
// holding that); for a missing file the folder it was missing from,
// -@<dev>:<inode> ("-" if its folder is missing too); else "".
Item {
  id: reader
  visible: false

  property string path: ""
  property int cap: 262144
  property string script: ""
  // Each read also gives the digest of what it read (read-capped --digest).
  property bool digest: false
  // Each read also makes the file private if it isn't (read-capped
  // --private: Transom's own file only).
  property bool makePrivate: false
  signal done(string state, string text, string digest)

  property bool again: false
  property bool waiting: false
  // Exits still owed by runs the backstop gave up on: each belongs to an
  // old run, never to the one waiting now.
  property int staleExits: 0

  function read() {
    if (reader.path === "" || reader.script === "") return
    if (reader.waiting) { reader.again = true; return }
    reader.waiting = true
    proc.command = ["timeout", "-k", "1", "2", reader.script].concat(reader.digest ? ["--digest"] : [], reader.makePrivate ? ["--private"] : [], [reader.path, String(reader.cap)])
    proc.running = true
    backstop.restart()
  }

  // A Process that can't start sends no exit: give up on it after a while.
  Timer {
    id: backstop
    interval: 5000
    onTriggered: {
      // A run that's still alive will report its exit later: that exit is
      // this run's, so the next read doesn't take it for its own.
      if (proc.running) reader.staleExits++
      proc.running = false
      reader.finish(-1, true)
    }
  }

  Process {
    id: proc
    // output-capped: read-capped prints at most the cap it's given (and a digest line).
    stdout: StdioCollector { id: out }
    // After the collector has the whole output (Qt delivers it before the
    // exit, but let any queued text land first).
    onExited: function(code, status) {
      if (reader.staleExits > 0) {
        reader.staleExits--
        return
      }
      backstop.stop()
      Qt.callLater(reader.finish, code, status !== 0)
    }
  }

  // read-capped's exit codes; 124 and a kill are timeout's (past the
  // deadline).
  function stateOf(code, killed) {
    if (killed || code === 124 || code === 137 || code < 0) return "slow"
    if (code === 0) return "ok"
    if (code === 3) return "missing"
    if (code === 4) return "notfile"
    if (code === 5) return "large"
    if (code === 7) return "notutf8"
    return "unreadable"
  }

  function finish(code, killed) {
    if (!reader.waiting) return
    reader.waiting = false
    var state = reader.stateOf(code, killed)
    var text = state === "ok" ? String(out.text) : ""
    var sum = ""
    if (state === "missing" && reader.digest) {
      var folder = String(out.text).trim()
      sum = /^-@[0-9]+:[0-9]+$/.test(folder) ? folder : "-"
    }
    if (state === "ok" && reader.digest) {
      // The first line is the digest; a run that printed none is no read.
      var line = text.indexOf("\n")
      sum = line > 0 ? text.slice(0, line) : ""
      if (!/^[0-9a-f]{64}@[0-9]+:[0-9]+$/.test(sum)) state = "unreadable"
      text = state === "ok" ? text.slice(line + 1) : ""
    }
    reader.done(state, text, sum)
    if (reader.again) {
      reader.again = false
      reader.read()
    }
  }
}
