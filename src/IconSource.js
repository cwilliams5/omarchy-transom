// Which icon references may reach a Qt Image (tests in tests/run.js).
//
// Apps control some of the strings that end up as icon sources: a window's
// app id, a tray menu entry's icon. Qt's Image loads whatever URL it is
// given, network included, so an app could otherwise make the shell fetch
// a URL of its choosing. Two rules:
//
//   themeName(value)  a string an app controls is only ever a theme icon
//                     name: letters, digits and . _ + - (no URL, no path)
//   resolve(value)    any icon reference becomes a local URL or nothing:
//                     image:// (Quickshell's icon providers), file:// (a
//                     path) or qrc:. http, https and every other scheme
//                     are refused.
//   appIcon(value)    an icon an app names for its own menu entries: a
//                     theme icon by name, or Quickshell's in-memory
//                     pixmaps; never a file. Quickshell's icon provider
//                     reads image://icon/<name>?path=<folder> from that
//                     folder when the theme has no such icon, on the UI
//                     thread, so an app could hang the shell with a pipe
//                     there: the folder is dropped and the name stays.
//   trayIcon(value)   a tray icon: a picture the app sent (Quickshell's own
//                     image:// provider) as it is; a name-based one only as
//                     the theme icon of that name. Never a file the app
//                     chose (see the function).

function themeName(value) {
  var text = String(value || "").trim()
  return /^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(text) ? text : ""
}

function isLocalUrl(url) {
  return /^(image|file):\/\//i.test(String(url || "")) || /^qrc:/i.test(String(url || ""))
}

// value: a theme icon name, an absolute path, a ~/ path, or a URL.
// iconPath(name): the theme's URL for an icon name ("" if none).
// home: the home folder, for ~/ paths.
function resolve(value, iconPath, home) {
  var text = String(value || "").trim()
  if (!text) return ""
  if (/^[A-Za-z][A-Za-z0-9+.-]*:/.test(text)) return isLocalUrl(text) ? text : ""
  if (text.charAt(0) === "/") return "file://" + text
  if (text.indexOf("~/") === 0) return home ? "file://" + home + text.slice(1) : ""
  var name = themeName(text)
  return name && iconPath ? String(iconPath(name) || "") : ""
}

// value: what Quickshell gives for a tray menu entry's icon (an image://
// URL, or an icon name). iconPath(name): the theme's URL for a name.
function appIcon(value, iconPath) {
  var text = String(value || "").trim()
  if (!text) return ""
  if (/^image:\/\//i.test(text)) {
    var icon = /^image:\/\/icon\/([^?]*)/i.exec(text)
    if (!icon) return text
    return icon[1] && icon[1].indexOf("/") < 0 ? "image://icon/" + icon[1] : ""
  }
  var name = themeName(text)
  return name && iconPath ? String(iconPath(name) || "") : ""
}

// value: SystemTrayItem.icon. Quickshell makes every name-based tray icon
// image://icon/<name>?path=<the app's folder>, and loads an absolute name
// as that file: a file the app chose, read in the shell (a pipe there would
// hang it; decoding an app's file is the marketplace reviewer's concern,
// as for menu icons, #13977). So a name counts only when the theme has it:
// iconPath(name) asks (Quickshell.iconPath(name, true): the provider itself
// never fails, it draws a placeholder). "" otherwise: the caller falls back
// to the app's launcher icon. A picture sent over D-Bus (Chrome's) comes
// from Quickshell's own provider, in memory, and passes.
function trayIcon(value, iconPath) {
  var text = String(value || "").trim()
  if (!/^image:\/\//i.test(text)) return ""
  var icon = /^image:\/\/icon\/([^?]*)/i.exec(text)
  if (!icon) return text
  var name = themeName(icon[1])
  return name && iconPath ? String(iconPath(name) || "") : ""
}

if (typeof module !== "undefined") {
  module.exports = { themeName: themeName, isLocalUrl: isLocalUrl, resolve: resolve, appIcon: appIcon, trayIcon: trayIcon }
}
