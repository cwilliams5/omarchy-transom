// The release layout (CLAUDE.md, rule 7): which widgets, in which section,
// used until ~/.config/omarchy/transom.json exists, and copied into it by
// the first save. The layout only, never a setting's value: a value written
// into the user's file stays even when its default changes later. Each
// widget's settings have their defaults in its spec.
//
// A constant, not a file: a file in the plugin's folder would be one more
// read in the shell (rule 23). Tests in tests/run.js.

function layout() {
  return {
    left: [],
    center: [{ id: "tasks" }],
    right: [{ id: "tray" }, { id: "showdesktop" }]
  }
}

if (typeof module !== "undefined") {
  module.exports = { layout: layout }
}
