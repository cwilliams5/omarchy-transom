// The clear bar's text color and mist (Omarchy's background "none").
//
// Omarchy's clear top bar asks omarchy-bar-text-color which of two theme
// colors reads best on the wallpaper strip under it. The answer is one of
// them ("#rrggbb"), or "mist" when neither does: then a soft band of the
// bar's color goes behind the bar, and the text keeps the theme's color.
// Transom asks the same about the strip under the bottom bar
// (WallpaperSample.qml).

// The helper's answer, checked: "#rrggbb" (lower case), "mist", or ""
// for anything else (no answer: the theme's text color, no mist).
function clearAnswer(text) {
  var s = String(text || "").trim()
  if (s === "mist") return "mist"
  return /^#[0-9A-Fa-f]{6}$/.test(s) ? s.toLowerCase() : ""
}

// A color as "#rrggbb", the form the helper takes (alpha left out).
function hex(color) {
  function part(value) {
    var n = Math.max(0, Math.min(255, Math.round(Number(value) * 255)))
    return (n < 16 ? "0" : "") + n.toString(16)
  }
  return "#" + part(color.r) + part(color.g) + part(color.b)
}

if (typeof module !== "undefined") {
  module.exports = { clearAnswer: clearAnswer, hex: hex }
}
