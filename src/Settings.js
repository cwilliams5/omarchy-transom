// Reads a widget's settings from its layout entry (transom.json) against the widget's
// spec. Each widget model (TasksModel.js, TrayModel.js) exports a spec:
//
//   { name: { default: …, choices: [...]?, min: n?, max: n? } }
//
// The default's type says what's accepted. A string with choices takes one
// of them; a boolean takes true or false; a number takes any number, rounded
// and clamped to min..max; a list ([]) takes a list of non-empty strings,
// or, with item: function(value, index), whatever that function makes of
// each element (null skips it). Any rule can instead have
// accept: function(value), returning the value to use, or undefined to
// reject it (hint then says what's wanted).
// Anything else is ignored and reported, so a typo never breaks the bar.

// A value from the settings file, as a problem message shows it: numbers,
// true, false and null as they are, text cut at 40 characters, a list or
// an object only by kind. A message is logged, and the log is no place
// for a whole entry (an app list, a name, a command an old version ran).
function briefly(value) {
  if (typeof value === "string") return JSON.stringify(value.length > 40 ? value.slice(0, 39) + "…" : value)
  if (Array.isArray(value) || (value && typeof value.length === "number" && typeof value !== "function")) return "a list"
  if (value && typeof value === "object") return "an object"
  return String(JSON.stringify(value))
}

// A list from QML as a plain array. A list that came through a QML property
// (a layout entry handed to a widget) can arrive as a Qt sequence,
// which Array.isArray rejects but which still has length and indexes.
function toList(value) {
  if (!value || typeof value === "string") return null
  if (Array.isArray(value)) return value
  if (typeof value.length !== "number") return null
  var out = []
  for (var i = 0; i < value.length; i++) out.push(value[i])
  return out
}

// Returns { settings, problems }: every setting (default unless the entry
// has a valid value), and a sentence for each value that was ignored. A
// setting whose default acts on windows or apps can name a `safe` value:
// a value that's there but invalid falls back to that instead of the
// default, so a typo meant to turn it off ("Nothing") never leaves it on.
function parse(entry, spec) {
  var source = entry && typeof entry === "object" ? entry : {}
  var settings = {}
  var problems = []
  for (var key in spec) {
    var rule = spec[key]
    var fallback = rule.default
    settings[key] = Array.isArray(fallback) ? fallback.slice() : fallback
    if (!(key in source) || source[key] === undefined) continue
    var value = source[key]
    var shown = briefly(value)
    var problemsBefore = problems.length
    if (rule.accept) {
      var accepted = rule.accept(value)
      if (accepted !== undefined) settings[key] = accepted
      else problems.push(key + " must be " + (rule.hint || "valid") + " (got " + shown + ")")
    } else if (rule.choices) {
      if (rule.choices.indexOf(value) >= 0) settings[key] = value
      else problems.push(key + " must be one of " + rule.choices.join(", ") + " (got " + shown + ")")
    } else if (typeof fallback === "boolean") {
      if (typeof value === "boolean") settings[key] = value
      else problems.push(key + " must be true or false (got " + shown + ")")
    } else if (typeof fallback === "number") {
      if (typeof value === "number" && isFinite(value)) {
        var min = rule.min !== undefined ? rule.min : -Infinity
        var max = rule.max !== undefined ? rule.max : Infinity
        settings[key] = Math.round(Math.max(min, Math.min(max, value)))
      } else {
        problems.push(key + " must be a number (got " + shown + ")")
      }
    } else if (Array.isArray(fallback)) {
      var list = toList(value)
      if (list === null) {
        problems.push(key + " must be a list like [\"name\"] (got " + shown + ")")
      } else if (rule.item) {
        settings[key] = []
        for (var n = 0; n < list.length; n++) {
          var made = rule.item(list[n], n)
          if (made) settings[key].push(made)
          else if (made !== undefined) problems.push(key + " skipped entry " + (n + 1) + " (" + briefly(list[n]) + ")")
        }
      } else {
        settings[key] = list.filter(function(item) { return typeof item === "string" && item.trim() !== "" })
          .map(function(item) { return item.trim() })
        if (settings[key].length !== list.length) problems.push(key + " skipped entries that aren't names")
      }
    }
    if (problems.length > problemsBefore && rule.safe !== undefined) settings[key] = rule.safe
  }
  // id and enabled belong to the bar, not the widget: every entry may have them.
  for (var extra in source) {
    if (extra !== "id" && extra !== "enabled" && !Object.prototype.hasOwnProperty.call(spec, extra)) problems.push("unknown setting " + extra)
  }
  return { settings: settings, problems: problems }
}

// Reads the settings file's text (transom.json):
// { layout, problems }. layout is null when the text isn't a JSON object.
// Otherwise: each section in sections ("left", "center", "right") as a list
// of entries with a string id; "bar" when it's an object; and every other
// top-level key as it is, so a save never drops it. Anything left out is
// said in problems. The service refuses to save while there are any, so a
// file it doesn't fully understand is never overwritten (a typo in it
// would otherwise let the next click replace the whole file).
function readLayout(text, sections) {
  var parsed
  try {
    parsed = JSON.parse(text)
  } catch (error) {
    return { layout: null, problems: ["it isn't valid JSON (" + (error && error.message ? error.message : error) + ")"] }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return { layout: null, problems: ["it isn't a JSON object"] }
  var own = function(key) { return Object.prototype.hasOwnProperty.call(parsed, key) }
  var layout = {}
  var problems = []
  for (var key in parsed) {
    if (!own(key) || key === "bar" || sections.indexOf(key) >= 0) continue
    // A "__proto__" key is kept as a key (assigned, it would set the
    // object's prototype and be dropped on the next save).
    Object.defineProperty(layout, key, { value: parsed[key], enumerable: true, writable: true, configurable: true })
  }
  if (own("bar")) {
    if (parsed.bar && typeof parsed.bar === "object" && !Array.isArray(parsed.bar)) layout.bar = parsed.bar
    else problems.push("\"bar\" must be an object")
  }
  for (var s = 0; s < sections.length; s++) {
    var name = sections[s]
    layout[name] = []
    if (!own(name)) continue
    if (!Array.isArray(parsed[name])) {
      problems.push("\"" + name + "\" must be a list")
      continue
    }
    layout[name] = parsed[name].filter(function(entry) {
      return !!entry && typeof entry === "object" && typeof entry.id === "string" && entry.id !== ""
    })
    var dropped = parsed[name].length - layout[name].length
    if (dropped > 0) problems.push("\"" + name + "\" has " + dropped + (dropped === 1 ? " entry" : " entries") + " without an \"id\"")
  }
  return { layout: layout, problems: problems }
}

// The layout to run on while the user's file has never been read whole
// this session (broken at start-up): as given (the defaults), minus anything
// that closes or launches, which the user may have switched off in the file
// that can't be read.
function safeLayout(layout, sections) {
  var out = JSON.parse(JSON.stringify(layout || {}))
  for (var s = 0; s < sections.length; s++) {
    var list = Array.isArray(out[sections[s]]) ? out[sections[s]] : []
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === "tasks") list[i].middleClick = "nothing"
      if (list[i].id === "tray") list[i].replaceLeftClick = false
    }
  }
  return out
}

// Every setting's default, as a plain object.
function defaults(spec) {
  var out = {}
  for (var key in spec) out[key] = Array.isArray(spec[key].default) ? spec[key].default.slice() : spec[key].default
  return out
}

// A change to a list setting, for updateWidget: change(list) gets the list
// as the file has it when the change is saved (read afresh, CLAUDE.md rule
// 19), parsed by the widget's spec as the bar parses it, and returns the
// new list. Worked out from what the bar showed instead, it would write
// over a hand edit to the same list that the bar hadn't read yet.
function listEdit(spec, key, change) {
  return function(value) {
    var entry = {}
    entry[key] = value
    return change(parse(entry, spec).settings[key])
  }
}

// The settings file's text: pretty-printed, one value per line.
function toText(layout) {
  return escapeLoneSurrogates(JSON.stringify(layout, null, 2) + "\n")
}

// Qt's JSON.stringify leaves a lone surrogate (from an escaped one in the
// file, like "\ud800") as it is, and UTF-8 can't hold it: written out, it
// would be dropped (Qt's write leaves it out), a different value. Escaped again, it stays what it
// was. One can only be inside a string, where an escape is valid JSON.
function escapeLoneSurrogates(text) {
  var s = String(text)
  if (!/[\ud800-\udfff]/.test(s)) return s
  var out = ""
  for (var i = 0; i < s.length; i++) {
    var c = s.charCodeAt(i)
    var next = i + 1 < s.length ? s.charCodeAt(i + 1) : 0
    if (c >= 0xd800 && c <= 0xdbff && next >= 0xdc00 && next <= 0xdfff) {
      out += s.charAt(i) + s.charAt(i + 1)
      i++
    } else if (c >= 0xd800 && c <= 0xdfff) {
      out += "\\u" + c.toString(16)
    } else {
      out += s.charAt(i)
    }
  }
  return out
}

// How many bytes text takes as UTF-8, as it's written to disk and as
// read-capped counts it. A lone surrogate counts as 3 bytes (as U+FFFD
// would), more than Qt writes (it drops one): toText escapes them first, so
// none reaches the count.
function utf8Length(text) {
  var s = String(text)
  var bytes = 0
  for (var i = 0; i < s.length; i++) {
    var c = s.charCodeAt(i)
    if (c < 0x80) bytes += 1
    else if (c < 0x800) bytes += 2
    else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length && s.charCodeAt(i + 1) >= 0xdc00 && s.charCodeAt(i + 1) <= 0xdfff) {
      bytes += 4
      i++
    } else bytes += 3
  }
  return bytes
}

// Whether text, written out, would be over cap bytes. Every UTF-16 unit is
// one to three bytes, so most texts are settled without counting.
function overCap(text, cap) {
  var s = String(text)
  if (s.length > cap) return true
  if (s.length * 3 <= cap) return false
  return utf8Length(s) > cap
}

if (typeof module !== "undefined") {
  module.exports = { toList: toList, parse: parse, defaults: defaults, readLayout: readLayout, safeLayout: safeLayout, listEdit: listEdit,
    utf8Length: utf8Length, overCap: overCap, toText: toText, escapeLoneSurrogates: escapeLoneSurrogates }
}
