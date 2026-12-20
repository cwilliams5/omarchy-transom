import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import Quickshell.Services.SystemTray
import "Settings.js" as Settings
import "Defaults.js" as Defaults
import "TasksModel.js" as TasksModel
import "TrayModel.js" as TrayModel
import "Reorder.js" as Reorder
import "QuickLaunchModel.js" as QuickLaunchModel
import "TopBarWidget.js" as TopBarWidget
import "Registry.js" as Registry
import "IconStyle.js" as IconStyle
import "Hosting.js" as Hosting
import "Look.js" as Look

// Transom: a Windows-style taskbar along the bottom edge of every screen. It
// takes its look from Omarchy's top bar (theme colors, font, height, and the
// clear/glassy/opaque background in shell.json), and holds widgets in
// left/center/right sections. Widgets live in widgets/.
//
// Which widgets go where, and their settings: ~/.config/omarchy/transom.json
// (the user's), or the release layout (Defaults.js) until that file exists. The
// user's file is outside the plugin folder on purpose: Omarchy reloads the
// whole plugin when anything in its folder changes, and the bar writes the
// file itself when settings change from its menus.
//
// Omarchy's "bar" plugin kind replaces the top bar rather than adding one,
// so this is a service plugin that opens its own layer-shell windows.
Item {
  id: root

  // Injected by the Omarchy service-plugin host. For a third-party plugin,
  // shell is a narrow API: barConfig (the bar section of shell.json) and bar
  // (the top bar's size and hidden state).
  property var shell: null
  property var manifest: null
  // Omarchy's bar widget catalogue, so its own widgets can be hosted here
  // (widgets/OmarchyWidget.qml). Also injected by the host.
  property var barWidgetRegistry: null

  // The plugin's folder (the code is in its src/; minimize stays at the top,
  // where users' Super+M lines point).
  readonly property string pluginDir: String(Qt.resolvedUrl("..")).replace(/^file:\/\//, "").replace(/\/$/, "")

  // ------------------------------------------------------------------ look

  readonly property var barConfig: shell && shell.barConfig ? shell.barConfig : ({})
  // The same choice the top bar reads: opaque, glassy or none (clear). A
  // config from before "background" existed says transparent instead.
  readonly property string look: barConfig.background || (barConfig.transparent === true ? "none" : "opaque")
  readonly property color themeBackground: Commons.Color.bar.background
  // Glassy matches the top bar's glassBackground. The blur behind it comes
  // from Hyprland's layer rule for the omarchy-bar namespace (BarWindow.qml).
  readonly property color background: look === "none" ? "transparent"
    : look === "glassy" ? Qt.rgba(themeBackground.r, themeBackground.g, themeBackground.b, Math.min(themeBackground.a, 0.35))
    : themeBackground
  readonly property color themeText: Commons.Color.bar.text
  // On a clear bar the wallpaper decides, as on Omarchy's clear top bar
  // (Look.js): what's drawn on the bar takes the theme color that reads
  // best on the strip under it, or keeps the theme's when neither does and
  // the mist goes behind the bar (BarWindow.qml). An answer counts only for
  // the question it answers (clearQuestion, below): never one about an
  // older wallpaper, theme or size.
  readonly property bool clear: look === "none"
  property string clearAnswer: ""
  property string clearAnswerFor: ""
  // What the bar shows. While it stays clear and a newer question is being
  // asked (a wallpaper or theme switch), the last answer, as Omarchy's bar
  // keeps its color until the new one lands; coming back to a clear bar,
  // only an answer to the current question.
  property string clearShown: ""
  onClearChanged: root.clearShown = root.clear && root.clearAnswerFor === root.clearQuestion ? root.clearAnswer : ""
  readonly property bool mist: clear && clearShown === "mist"
  // Two text colors, as on Omarchy's bar: foreground, the theme's, for
  // cards, menus and hosted widgets' panels (drawn on the theme's
  // background); barForeground for what's drawn on the bar itself.
  // barForegroundInverse is the other of the theme's two, for text on a
  // patch of barForeground (the taskbar's count bubbles).
  readonly property color foreground: themeText
  // barForegroundInverse is also what's behind the bar as far as an icon's
  // shading goes (AppIcon's backdrop): the theme's bar color, or on a clear
  // bar whose text took the theme's background, the theme's text color.
  readonly property bool clearColored: clear && clearShown.charAt(0) === "#"
  readonly property color barForeground: clearColored ? clearShown : themeText
  readonly property color barForegroundInverse: clearColored && clearShown !== Look.hex(themeText) ? themeText : Commons.Color.bar.background
  readonly property color urgent: Commons.Color.bar.active
  readonly property string fontFamily: Style.font.family
  readonly property int barSize: Style.bar.sizeHorizontal
  // Asked whenever the look, the theme's colors, the bar's size or the
  // wallpaper change, never on a window event; a burst (a theme switch) asks
  // once. At start too: Omarchy's host hands the service its shell after
  // creating it, so the look turns clear then. Omarchy's bar asks about the
  // same two colors.
  property int wallpaperChanges: 0
  readonly property string clearQuestion: clear
    ? [Look.hex(themeText), Look.hex(Commons.Color.background), barSize, wallpaperChanges].join(" ") : ""
  // Not clear (the question is ""), nothing is asked, even by an ask
  // still waiting on its timer when the bar stopped being clear.
  onClearQuestionChanged: if (root.clearQuestion !== "") clearAsk.restart()
  Timer {
    id: clearAsk
    interval: 300
    onTriggered: if (root.clearQuestion !== "") wallpaperSample.ask(root.clearQuestion)
  }
  WallpaperSample {
    id: wallpaperSample
    barSize: root.barSize
    text: root.themeText
    contrast: Commons.Color.background
    onAnswered: function(answer, question) { root.takeClearAnswer(answer, question) }
  }
  // An answer to a question the bar has moved on from (the wallpaper, the
  // theme or the size changed while it ran) is dropped: the newer one is
  // being asked.
  function takeClearAnswer(answer, question) {
    if (question !== root.clearQuestion) return
    root.clearAnswer = answer
    root.clearAnswerFor = question
    root.clearShown = answer
  }
  // Omarchy points current/background at the wallpaper; current/theme is a
  // folder, and a watch on it sees current/ change too (Omarchy's bar
  // watches the same path, in the same place). Watch-only (rule 23).
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme"
    preload: false
    watchChanges: true
    printErrors: false
    onFileChanged: root.wallpaperChanges++
  }

  // Omarchy's top bar is toggled off (omarchy-toggle-bar).
  readonly property bool topBarHidden: !!(shell && shell.bar && shell.bar.barHidden)
  // The taskbar hides with it, unless the bar option hideWithTopBar is off
  // (Transom as the only bar, the more Windows-like setup).
  readonly property bool hidden: topBarHidden && root.settings.hideWithTopBar !== false

  // --------------------------------------------------------------- widgets

  // Widget ids the layout can use, and the file each one loads.
  readonly property var widgets: ({
    "tasks": "widgets/Tasks.qml",
    "quicklaunch": "widgets/QuickLaunch.qml",
    "tray": "widgets/Tray.qml",
    "showdesktop": "widgets/ShowDesktop.qml"
  })

  // Omarchy's own bar widgets the bar menu offers, as [{ id, name }] sorted
  // by name (Hosting.menuList: not its tray, not other plugins' widgets).
  readonly property var omarchyWidgetList: Hosting.menuList(root.barWidgetRegistry ? root.barWidgetRegistry.widgets : null)

  // The top bar's layout (shell.json bar.layout), e.g. for the tray to leave
  // out an app icon a top-bar widget already shows.
  readonly property var topBarLayout: barConfig.layout || ({})

  // One popup open at a time across the bar, as on Omarchy's top bar. A
  // widget opening a menu, flyout or panel claims the bar; the previous
  // owner's closePopups() runs. A click on empty bar space closes it.
  property var popupOwner: null
  // The bar window (screen) the open popup belongs to: owners say with
  // their panel property. An auto-hidden bar stays up only for its own.
  property var popupWindow: null

  function claimPopup(owner) {
    if (root.popupOwner && root.popupOwner !== owner && typeof root.popupOwner.closePopups === "function")
      root.popupOwner.closePopups()
    root.popupOwner = owner
    root.popupWindow = owner && owner.panel ? owner.panel : null
  }

  // Whether the popup that claimed the bar is still open. Owners say so
  // with popupVisible.
  readonly property bool popupOpen: !!popupOwner && popupOwner.popupVisible === true

  function dismissPopups() {
    if (root.popupOwner && typeof root.popupOwner.closePopups === "function") root.popupOwner.closePopups()
    root.popupOwner = null
    root.popupWindow = null
  }

  // Whether id is a bar widget from Omarchy's catalogue this bar can host
  // (omarchy.network...; never Transom's own, Hosting.canHost).
  function isOmarchyWidget(id) {
    return Hosting.canHost(id, root.barWidgetRegistry ? root.barWidgetRegistry.widgets : null)
  }

  // Where Omarchy's own bar has a widget, and whether it can't show here
  // until that bar has it too (Omarchy 4.6; Hosting.js).
  function topBarPlace(id) { return Hosting.topBarPlace(root.topBarLayout, id) }
  function widgetNeedsDrawer(id) {
    return Hosting.needsDrawer(id, root.barWidgetRegistry ? root.barWidgetRegistry.widgets : null, root.topBarLayout)
  }
  // Whether any widget on the menu's page is in that state (its note).
  readonly property bool someNeedDrawer: root.omarchyWidgetList.some(function(widget) { return root.widgetNeedsDrawer(widget.id) })
  // How many of them are on this bar, so blank: the menu's first page says
  // so, or an update to Omarchy 4.6 would leave gaps and no hint where to
  // look.
  readonly property int blankWidgets: root.omarchyWidgetList.filter(function(widget) {
    return root.widgetEnabled(widget.id) && root.widgetNeedsDrawer(widget.id)
  }).length

  // Widgets Omarchy was asked to put in the drawer and didn't (a clone of
  // the widget is on its bar, or the shell didn't answer), so their row
  // stops promising a fix and a click takes them off this bar again.
  property var notAdded: []

  // What a row of the menu's "Omarchy widgets" page says after the name.
  function omarchyWidgetNote(id) {
    return Hosting.rowNote(root.widgetEnabled(id), root.widgetNeedsDrawer(id), root.notAdded.indexOf(id) >= 0, root.topBarPlace(id))
  }

  // A click on a row of that page. Ticked on, or ticked but blank: the
  // widget goes on this bar and, when Omarchy hasn't built it, first in the
  // top bar's drawer, which gets it built without showing it there. Ticked
  // off: it leaves this bar, and the drawer too if Transom put it there.
  // Omarchy is asked once the change here is saved, and not if another
  // click came since (that one's own save decides).
  function toggleOmarchyWidget(id) {
    if (!root.omarchyWidgetList.some(function(widget) { return widget.id === id })) return
    var on = !root.widgetEnabled(id) || (root.widgetNeedsDrawer(id) && root.notAdded.indexOf(id) < 0)
    root.updateWidget(id, { enabled: on ? undefined : false }, function(saved) {
      if (!saved || root.widgetEnabled(id) !== on) return
      if (on) root.putInDrawer(id)
      else root.takeFromDrawer(id)
    }, true)
  }

  // Omarchy changes its own top bar, by its own commands (it writes its own
  // shell.json), only on a click (CLAUDE.md rule 1). What Transom put in the
  // drawer carries a mark on its entry there (Hosting.MARK, set by
  // Omarchy's setBarWidget once the layout shows the widget arrived), and
  // only a marked entry is ever taken out: the proof sits on the entry, so a
  // copy the user put there (without the mark) is never Transom's. (The mark
  // goes where Omarchy moves the entry, so Transom's entry dragged out and
  // back is still Transom's.) Omarchy's layout is up to date by the time its
  // command returns, so it's what's judged, never the command's answer
  // ("ok" also comes when Omarchy did nothing, as with a clone on its bar).
  function putInDrawer(id) {
    if (!root.widgetNeedsDrawer(id)) return
    console.log("transom: putting " + id + " in the top bar's drawer, so Omarchy builds it (omarchy-shell shell putBarWidget)")
    root.shellCall(["omarchy-shell", "shell", "putBarWidget", id, JSON.stringify({ section: "tray", index: 0 })], function() {
      var added = root.topBarPlace(id) === "drawer"
      root.notAdded = Hosting.withId(root.notAdded, id, !added)
      if (!added) {
        console.warn("transom: Omarchy didn't put " + id + " in the top bar's drawer (is a clone of it on the top bar?)")
        return
      }
      root.markInDrawer(id, true)
    })
  }

  // The mark, judged as the put is: by the layout once the command is over.
  // Not there (the command failed, was dropped, or timed out): asked once
  // more, then said, since without it unticking can't take the widget out
  // again and its hidden copy would run on.
  function markInDrawer(id, again) {
    root.shellCall(["omarchy-shell", "shell", "setBarWidget", id, Hosting.MARK, JSON.stringify(Hosting.OWN_ID), JSON.stringify({ section: "tray" })], function() {
      if (Hosting.placedHere(root.topBarLayout, id) || root.topBarPlace(id) !== "drawer") return
      if (again) {
        root.markInDrawer(id, false)
        return
      }
      console.warn("transom: " + id + " is in the top bar's drawer but couldn't be marked as Transom's; unticking won't take it out")
      notices.run(["notify-send", "-a", "Transom", "A widget Transom put in the top bar's drawer isn't marked",
        id + " is in the drawer, but Omarchy didn't take Transom's mark on it, so unticking it here won't take it out: drag it off the drawer to remove it."], { deadline: 5 })
    })
  }

  // Only a marked entry, and only while the drawer has the only copy: moved
  // onto the bar, it's the user's from then on (Omarchy would take the first
  // copy it finds).
  function takeFromDrawer(id) {
    if (!Hosting.placedHere(root.topBarLayout, id)) return
    console.log("transom: taking " + id + " out of the top bar's drawer (omarchy-shell shell setPluginEnabled)")
    root.shellCall(["omarchy-shell", "shell", "setPluginEnabled", id, "false"])
  }

  // Omarchy hands over its widget catalogue a moment after the plugin
  // (re)loads, sometimes in pieces, and its widgets load as their ids
  // arrive. An id still missing once it has settled (2 s after it first
  // arrives) is said once: a typo in transom.json, or a widget that's gone.
  readonly property bool catalogueReady: !!(root.barWidgetRegistry && root.barWidgetRegistry.widgets
    && Object.keys(root.barWidgetRegistry.widgets).length > 0)
  property bool catalogueSettled: false
  onCatalogueReadyChanged: if (root.catalogueReady && !root.catalogueSettled) catalogueSettle.restart()
  Timer {
    id: catalogueSettle
    interval: 2000
    onTriggered: root.catalogueSettled = true
  }
  property var unknownWidgetsSaid: Object.create(null)

  function widgetUrl(id) {
    var key = String(id || "")
    if (Object.prototype.hasOwnProperty.call(root.widgets, key)) return Qt.resolvedUrl(root.widgets[key])
    if (root.isOmarchyWidget(key)) return Qt.resolvedUrl("widgets/OmarchyWidget.qml")
    if (Hosting.NOT_HOSTED.indexOf(key) >= 0 && !(key in root.unknownWidgetsSaid)) {
      root.unknownWidgetsSaid[key] = true
      console.warn("transom: " + key + " isn't hosted here: its copy would run its own usage updates with this bar's settings, not the top bar's provider choices")
    } else if (root.catalogueSettled && !(key in root.unknownWidgetsSaid)) {
      root.unknownWidgetsSaid[key] = true
      console.warn("transom: no widget called \"" + key + "\" (known: " + Object.keys(root.widgets).join(", ") + ", and Omarchy's)")
    }
    return ""
  }

  // ---------------------------------------------------- layout and settings

  readonly property string configPath: Quickshell.env("HOME") + "/.config/omarchy/transom.json"
  readonly property var sections: ["left", "center", "right"]
  // Where a widget goes when it's switched on but isn't in the file at all.
  readonly property var homeSection: ({ "tasks": "center", "quicklaunch": "left", "tray": "right", "showdesktop": "right" })

  readonly property var defaultLayout: Defaults.layout()
  // Every entry, switched on or not. shownLayout is what the bar draws.
  property var layout: defaultLayout
  readonly property var shownLayout: {
    var out = {}
    for (var s = 0; s < root.sections.length; s++) {
      out[root.sections[s]] = (root.layout[root.sections[s]] || []).filter(function(entry) { return entry.enabled !== false })
    }
    return out
  }
  property bool userConfigExists: false
  // The file's text as last read or written, so our own write coming back
  // through the file watcher doesn't rebuild every widget a second time.
  property string layoutText: ""


  // Bar-wide options: the "bar" object at the top of the settings file.
  readonly property var barSettingsSpec: ({
    // See raiseSteps. Remove once Hyprland draws a focused maximized window
    // above floating ones (tracked as omacom/omarchy#16241; CLAUDE.md,
    // "Platform facts", says what to remove).
    maximizedRaiseWorkaround: { default: true },
    // "Lock the taskbar": nothing on the bar can be dragged.
    locked: { default: false },
    // Hyprland moves the pointer to a window focused by command. Off (the
    // default, as with Windows' taskbar), the bar's own clicks leave the
    // pointer where it is; nothing else changes (TasksModel.dispatchChunk).
    pointerToWindow: { default: false },
    // Show the taskbar. False hides it on every screen, from the top-bar
    // widget (BarWidget.qml) or `omarchy-shell transom hide`, but only
    // while that widget is on a bar with its icon showing: see taskbarShown.
    visible: { default: true },
    // Show the top-bar widget's icon. False leaves the widget on Omarchy's
    // bar taking no room, so it keeps Transom running (see
    // iconKeepsTransomOn) without being seen. Never together with a hidden
    // taskbar: one of the two stays as the way back.
    topBarIcon: { default: true },
    // App icons (the tray and quick launch): as they are, in grays, or in
    // shades of the theme's color. IconStyle.js decides each icon's style.
    iconStyle: { default: "color", choices: ["color", "mono", "themed"] },
    // Window icons (the taskbar buttons), the same three styles. The
    // focused window's button keeps its color unless iconStyleOn.activeWindow.
    windowIconStyle: { default: "color", choices: ["color", "mono", "themed"] },
    // The theme color "themed" uses: its accent (changes most visibly with
    // the theme) or its bar text color (matches Omarchy's widget glyphs).
    iconTint: { default: "accent", choices: ["accent", "text"] },
    // tray / quickLaunch: false keeps that one in color. activeWindow: the
    // focused window's button takes windowIconStyle too. inactiveWindows is
    // the older way to style window buttons (with iconStyle), still read
    // while windowIconStyle is "color".
    iconStyleOn: {
      default: { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: false },
      hint: "an object like {\"tray\": true, \"quickLaunch\": true, \"inactiveWindows\": false, \"activeWindow\": false}",
      accept: function(value) {
        if (!value || typeof value !== "object" || Array.isArray(value)) return undefined
        var out = { tray: true, quickLaunch: true, inactiveWindows: false, activeWindow: false }
        for (var key in value) {
          if (!Object.prototype.hasOwnProperty.call(out, key) || typeof value[key] !== "boolean") return undefined
          out[key] = value[key]
        }
        return out
      }
    },
    // Names (any part of an app id or name, any case) whose icons stay in color.
    iconStyleExceptions: { default: [] },
    // Windows' "Automatically hide the taskbar": hidden until the pointer
    // reaches the bottom edge, and windows get the space back.
    autohide: { default: false },
    // Hide while Omarchy's top bar is toggled off. Off keeps the taskbar up
    // then, for using it as the only bar.
    hideWithTopBar: { default: true },
    // How long after the pointer leaves the bar it hides (ms).
    autohideDelay: { default: 600, min: 0, max: 10000 },
    // How it appears and goes: at once, or sliding (a short slide).
    reveal: { default: "instant", choices: ["instant", "slide"] },
    // Which screens get a bar: "all", "primary" (Hyprland's first
    // monitor), or a list of monitor names like ["eDP-1"].
    screens: {
      default: "all",
      hint: "\"all\", \"primary\" or a list of monitor names",
      accept: function(value) {
        if (value === "all" || value === "primary") return value
        var list = Settings.toList(value)
        if (!list) return undefined
        list = list.filter(function(name) { return typeof name === "string" && name.trim() !== "" })
        return list.length > 0 ? list.map(function(name) { return name.trim() }) : undefined
      }
    }
  })
  readonly property var parsedBarSettings: Settings.parse(layout.bar, barSettingsSpec)
  readonly property var settings: parsedBarSettings.settings
  readonly property bool locked: settings.locked === true
  readonly property string iconStyle: settings.iconStyle
  // What window buttons get, older settings included (for the menus).
  readonly property string windowIconStyle: IconStyle.windowStyle(settings)

  // The style for one app's icon, given where it is (target: "tray",
  // "quickLaunch", "inactiveWindows" or "activeWindow") and its ids and
  // names, for iconStyleExceptions. IconStyle.styleFor has the rules.
  function iconStyleFor(names, target) {
    return IconStyle.styleFor(root.settings, target, Settings.toList(names) || [])
  }

  // Saves a new style for window buttons (from the menus).
  function setWindowIconStyle(style) {
    root.updateWidget("bar", IconStyle.windowStyleChanges(root.settings, style))
  }

  // Saves whether the focused window's button keeps its color.
  function setFocusedWindowColor(keep) {
    root.updateWidget("bar", IconStyle.focusedColorChanges(root.settings, keep))
  }

  // The color an icon of this style is drawn in: for themed, the theme's
  // accent or text color (iconTint); otherwise the text color, which
  // symbolic icons are always filled with: the bar's own on the bar, the
  // theme's on a card (the tray's flyout).
  function iconTintFor(style, onCard) {
    if (style === "themed" && root.settings.iconTint === "accent") return Commons.Color.accent
    return onCard ? root.foreground : root.barForeground
  }

  // ------------------------------------------------------ top-bar widget

  // Live copies of the optional top-bar widget (BarWidget.qml) using this
  // service; each counts itself while it exists.
  property int widgetCopies: 0
  // A live copy exists, or left less than a second ago (the top bar
  // rebuilds a widget now and then).
  property bool widgetLive: false
  onWidgetCopiesChanged: {
    if (root.widgetCopies > 0) {
      root.widgetLive = true
      widgetGoneTimer.stop()
    } else if (root.widgetLive) {
      widgetGoneTimer.restart()
    }
  }
  // For a while after start-up, Omarchy's layout listing the widget counts
  // too, until a copy has had time to count itself, so a hidden taskbar
  // doesn't flash up at every shell start. After that only a live copy is a
  // way back: a widget in the layout that never loads (broken by an update,
  // or a replacement bar that doesn't draw it) isn't.
  property int startupGraceMs: 10000
  property bool startupGrace: true
  Timer {
    interval: root.startupGraceMs
    running: root.startupGrace
    onTriggered: root.startupGrace = false
  }
  // The widget is on a bar (its icon showing or not).
  readonly property bool widgetOnBar: root.widgetLive || (root.startupGrace && TopBarWidget.inLayout(root.topBarLayout))
  // The bar option topBarIcon: the widget draws its icon.
  readonly property bool topBarIconShown: root.settings.topBarIcon !== false
  // Drawn or not: the bar option visible, which only counts while the
  // widget's icon is on a bar, since its "Show the taskbar" switch is the
  // way back. Take the widget off, or hide its icon, and the taskbar shows.
  readonly property bool taskbarShown: TopBarWidget.taskbarShown(root.shownAnyway ? undefined : root.settings.visible, root.widgetOnBar && root.topBarIconShown)
  onTaskbarShownChanged: if (!taskbarShown) root.dismissPopups()

  // Whether removing the widget would turn Transom off: Omarchy runs a
  // plugin with a widget only while the widget is on a bar, unless its id
  // is also in shell.json's plugins list (`omarchy plugin add --enable`
  // doesn't put it there). Read from shell.json, never written; while it
  // can't be read, assume not (no warning).
  property var shellPlugins: null
  readonly property bool iconKeepsTransomOn: root.widgetOnBar && TopBarWidget.listedInPlugins(root.shellPlugins) === false
  // Watched, never read in the shell (rule 23): CappedRead reads it.
  readonly property string shellJsonPath: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
  FileView {
    path: root.shellJsonPath
    preload: false
    watchChanges: true
    printErrors: false
    onFileChanged: shellRead.read()
  }
  CappedRead {
    id: shellRead
    path: root.shellJsonPath
    cap: 2097152
    script: root.readScript
    onDone: function(state, text) {
      var config = null
      if (state === "ok") {
        try { config = JSON.parse(text) } catch (error) { config = null }
      }
      root.shellPlugins = config && typeof config === "object" ? config.plugins : null
    }
  }

  // Shows or hides the widget's icon and saves it. Hiding it shows the
  // taskbar too, so one of the two is always there to bring the other back.
  // Showing it when the widget isn't on any bar (dragged off) puts it back.
  function setTopBarIconShown(on) {
    if (on && !root.widgetOnBar) {
      // Put back from the taskbar's own menu: the taskbar stays, even if
      // it was saved as hidden before the widget went (a saved "hidden"
      // otherwise applies again when the widget is back, and the bar
      // just clicked would vanish).
      root.putWidgetOnTopBar()
      root.updateWidget("bar", { topBarIcon: undefined, visible: undefined })
      return
    }
    if (on) root.updateWidget("bar", { topBarIcon: undefined })
    else root.updateWidget("bar", { topBarIcon: false, visible: undefined })
  }

  // Puts the widget back on Omarchy's top bar after it was dragged off, so
  // the taskbar can always bring back the widget, as the widget brings back
  // the taskbar. Done by Omarchy's own command (putBarWidget: only when the
  // widget isn't on the bar, in the section its manifest names), which
  // writes Omarchy's own shell.json as dragging a widget onto the bar does:
  // only on a click, like the other change to it Transom asks for
  // (toggleOmarchyWidget; CLAUDE.md rule 1).
  function putWidgetOnTopBar() {
    if (root.widgetOnBar) return "already on a bar"
    console.log("transom: putting the top-bar widget back (omarchy-shell shell putBarWidget)")
    root.shellCall(["omarchy-shell", "shell", "putBarWidget", TopBarWidget.PLUGIN_ID, "{}"])
    // Omarchy does it; this only asks (a reply that claimed it was done
    // would be success reported before it happened).
    return "asked Omarchy to put it back"
  }

  // When the last copy has been gone for a second, the taskbar shows
  // (taskbarShown). Nothing is written: a saved "hidden" applies again when
  // the widget comes back, as the user left it (a monitor change would
  // otherwise rewrite the file).
  Timer {
    id: widgetGoneTimer
    interval: 1000
    onTriggered: {
      if (root.widgetCopies > 0) return
      root.widgetLive = false
      if (root.settings.visible === false) console.log("transom: the top-bar widget is gone, so the taskbar shows")
    }
  }

  // Shows or hides the taskbar and saves it. Hiding needs the widget on a
  // bar; without it this says so and changes nothing.
  // A save finishes after the call returns (rule 19): the replies say
  // "saving", and the menus show it if it fails.
  // Before the first read the settings shown are only the defaults: a
  // change or a show/hide decided from them could undo what the file says.
  readonly property string unreadNote: root.configPath + " hasn't been read yet; try again in a moment"
  function showTaskbar() {
    if (!root.settingsRead) return "not yet: " + root.unreadNote
    if (root.settings.visible !== false || root.shownAnyway) return "shown"
    // Showing is the way back, so it shows at once and stays shown even
    // when the file can't be saved over (shownAnyway).
    root.shownAnyway = true
    if (root.updateWidget("bar", { visible: undefined })) return "shown (saving)"
    return "shown, but not saved: " + root.configPath + " has a problem"
  }
  function hideTaskbar() {
    if (!root.settingsRead) return "not yet: " + root.unreadNote
    if (!root.widgetOnBar) return "not hidden: put Transom's widget on the top bar first (the bar menu's \"Top-bar icon\" does it; its \"Show the taskbar\" switch brings the taskbar back)"
    if (!root.topBarIconShown) return "not hidden: show Transom's top-bar icon first (bar menu, \"Top-bar icon\"): it's the way back"
    if (root.settings.visible === false && !root.shownAnyway) return "hidden"
    if (!root.updateWidget("bar", { visible: false })) return "not hidden: " + root.settingsProblem
    root.shownAnyway = false
    return "hidden (saving)"
  }
  function toggleTaskbar() {
    return root.taskbarShown ? root.hideTaskbar() : root.showTaskbar()
  }

  // Opens the bar's right-click menu (BarMenu.qml) from the top-bar widget,
  // on the bar of the screen named, or the first bar.
  signal barMenuRequested(string screenName)
  function openBarMenu(screenName) {
    if (!root.taskbarShown) return
    var screens = Settings.toList(root.barScreens) || []
    if (screens.length === 0) return
    var name = String(screens[0].name)
    for (var i = 0; i < screens.length; i++) if (String(screens[i].name) === String(screenName || "")) name = String(screens[i].name)
    root.barMenuRequested(name)
  }

  // Omarchy's default coding agent (omarchy default agent <name>), for its
  // logo on quick launch and on its windows' taskbar buttons. The logos ship
  // with Omarchy's agents panel, some with a twin for light surfaces.
  property string agentId: ""
  // Omarchy's plugin host sets this on services; the fallback covers the gap.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
  readonly property bool lightBar: 0.2126 * themeBackground.r + 0.7152 * themeBackground.g + 0.0722 * themeBackground.b > 0.5

  // Watched, never read in the shell (rule 23): CappedRead reads it.
  // Omarchy creates its defaults folder when something first needs it (an
  // agent picked, dictation set up), and a watch on a missing folder never
  // fires, so until the folder is known to be there it's watched itself
  // (from ~/.config/omarchy, which a watch on it includes): at its first
  // event, the file's watch is set up again and the file read, and that
  // watch is dropped, since it would fire for every file saved in
  // ~/.config/omarchy.
  property bool agentFolderSeen: false
  readonly property string agentFolder: Quickshell.env("HOME") + "/.config/omarchy/defaults"
  FileView {
    id: agentWatch
    path: root.agentFolder + "/agent"
    preload: false
    watchChanges: true
    printErrors: false
    onFileChanged: agentRead.read()
  }
  FileView {
    path: root.agentFolderSeen ? "" : root.agentFolder
    preload: false
    watchChanges: true
    printErrors: false
    onFileChanged: {
      root.agentFolderSeen = true
      agentWatch.path = ""
      agentWatch.path = root.agentFolder + "/agent"
      agentRead.read()
    }
  }
  CappedRead {
    id: agentRead
    path: root.agentFolder + "/agent"
    cap: 256
    script: root.readScript
    onDone: function(state, text) {
      root.agentId = state === "ok" ? QuickLaunchModel.agentIdFrom(text) : ""
      if (state === "missing") {
        root.agentFileWatched = false
        return
      }
      root.agentFolderSeen = true
      // Omarchy makes the folder and the file at once: a file that appears
      // while its watch is being pointed afresh is watched by nobody, and
      // every later rewrite goes unseen (a flaky check found it). Once it's
      // there, the watch is pointed at it again, and it's read once more
      // for anything in between.
      if (!root.agentFileWatched) {
        root.agentFileWatched = true
        agentWatch.path = ""
        agentWatch.path = root.agentFolder + "/agent"
        agentRead.read()
      }
    }
  }
  property bool agentFileWatched: false

  // Agent ids whose logo file is named differently.
  readonly property var agentLogoNames: ({ "cursor-agent": "cursor", "ori": "openrouter" })

  function agentIcons() {
    if (!root.agentId) return []
    var base = root.omarchyPath + "/shell/plugins/agents/assets/" + (Object.prototype.hasOwnProperty.call(root.agentLogoNames, root.agentId) ? root.agentLogoNames[root.agentId] : root.agentId)
    return root.lightBar ? [base + "-light.svg", base + ".svg"] : [base + ".svg"]
  }
  onParsedBarSettingsChanged: {
    var problems = parsedBarSettings.problems
    for (var i = 0; i < problems.length; i++) console.warn("transom: bar setting ignored: " + problems[i])
  }

  // What's wrong with the user's file, or "" (Settings.readLayout, or a file
  // that's there but can't be read), for the menus and the notification.
  // Saving doesn't go by it: saveChange reads the file itself (rule 19).
  // The bar shows what it could read, or the last good settings, or the
  // defaults.
  property string settingsError: ""
  // The last save failed (an unwritable file or folder): the bar went back
  // to what's on disk, and says so until a save works.
  property string saveError: ""
  readonly property string settingsProblem: settingsError !== "" ? settingsError : saveError
  // A problem is notified once it has lasted half a second (an editor
  // saving in place empties the file for a moment), and a later one again
  // once the first has cleared. The bar menu and the
  // dropdown say it too, for as long as it lasts.
  property string notifiedProblem: ""
  onSettingsProblemChanged: {
    if (root.settingsProblem === "") {
      root.notifiedProblem = ""
      problemNotice.stop()
    } else {
      problemNotice.restart()
    }
  }
  Timer {
    id: problemNotice
    interval: 500
    onTriggered: {
      var problem = root.settingsProblem
      if (problem === "" || problem === root.notifiedProblem) return
      root.notifiedProblem = problem
      console.warn("transom: " + root.configPath + ": " + problem)
      // A change that wasn't saved pauses nothing (the next one is tried):
      // said as that, not as a problem with the file.
      if (root.settingsError === "") {
        notices.run(["notify-send", "-a", "Transom", "A change to Transom's settings wasn't saved", root.configPath + ": " + problem + "."], { deadline: 5 })
        return
      }
      var waitsForRead = problem === root.readProblem("slow") || problem === root.readProblem("unreadable")
      var effect = waitsForRead ? "Changes from the menus are paused until it can be read: Transom reads it again a few times, and on any change to it or click." : "Changes from the menus are paused until it's fixed."
      notices.run(["notify-send", "-a", "Transom", "Transom's settings file has a problem", root.configPath + ": " + problem + ". " + effect], { deadline: 5 })
    }
  }

  // Quick launch elements that ran what the file says ("command", or an
  // app's "args"): skipped, left in the file untouched
  // (QuickLaunchModel.runsCommand says why). One notice says how many, once
  // per shell run (Registry.js outlives a plugin reload) and again only if
  // the list changes. Never their names or commands: those would go on a
  // command line other accounts can read, into the log, and into the
  // toast's markup. Only while quick launch is on: off, nothing is missing.
  readonly property var quickLaunchSkipped: {
    var entry = root.entryFor("quicklaunch")
    return entry && entry.enabled !== false ? QuickLaunchModel.skipped(entry.apps) : []
  }
  onQuickLaunchSkippedChanged: skippedNotice.restart()
  Timer {
    id: skippedNotice
    interval: 500
    onTriggered: {
      var count = root.quickLaunchSkipped.length
      var key = root.quickLaunchSkipped.join("\n")
      if (count === 0 || key === Registry.skippedNotified) return
      Registry.skippedNotified = key
      var buttons = count === 1 ? "1 quick launch button" : count + " quick launch buttons"
      console.warn("transom: quick launch: skipped " + buttons + " that run a command from transom.json")
      notices.run(["notify-send", "-a", "Transom", "Quick launch skipped " + buttons,
        "Transom no longer runs a command or arguments from transom.json, which may be synced to other computers. "
        + "Make a launcher for each (Omarchy menu, Install, TUI or Web App) and pin that instead. Your settings file is unchanged."], { deadline: 5 })
    }
  }

  // ------------------------------------------- the settings file, on disk
  //
  // Never read in the shell (rule 23): a watch-only FileView says when it
  // changed, and read-capped reads it (CappedRead), so a pipe or a huge
  // file there can't stall the desktop. Every change goes through
  // saveChange (rule 19): it shows at once and is queued; the file is read
  // afresh; every queued change is applied to what was read (a missing
  // file starts from the defaults; one with a problem is never written);
  // the result is swapped in by write-swap, only if the file is still what
  // was read (another program's save is never written over). Memory
  // (layout) goes back to what's on
  // disk when a change couldn't be saved; showing the taskbar, the way
  // back, is kept apart (shownAnyway).

  readonly property string readScript: root.pluginDir + "/src/read-capped"
  readonly property int configCap: 262144
  // Read up to 1 MB, though a save never writes past configCap: a file an
  // older Transom wrote past it (0.3.0 could, the marketplace reviewer's
  // finding) is still read and shown, and a change to it says it would be
  // too big, rather than the file being refused for good.
  readonly property int configReadCap: 1048576
  // The file has been read once: the bars wait for it, so a taskbar saved
  // as hidden (or a layout of its own) doesn't flash up as the defaults.
  property bool settingsRead: false
  // The last layout read from or written to the file without a problem
  // (null until one has been): what the bar shows when the file can't be
  // used.
  property var lastGood: null
  // Shown by its own switch while the file says hidden but couldn't be
  // saved (the way back): shown over any layout read
  // with a problem, and written with the next save that lands. A changed
  // good file, or hiding, ends it.
  property bool shownAnyway: false

  // What the bar shows when the file can't be used: the last good layout,
  // or (none yet this session) the defaults minus anything that closes or
  // launches.
  function fallbackLayout() {
    return root.lastGood ? JSON.parse(JSON.stringify(root.lastGood)) : Settings.safeLayout(root.defaultLayout, root.sections)
  }

  // A read that isn't "ok" or "missing", as a problem.
  function readProblem(state) {
    if (state === "notfile") return "it isn't a regular file (a pipe, a device or a folder?)"
    if (state === "large") return "it's over " + (root.configReadCap / 1024) + " KB"
    if (state === "notutf8") return "it isn't UTF-8 text (a character saved in another encoding?)"
    if (state === "slow") return "reading it took too long"
    return "it couldn't be read"
  }

  FileView {
    id: userWatch
    path: root.configPath
    preload: false
    watchChanges: true
    printErrors: false
    // Not while a save runs: the save reads the file itself, and again for
    // the bar when it's done.
    onFileChanged: if (!root.saveBusy) watchRead.read()
  }
  CappedRead {
    id: watchRead
    // Made private at the first read, if it isn't (a file an older Transom
    // left readable by others), and by every save's own read (saveRead),
    // before the version it replaces is kept beside it. Not on the
    // watcher's later reads: where a chmod is taken and ignored (a vfat or
    // network folder), each would make a change event, read again.
    makePrivate: !root.settingsRead
    path: root.configPath
    cap: root.configReadCap
    script: root.readScript
    digest: true
    onDone: function(state, text, digest) { root.takeUserRead(state, text, digest) }
  }

  // The file the bar's settings were last read from (<dev>:<inode>, or
  // "missing"), which a click was made against: a save goes only to that
  // file. "" until it's known (and after a save refused for it: the next
  // click is the user's decision about the file there now).
  property string viewFile: ""
  // A read's file, from its digest: <dev>:<inode> for a file read; for a
  // missing one, the folder it was missing from (-@<dev>:<inode>, or "-");
  // null for a read that found neither.
  function readFile(state, digest) {
    var d = String(digest || "")
    if (state === "missing") return /^-@[0-9]+:[0-9]+$/.test(d) ? d : "-"
    var m = state === "ok" ? /^[0-9a-f]{64}@([0-9]+:[0-9]+)$/.exec(d) : null
    return m ? m[1] : null
  }

  // Points the watch at the path afresh: after a change it missed (its
  // watch stays on a replaced symlink's old target), so it sees later edits.
  function rewatch() {
    userWatch.path = ""
    userWatch.path = Qt.binding(function() { return root.configPath })
  }

  // A read that was too slow or couldn't read is tried once more, a moment
  // later, before it counts as a problem: under load (a busy login) a read
  // can pass its deadline, and one failure isn't worth pausing saving, the
  // safe defaults and a notification.
  property bool readRetried: false
  Timer {
    id: readRetry
    interval: 3000
    onTriggered: watchRead.read()
  }
  // Once such a read has counted (said, the bar on what it last had or the
  // safe defaults), it's read again a few times, a while apart, so the
  // file shows when the load has passed, without a click or a change to
  // the file. A few, never a loop.
  property int readRecoveries: 0
  Timer {
    id: readRecover
    interval: 5000
    onTriggered: watchRead.read()
  }

  // The watcher's read, for the bar to draw. A read that finishes while a
  // save runs is dropped: the save reads again when it's done.
  //
  // Changes waiting for their quiet moment (saveQuiet) were made on the
  // file the bar showed (viewFile). A read of another file then (an
  // editor's rename-save, a dotfile manager, a link re-pointed) drops them,
  // as a save's own read would: they're never applied to the new file, and
  // the bar shows it (the reviewer's #18670). A read of the same file shows
  // them on top of what it read, as they'll be saved.
  function takeUserRead(state, text, digest) {
    if (root.saveBusy) return
    if ((state === "slow" || state === "unreadable") && !root.readRetried) {
      root.readRetried = true
      readRetry.restart()
      return
    }
    root.readRetried = false
    root.settingsRead = true
    if (state === "ok" || state === "missing") root.readRecoveries = 0
    var file = root.readFile(state, digest)
    if (root.queuedEdits.length > 0 && file !== null && file !== root.viewFile) {
      root.dropPending(root.movedError, { state: state, text: text, digest: digest })
      return
    }
    if (file !== null) root.viewFile = file
    if (state === "ok") {
      root.userConfigExists = true
      if (root.applyUserText(text) && root.settingsError === "" && root.queuedEdits.length > 0)
        root.layout = root.withQueued(root.layout)
      return
    }
    root.layoutText = ""
    if (state === "missing") {
      root.userConfigExists = false
      root.settingsError = ""
      root.shownAnyway = false
      root.layout = root.withQueued(root.defaultLayout)
      return
    }
    // There but unusable, like invalid JSON: said, and the bar runs on what
    // it last had from the file, or the safe defaults.
    root.userConfigExists = true
    root.settingsError = root.readProblem(state)
    root.layout = root.fallbackLayout()
    if ((state === "slow" || state === "unreadable") && root.readRecoveries < 3) {
      root.readRecoveries++
      readRecover.restart()
    }
  }

  // The file's text, for the bar to draw. True when the layout was set
  // from it (false: the same text, already shown).
  function applyUserText(text) {
    if (text === root.layoutText && root.settingsError === "") return false
    var changed = text !== root.layoutText
    var read = Settings.readLayout(text, root.sections)
    root.layoutText = text
    if (read.problems.length > 0) {
      root.settingsError = read.problems.join("; ")
      root.layout = read.layout || root.fallbackLayout()
      return true
    }
    root.settingsError = ""
    // Only a file that changed ends the way back: the same text read again
    // (after a problem that went away) still says what it said.
    if (changed) root.shownAnyway = false
    root.lastGood = read.layout
    root.layout = read.layout
    return true
  }

  // A layout with the changes still waiting applied on top, for the bar:
  // what the next save will write (each change is a function of the file
  // as read, so this is what saving it gives).
  function withQueued(base) {
    var shown = base ? JSON.parse(JSON.stringify(base)) : root.fallbackLayout()
    for (var q = 0; q < root.queuedEdits.length; q++) {
      var out = root.queuedEdits[q].edit(JSON.parse(JSON.stringify(shown)), root.userConfigExists)
      if (out) shown = out
    }
    return shown
  }

  property var queuedEdits: []
  // "read" (the file read afresh), "write" (swapped in), or "".
  property string saveStep: ""
  readonly property bool saveBusy: root.saveStep !== ""
  property var saveTaking: []
  // The write going on: { text, layout, base } (what's written, as text
  // and layout, and what was read before it).
  property var inFlight: null
  // A save's read that was too slow or couldn't read is tried once more, as
  // the watcher's is; a second failure loses the changes, and says so.
  property bool saveRetried: false
  // The same for a save that found the file changed under it: read again
  // and reapplied once (another program's save is kept, then built on).
  property bool changeRetried: false
  Timer {
    id: saveRetry
    interval: 3000
    onTriggered: {
      root.saveStep = ""
      root.startSave()
    }
  }

  // edit(layout, exists) gets a copy of the layout (and whether the file
  // is there) and returns the next one, or null to change nothing. The
  // change shows at once and is written by the queue. Refused at once (false)
  // while the file has a known problem; otherwise a fresh read decides. A
  // refusal also points the watch at the path afresh and reads the file
  // again, so a fix the watch missed (a replaced symlink) is found and the
  // next change goes through: the problem flag is never what stops saving
  // for good (rule 19). after(saved), if given, runs once the change was
  // written or given up.
  //
  // A save waits for a quiet moment (saveDelayMs after the last change):
  // a burst of clicks (stepping through the clock's formats, flipping an
  // option back and forth) is one write, and so one version kept beside
  // the file (write-swap never deletes one). The change shows at once
  // anyway. `now` writes without waiting: a change something else waits on
  // (a widget going into the top bar's drawer, the file opened in an
  // editor).
  function saveChange(edit, after, now) {
    if (!root.settingsRead) {
      console.warn("transom: not saved: " + root.unreadNote)
      return false
    }
    if (root.settingsError !== "") {
      console.warn("transom: not saved: " + root.configPath + ": " + root.settingsError)
      root.rewatch()
      watchRead.read()
      return false
    }
    var shown = edit(JSON.parse(JSON.stringify(root.layout)), root.userConfigExists)
    if (shown) root.layout = shown
    root.queuedEdits = root.queuedEdits.concat([{ edit: edit, after: after || null }])
    if (now === true) root.saveNow = true
    if (!root.saveBusy) root.saveSoon()
    return true
  }

  // How long a save waits for more changes (ms). The tests set it lower.
  property int saveDelayMs: 2000
  // A change asked to be written at once is waiting.
  property bool saveNow: false
  function saveSoon() {
    if (root.saveNow) {
      saveQuiet.stop()
      root.startSave()
    } else {
      saveQuiet.restart()
    }
  }
  Timer {
    id: saveQuiet
    interval: root.saveDelayMs
    onTriggered: if (!root.saveBusy) root.startSave()
  }

  function startSave() {
    if (root.queuedEdits.length === 0) return
    root.saveNow = false
    root.saveTaking = root.queuedEdits
    root.queuedEdits = []
    root.saveStep = "read"
    saveRead.read()
  }

  CappedRead {
    id: saveRead
    // Made private if it isn't, before the version this save replaces is
    // kept beside it (one an editor or a dotfile manager left readable).
    makePrivate: true
    path: root.configPath
    cap: root.configReadCap
    script: root.readScript
    digest: true
    onDone: function(state, text, digest) {
      if (root.saveStep === "read") root.saveAfterRead(state, text, digest)
    }
  }

  // The only writer (rule 19): write-swap replaces the file in one step,
  // only if it still holds what the save read.
  CappedWrite {
    id: saveWrite
    path: root.configPath
    // The read cap: the helper checks the version it replaces against the
    // save's read, which can be bigger than a save may write (that cap is
    // kept before any write, Settings.overCap).
    cap: root.configReadCap
    script: root.pluginDir + "/src/write-swap"
    onDone: function(state, identity) { if (root.saveStep === "write") root.saveAfterWrite(state, identity) }
  }

  function saveAfterRead(state, text, digest) {
    var exists = state !== "missing"
    var base = null
    var problem = ""
    if (state === "ok") {
      var read = Settings.readLayout(text, root.sections)
      problem = read.problems.join("; ")
      base = read.layout
      if (text !== root.layoutText) {
        if (problem === "") console.log("transom: " + root.configPath + " changed on disk unseen; the change goes on top of it")
        root.rewatch()
      }
    } else if (state === "missing") {
      base = root.defaultLayout
    } else {
      problem = root.readProblem(state)
    }
    if (problem !== "") {
      if (state === "slow" || state === "unreadable") {
        if (!root.saveRetried) {
          // Once more, a moment later; the save stays busy meanwhile, so
          // later changes queue behind these.
          root.saveRetried = true
          root.queuedEdits = root.saveTaking.concat(root.queuedEdits)
          root.saveTaking = []
          saveRetry.restart()
          return
        }
      } else {
        root.settingsError = problem
      }
      // These changes are lost, which is said until a save works: the file
      // may read fine by the next read (a second slow read, or an editor's
      // save caught half-written, finished a moment later), and then
      // nothing else would say so.
      root.saveError = "a change couldn't be saved (" + problem + ")"
      console.warn("transom: not saved: " + root.configPath + ": " + problem)
      root.saveDone(false, base)
      return
    }
    root.saveRetried = false
    // Not the file the bar showed (a link re-pointed, the file replaced,
    // made or removed since): the change was made against another file, so
    // it isn't applied to this one. Said; the next click is the user's.
    var file = root.readFile(state, digest)
    if (file === null || file !== root.viewFile) {
      root.dropPending(root.movedError, { state: state, text: text, digest: digest })
      return
    }
    var next = JSON.parse(JSON.stringify(base))
    var changed = false
    for (var i = 0; i < root.saveTaking.length; i++) {
      var out = root.saveTaking[i].edit(JSON.parse(JSON.stringify(next)), exists)
      if (out) {
        next = out
        changed = true
      }
    }
    // The way back, kept while saving was refused, is written now too.
    if (root.shownAnyway && next.bar && next.bar.visible === false) {
      delete next.bar.visible
      changed = true
    }
    if (!changed) {
      root.saveDone(true, base)
      return
    }
    var text = Settings.toText(next)
    // Never write what read-capped couldn't read back (rule 23's cap):
    // pretty-printed, a compact file under the cap can grow past it, and the
    // next read would then refuse the file Transom wrote, pausing saving for
    // good. The file stays as it was, and the change is said lost.
    if (Settings.overCap(text, root.configCap)) {
      root.saveError = "it wasn't saved: the settings would be over " + (root.configCap / 1024) + " KB"
      console.warn("transom: not saved: " + root.configPath + ": " + root.saveError)
      root.saveDone(false, base)
      return
    }
    root.inFlight = { text: text, layout: next, base: base }
    root.saveStep = "write"
    saveWrite.write(exists ? digest : root.readFile(state, digest), text)
  }

  // The write's answer. Saved: the file holds exactly this text, private to
  // the user's account (write-swap makes it 0600, as Omarchy's own
  // shell.json is: it lists their apps). Changed: another program saved
  // between the read and the swap, and its version was kept: read again and
  // apply the same changes to it, once. Anything else wrote nothing, or
  // isn't known to have written (past the deadline): never counted as
  // saved, and said until a save works.
  function saveAfterWrite(state, identity) {
    var w = root.inFlight
    root.inFlight = null
    if (state === "moved") {
      root.dropPending(root.movedError)
      return
    }
    if (state === "saved") {
      root.viewFile = identity
      root.saveError = ""
      root.settingsError = ""
      root.shownAnyway = false
      root.userConfigExists = true
      root.layoutText = w.text
      root.saveDone(true, w.layout)
      return
    }
    if (state === "kept") {
      // Two other saves met Transom's: the version that would have been
      // lost was kept beside the file. Said, and never retried: the change
      // was made on a file that two programs have since changed.
      console.warn("transom: " + root.configPath + " was saved by two other programs at the same moment as Transom's save; a version was kept beside it (beside the file it points to, if it's a link) as a .conflict- file")
      notices.run(["notify-send", "-a", "Transom", "Transom kept a copy of its settings file",
        "Other programs saved " + root.configPath + " at the same moment as Transom. A version that would have been lost is kept beside it, or beside the file it points to if it's a link (a .conflict- file)."], { deadline: 5 })
      root.dropPending("it wasn't saved: other programs saved transom.json at the same moment; nothing was changed in it")
      return
    }
    if (state === "changed" && !root.changeRetried) {
      root.changeRetried = true
      console.log("transom: " + root.configPath + " changed while it was being saved; the change goes on top of the new version")
      root.queuedEdits = root.saveTaking.concat(root.queuedEdits)
      root.saveTaking = []
      root.saveStep = ""
      root.startSave()
      return
    }
    root.saveError = state === "changed" ? "it wasn't saved: the file kept changing while it was being saved"
      : state === "noswap" ? "it wasn't saved: the file can't be swapped safely there (no atomic exchange on that disk?)"
      : state === "slow" ? "it may not have been saved (the save didn't finish in time)"
      : "it couldn't be saved (is it, or its folder, read-only, or the disk full?)"
    console.warn("transom: not saved: " + root.configPath + ": " + root.saveError)
    root.saveDone(false, w.base)
  }

  // The file is another one now (a link re-pointed, the file replaced,
  // made or removed) since the bar read it, or since the save read it:
  // nothing was written to it, and no change still waiting is applied to it
  // either (each was made against the old file). The bar shows the file
  // that's there (the read in hand, when there is one; else it reads it),
  // and the next click is the user's decision about it (the marketplace
  // reviewer's #18670). Until that file is shown, the bar's binding stays on
  // the file it showed, so a click in between is dropped the same way.
  readonly property string movedError: "it wasn't saved: transom.json is another file now (a link re-pointed, or the file replaced, made or removed); nothing was changed in it. Click again to change the file that's there"
  function dropPending(why, read) {
    var dropped = root.queuedEdits
    root.queuedEdits = []
    saveQuiet.stop()
    root.saveNow = false
    root.saveError = why
    console.warn("transom: not saved: " + root.configPath + ": " + why)
    root.rewatch()
    // Until the file that's there is read, what the bar showed (the
    // defaults, when it showed no file).
    root.saveDone(false, root.userConfigExists ? root.lastGood : root.defaultLayout)
    if (read) root.takeUserRead(read.state, read.text, read.digest)
    for (var d = 0; d < dropped.length; d++) if (dropped[d].after) dropped[d].after(false)
  }

  // A save's end: memory shows what's on disk (or, when the file can't be
  // used, what it last had from it), with the changes still queued on top.
  // Then the next save, or a read for the bar (anything that changed
  // meanwhile).
  function saveDone(saved, disk) {
    var taken = root.saveTaking
    root.saveTaking = []
    root.saveStep = ""
    // However this save ended, the next one may retry once more (a slow
    // read, a file changed under it).
    root.changeRetried = false
    root.saveRetried = false
    if (saved && disk) root.lastGood = disk
    root.layout = root.withQueued(disk)
    for (var a = 0; a < taken.length; a++) if (taken[a].after) taken[a].after(saved)
    if (root.queuedEdits.length > 0) root.saveSoon()
    else watchRead.read()
  }

  // The first entry for a widget id, or null.
  function entryFor(id) {
    for (var s = 0; s < root.sections.length; s++) {
      var list = root.layout[root.sections[s]] || []
      for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
    }
    return null
  }

  function widgetEnabled(id) {
    var entry = root.entryFor(id)
    return !!entry && entry.enabled !== false
  }

  // Merges changes into a widget's entry in the file and saves
  // (saveChange). A change to undefined removes that key; a function gets
  // the key's value as the file has it and returns the new one. A widget
  // missing from the file is added to its home section.
  function updateWidget(id, changes, after, now) {
    if (typeof id !== "string" || id === "") return false
    // Keys only: values can be app lists and names (the log is no place for them).
    console.log("transom: setting " + id + " " + Object.keys(changes || {}).join(" "))
    var edit = function(next) {
      var entry = null
      // "bar" is the bar-wide options object, not a widget.
      if (id === "bar") {
        if (!next.bar) next.bar = {}
        entry = next.bar
      }
      for (var s = 0; s < root.sections.length && !entry; s++) {
        var list = next[root.sections[s]]
        for (var i = 0; i < list.length; i++) if (list[i].id === id) { entry = list[i]; break }
      }
      if (!entry) {
        entry = { id: id }
        // Show desktop stays at the very end, as on Windows.
        var section = next[Object.prototype.hasOwnProperty.call(root.homeSection, id) ? root.homeSection[id] : "right"]
        var last = section.length > 0 && section[section.length - 1].id === "showdesktop" && id !== "showdesktop"
        section.splice(last ? section.length - 1 : section.length, 0, entry)
      }
      for (var key in changes) {
        // A function is a change to the value as it is here (the file as
        // read afresh when it's saved): a list's pins, hidden names, order
        // (Settings.listEdit). Rule 19.
        var value = typeof changes[key] === "function" ? changes[key](entry[key]) : changes[key]
        if (value === undefined) delete entry[key]
        else entry[key] = value
      }
      return next
    }
    return root.saveChange(edit, after, now)
  }

  // Omarchy's own widgets (the start button, network, battery...) are
  // dragged as a whole along the side sections. Transom's own widgets
  // aren't: the tray, the taskbar buttons and quick launch drag their icons
  // instead, and show desktop stays in the corner.
  function canDragWidget(id) {
    return !root.locked && !Object.prototype.hasOwnProperty.call(root.widgets, String(id || "")) && root.isOmarchyWidget(id)
  }

  // Moves a widget into section, before the widget beforeId (or to the
  // end, before show desktop), keeping its settings. From a drag.
  function moveWidget(id, section, beforeId) {
    console.log("transom: move " + id + " to " + section + (beforeId ? " before " + beforeId : ""))
    root.saveChange(function(layout) { return Reorder.moveEntry(layout, id, section, beforeId) })
  }

  function setWidgetEnabled(id, on) {
    root.updateWidget(id, { enabled: on ? undefined : false })
  }

  // Quick launch on or off. Turned on for the first time, it starts with the
  // browser and terminal.
  function setQuickLaunchEnabled(on) {
    if (!on) {
      root.setWidgetEnabled("quicklaunch", false)
      return
    }
    // Decided on the file as read when saved: a list there is kept.
    root.updateWidget("quicklaunch", { enabled: undefined, apps: function(apps) { return apps ? apps : ["browser", "terminal"] } })
  }

  // Quick launch, from the taskbar buttons' menu: is the app with this
  // desktop entry id on it, add it (adding quick launch to the bar if it
  // isn't there), take it off.
  function isPinnedToQuickLaunch(id) {
    var entry = root.entryFor("quicklaunch")
    return !!entry && entry.enabled !== false && QuickLaunchModel.isPinned(entry.apps, id)
  }

  // On the list as the file has it when saved (rule 19).
  function pinToQuickLaunch(id) {
    root.updateWidget("quicklaunch", { apps: function(apps) { return QuickLaunchModel.appsAfterPin(apps, id) }, enabled: undefined })
  }

  function unpinFromQuickLaunch(id) {
    root.updateWidget("quicklaunch", { apps: function(apps) { return QuickLaunchModel.appsAfterUnpin(apps, id) } })
  }

  // Opens the user's settings file in the editor, creating it first.
  function openSettingsFile() {
    // Omarchy's default editor (Omarchy 4.6 dropped the launcher 4.5 had for
    // config files; this one is in both).
    // detached-ok: an editor window, which outlives what started it.
    var open = function() { Util.execArgv(["omarchy-launch-editor", root.configPath]) }
    if (root.userConfigExists) {
      open()
      return
    }
    // Created first, from the defaults (unless the save's own read finds
    // it there after all), then opened.
    if (!root.saveChange(function(layout, exists) { return exists ? null : layout }, open, true)) open()
  }

  // Omarchy's "Activity" (Super+Shift+T), its task manager.
  function openTaskManager() {
    // detached-ok: an app, which outlives what started it.
    Util.execDetached("omarchy launch or focus tui btop")
  }

  // ------------------------------------------------- windows and apps

  // A dispatch's window. Only ever a Hyprland address (0x and hex): nothing
  // else may reach Hyprland's Lua (rule 18).
  function target(address) {
    var value = TasksModel.normalizeAddress(address)
    if (!/^0x[0-9a-fA-F]+$/.test(value)) value = "0x0"
    return "window = \"address:" + value + "\""
  }

  // The bar's clicks leave the pointer where it is (bar option
  // pointerToWindow off).
  readonly property bool keepPointer: root.settings.pointerToWindow !== true

  // Hyprland actions, one at a time, each under a 2 s deadline (rule 24):
  // a Hyprland that doesn't answer never piles them up, and they land in
  // the order they were clicked.
  Runner { id: actions; name: "hyprland" }
  // omarchy-shell calls (a hosted widget's panels, the top-bar widget put
  // back) and notifications, each on its own: one stalled service never
  // holds up another.
  Runner { id: shellCalls; name: "omarchy-shell" }
  Runner { id: notices; name: "notifications"; cap: 4; staleMs: 10000 }

  function shellCall(argv, done) { shellCalls.run(argv, { deadline: 5, done: done }) }

  // Runs Hyprland dispatches in order, as one Lua chunk inside Hyprland
  // (TasksModel.dispatchChunk: nothing interleaves, and the pointer stays
  // put unless pointerToWindow), then any `after` ones 0.4 s after it ran.
  // Each is logged to the shell log (see README, Developing). options:
  // key (a newer action with the same key replaces this one while it
  // waits: a focus), done(ok) (Hyprland answered, or not; Runner.qml).
  // Only an action that ran gets its clean-up: one per dropped click
  // would pile up during a stall, since clean-ups are never dropped.
  function dispatch(steps, after, options) {
    console.log("transom: " + steps.concat(after || []).join(" ; "))
    var o = options || {}
    var later = after && after.length > 0 ? TasksModel.dispatchChunk(after, false) : ""
    actions.run(["hyprctl", "repl", TasksModel.dispatchChunk(steps, root.keepPointer)], {
      key: o.key,
      done: function(ok, ran) {
        if (ran && later !== "") root.runLater(later)
        if (o.done) o.done(ok)
      }
    })
  }

  // An action's clean-up (its window's animation back on), 0.4 s after the
  // action ran, then queued as one that's never dropped.
  property var laterRuns: []
  function runLater(chunk) {
    root.laterRuns = root.laterRuns.concat([{ chunk: chunk, due: Date.now() + 400 }])
    if (!laterTimer.running) {
      laterTimer.interval = 400
      laterTimer.start()
    }
  }
  Timer {
    id: laterTimer
    onTriggered: {
      var now = Date.now()
      var waiting = root.laterRuns.filter(function(run) {
        if (run.due > now + 10) return true
        actions.run(["hyprctl", "repl", run.chunk], { keep: true })
        return false
      })
      root.laterRuns = waiting
      if (waiting.length > 0) {
        laterTimer.interval = Math.max(10, waiting[0].due - now)
        laterTimer.start()
      }
    }
  }

  // A window's last snapshot (lastIpcObject), by address, or null.
  function ipcOf(address) {
    var wanted = TasksModel.normalizeAddress(address)
    var list = root.toplevels
    for (var i = 0; i < list.length; i++) {
      if (TasksModel.normalizeAddress(list[i].address) === wanted) return list[i].lastIpcObject || null
    }
    return null
  }

  // Whether Hyprland has the window maximized (fullscreen mode 1).
  function isMaximized(address) {
    return TasksModel.isMaximizedIpc(root.ipcOf(address))
  }

  // The steps that put a focused window on top of the others. A maximized
  // window needs more (when bar option maximizedRaiseWorkaround is on, the
  // default): Hyprland keeps drawing floating windows over it even
  // once it has focus (no raise or bring_to_top helps), and those windows
  // then look clickable but aren't. Taking it out of maximized, raising it
  // and maximizing it again does put it on top. Animation is off meanwhile,
  // so it isn't seen. Seen with a floating window over a maximized
  // browser, and reproduced with test windows.
  function raiseSteps(t, maximized) {
    if (!maximized) return { steps: ["hl.dsp.window.alter_zorder({ mode = \"top\", " + t + " })"], after: [] }
    return {
      steps: [
        "hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + t + " })",
        "hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"unset\", " + t + " })",
        "hl.dsp.window.alter_zorder({ mode = \"top\", " + t + " })",
        "hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"set\", " + t + " })"
      ],
      after: ["hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", " + t + " })"]
    }
  }

  // Focuses a window and puts it on top, switching to its workspace if it's
  // on another one.
  function focusWindow(address) {
    var t = root.target(address)
    var raise = root.raiseSteps(t, root.settings.maximizedRaiseWorkaround && root.isMaximized(address))
    // A newer focus replaces one still waiting (scrolling through windows
    // while Hyprland is busy lands on the last one, once).
    root.dispatch(["hl.dsp.focus({ " + t + " })"].concat(raise.steps), raise.after, { key: "focus" })
  }

  // Brings a minimized window back to a workspace, focused and on top,
  // without its open animation (as Omarchy's dock does). Going to another
  // workspace switches the screen there.
  function restoreWindow(address, workspaceId) {
    if (!(workspaceId >= 1)) return
    var t = root.target(address)
    var raise = root.raiseSteps(t, root.settings.maximizedRaiseWorkaround && root.isMaximized(address))
    var noAnim = "hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + t + " })"
    root.dispatch([
      noAnim,
      "hl.dsp.window.move({ workspace = \"" + workspaceId + "\", " + t + " })",
      "hl.dsp.focus({ " + t + " })"
    ].concat(raise.steps.filter(function(step) { return step !== noAnim })), [
      "hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", " + t + " })"
    ])
  }

  // Minimizes windows, one after another (a button's click or menu), in
  // turn with the other actions; each hyprctl in `minimize` has its own
  // deadline, the whole run 10 s.
  function minimizeWindows(addresses) {
    if (!addresses || addresses.length === 0) return
    console.log("transom: minimize " + addresses.join(" "))
    actions.run(["bash", "-c", root.minimizeCommand(addresses)], { deadline: 10 })
  }

  // The shell command that minimizes windows one after another (show
  // desktop runs it itself, to know when it's done). --keep-pointer: the
  // script's focus leaves the pointer where it is, as the bar's other
  // clicks do.
  function minimizeCommand(addresses) {
    var script = Util.shellQuote(root.pluginDir + "/minimize") + (root.keepPointer ? " --keep-pointer" : "")
    return (addresses || []).map(function(address) { return script + " " + Util.shellQuote(address) }).join("; ")
  }

  // Brings several minimized windows back to a workspace, in order; the
  // last one gets focus (show desktop's second click). Keeps going if one
  // has closed meanwhile. done(ok): whether Hyprland answered.
  function restoreWindows(addresses, workspaceId, done) {
    if (!addresses || addresses.length === 0 || !(workspaceId >= 1)) return
    var steps = []
    var after = []
    addresses.forEach(function(address) {
      var t = root.target(address)
      steps.push("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + t + " })")
      steps.push("hl.dsp.window.move({ workspace = \"" + workspaceId + "\", " + t + " })")
      after.push("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", " + t + " })")
    })
    steps.push("hl.dsp.focus({ " + root.target(addresses[addresses.length - 1]) + " })")
    root.dispatch(steps, after, { done: done })
  }

  // Starts an app from its desktop entry, the way Omarchy's launcher does.
  // A single-instance app that's already running shows its window instead.
  function launchEntry(entry) {
    if (!entry) return
    console.log("transom: start " + entry.id)
    if (entry.runInTerminal) {
      var words = (entry.command || []).filter(function(word) { return !/^%[a-zA-Z]$/.test(String(word)) })
      // detached-ok: an app, which outlives what started it.
      if (words.length > 0) Util.execDetached("omarchy-launch-tui " + words.map(function(word) { return Util.shellQuote(word) }).join(" "))
      return
    }
    // "--": an id is never read as one of gtk-launch's options.
    // detached-ok: an app, which outlives what started it (as Omarchy's
    // dock and launcher start them); one per click.
    Util.execDetached("uwsm-app -- gtk-launch -- " + Util.shellQuote(entry.id + ".desktop"))
  }

  // ------------------------------------------------------- Hyprland state

  // Quickshell keeps each window's workspace and title current, but its
  // lastIpcObject (tags, floating, fullscreen) only updates on a refresh.
  // Refresh shortly after anything that can change those. start(), not
  // restart(): a steady stream of events must not keep pushing it back.
  // Title changes are left out; Quickshell tracks titles itself, and an
  // animated title (a Claude Code spinner) changes several times a second.
  Timer {
    id: refreshTimer
    interval: 100
    onTriggered: Hyprland.refreshToplevels()
  }

  // Which screen each workspace was last on, kept after Hyprland drops an
  // empty workspace, so a window minimized from a screen with no bar keeps
  // its button on the bars there are. As
  // [{ id, monitorName }] for TasksModel.barlessWorkspaces.
  property var workspaceScreenNames: Object.create(null)
  readonly property var currentWorkspaceScreens: Hyprland.workspaces.values.map(function(workspace) {
    return { id: workspace.id, monitorName: workspace.monitor ? String(workspace.monitor.name) : "" }
  })
  onCurrentWorkspaceScreensChanged: {
    var next = Object.create(null)
    for (var key in root.workspaceScreenNames) next[key] = root.workspaceScreenNames[key]
    root.currentWorkspaceScreens.forEach(function(workspace) { if (workspace.monitorName) next[workspace.id] = workspace.monitorName })
    root.workspaceScreenNames = next
  }
  readonly property var workspaceScreens: {
    var out = []
    for (var key in root.workspaceScreenNames) out.push({ id: Number(key), monitorName: root.workspaceScreenNames[key] })
    return out
  }
  // The screens that have a bar, by name.
  readonly property var barScreenNames: (Settings.toList(root.barScreens) || []).map(function(screen) { return String(screen.name) })
  // The workspaces shown on screens with no bar.
  readonly property var barlessActive: (Settings.toList(Hyprland.monitors.values) || []).filter(function(monitor) {
    return root.barScreenNames.indexOf(String(monitor.name)) < 0 && monitor.activeWorkspace
  }).map(function(monitor) { return monitor.activeWorkspace.id })

  // Which events start it: TasksModel.REFRESH_EVENTS ("pin", because a
  // pinned window's tags can change with it; the group events, because a
  // group's other tabs are hidden).

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      var activeWasHidden = name === "activewindowv2" && TasksModel.hiddenOrGrouped(root.ipcOf(event.data))
      if (TasksModel.startsRefresh(name, refreshTimer.running, activeWasHidden)) refreshTimer.start()
      // A window opened or closed: once the burst settles, ask Hyprland
      // which windows it has (ghosts, above).
      if (name === "openwindow") root.windowOpened(String(event.data).split(",")[0])
      if (name === "openwindow" || name === "closewindow") windowCheckSoon.restart()
    }
  }

  // ------------------------------------------- windows Hyprland doesn't have
  //
  // Quickshell can keep a window after it closed, for good (TasksModel.ghosts
  // says how): a button for a window that isn't there, that nothing closes,
  // until the shell restarts. Seen after a web app opened and closed within
  // a moment. So after a burst of windows opening or closing, Hyprland's own
  // list is asked once (a 20-window list is about 20 KB, 20 ms), and any
  // window Quickshell had when it asked that the answer doesn't list is
  // left out everywhere (`toplevels`). Only Hyprland's answer hides one: a
  // failed or late one changes nothing, so a real window never loses its
  // button to this.
  property var ghostWindows: Object.create(null)
  // Quickshell's windows, minus those: what every part of the bar reads.
  readonly property var toplevels: {
    var gone = root.ghostWindows
    var list = Hyprland.toplevels.values
    var out = []
    for (var i = 0; i < list.length; i++) {
      if (!(TasksModel.normalizeAddress(list[i].address).toLowerCase() in gone)) out.push(list[i])
    }
    return out
  }
  Timer {
    id: windowCheckSoon
    interval: 1500
    onTriggered: root.checkWindows()
  }
  property bool windowCheckBusy: false
  property bool windowCheckAgain: false
  property var windowCheckBefore: []
  property int windowCheckStale: 0
  // before: the addresses to judge (the tests give their own).
  function checkWindows(before) {
    if (root.windowCheckBusy) {
      root.windowCheckAgain = true
      return
    }
    var list = Hyprland.toplevels.values
    var asked = []
    if (before !== undefined) asked = before
    else for (var i = 0; i < list.length; i++) asked.push(list[i].address)
    root.windowCheckBefore = asked
    root.windowCheckBusy = true
    windowCheck.running = true
    windowCheckBackstop.restart()
  }
  Process {
    id: windowCheck
    // The deadline wraps the whole pipeline; the list is cut at 4 MB (a
    // list cut short isn't JSON, so it's no answer); pipefail, so a hyprctl
    // that failed after printing fails the run.
    command: ["timeout", "-k", "1", "2", "bash", "-c", "set -o pipefail; hyprctl -j clients | head -c 4194304"]
    stdout: StdioCollector { id: windowCheckOut }
    onExited: function(code, status) {
      if (root.windowCheckStale > 0) {
        root.windowCheckStale--
        return
      }
      windowCheckBackstop.stop()
      Qt.callLater(root.windowCheckDone, code === 0 && status === 0)
    }
  }
  // A Process that can't start sends no exit: give up on it after its
  // deadline and the kill.
  Timer {
    id: windowCheckBackstop
    interval: 5000
    onTriggered: {
      if (windowCheck.running) root.windowCheckStale++
      windowCheck.running = false
      root.windowCheckDone(false)
    }
  }
  // A window opening at an address a ghost had (Hyprland reuses them, and
  // Quickshell then revives the ghost's object for it) is a real window: it
  // isn't left off, and a check already asked isn't the judge of it (its
  // answer may be from before the window opened).
  function windowOpened(address) {
    var key = TasksModel.normalizeAddress(String(address || "")).toLowerCase()
    if (!/^0x[0-9a-f]+$/.test(key)) return
    root.windowCheckBefore = (Settings.toList(root.windowCheckBefore) || []).filter(function(asked) {
      return TasksModel.normalizeAddress(String(asked)).toLowerCase() !== key
    })
    if (!(key in root.ghostWindows)) return
    var kept = Object.create(null)
    for (var known in root.ghostWindows) if (known !== key) kept[known] = true
    root.ghostWindows = kept
  }
  function windowCheckDone(ok) {
    if (!root.windowCheckBusy) return
    root.windowCheckBusy = false
    var found = ok ? TasksModel.ghosts(root.windowCheckBefore, String(windowCheckOut.text)) : null
    if (found !== null) {
      var gone = Object.create(null)
      for (var i = 0; i < found.length; i++) gone[found[i].toLowerCase()] = true
      if (found.length > 0) console.log("transom: " + found.length + " window(s) Quickshell lists aren't in Hyprland's list; left off the bar")
      root.ghostWindows = gone
    }
    if (root.windowCheckAgain) {
      root.windowCheckAgain = false
      root.checkWindows()
    }
  }

  Component.onCompleted: {
    Registry.service = root
    Hyprland.refreshToplevels()
    watchRead.read()
    shellRead.read()
    agentRead.read()
  }
  Component.onDestruction: if (Registry.service === root) Registry.service = null

  // The taskbar's window order for the session, as window addresses, set by
  // dragging buttons. Shared by every screen's taskbar; new windows go last.
  property var windowOrder: []

  // Diagnostics: what the taskbar sees for every window.
  //   omarchy-shell transom windows
  ShellIpc {
    target: "transom"

    function windows(): string {
      var parsed = Settings.parse(root.entryFor("tasks"), TasksModel.SETTINGS)
      var known = Hyprland.workspaces.values.map(function(workspace) { return workspace.id })
      var barless = TasksModel.barlessWorkspaces(root.workspaceScreens, root.barScreenNames)
      var monitors = Hyprland.monitors.values.map(function(monitor) {
        return {
          name: monitor.name,
          view: {
            mode: parsed.settings.windows,
            workspaceId: monitor.activeWorkspace ? monitor.activeWorkspace.id : -1,
            monitorWorkspaces: Hyprland.workspaces.values.filter(function(workspace) { return workspace.monitor === monitor })
              .map(function(workspace) { return workspace.id }),
            knownWorkspaces: known,
            barlessWorkspaces: barless,
            barlessActive: root.barlessActive,
            showMinimized: parsed.settings.minimized !== "hidden"
          }
        }
      })
      var list = Hyprland.toplevels.values
      var windows = []
      for (var i = 0; i < list.length; i++) {
        var toplevel = list[i]
        var window = TasksModel.describe(toplevel)
        var ipc = toplevel.lastIpcObject || {}
        window.title = String(toplevel.title || "")
        window.tagsType = Object.prototype.toString.call(ipc.tags) + (Array.isArray(ipc.tags) ? " (array)" : " (not an array)")
        window.minimizedFrom = TasksModel.minimizedFrom(window.tags)
        window.ghost = window.address.toLowerCase() in root.ghostWindows
        window.onTaskbarOf = monitors.filter(function(monitor) {
          return TasksModel.belongsTo(window, monitor.view)
        }).map(function(monitor) { return monitor.name })
        windows.push(window)
      }
      return JSON.stringify({
        barSettings: root.settings,
        settings: parsed.settings,
        settingProblems: parsed.problems,
        order: root.windowOrder,
        monitors: monitors,
        windows: windows
      }, null, 2)
    }

    // Changes a widget's settings, as the bar's menus do, and saves them.
    //   omarchy-shell transom set tray '{"maxIcons": 3}'
    //   omarchy-shell transom set bar '{"maximizedRaiseWorkaround": false}'
    // Returns the entry afterwards (null removes a setting).
    function set(id: string, changes: string): string {
      var parsed = null
      try { parsed = JSON.parse(changes) } catch (error) { return "not JSON: " + error }
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return "changes must be a JSON object"
      for (var key in parsed) if (parsed[key] === null) parsed[key] = undefined
      if (!root.updateWidget(id, parsed)) return "not saved: " + (id === "" ? "no widget id" : !root.settingsRead ? root.unreadNote : root.settingsProblem)
      // Shown at once; the write finishes after this answer (rule 19).
      return "saving: " + JSON.stringify(id === "bar" ? root.layout.bar : root.entryFor(id))
    }

    // Shows, hides or toggles the taskbar, as the top-bar widget's switch
    // does (for a key binding). Hiding needs that widget on a bar, icon
    // shown or not: it's the way back.
    //   omarchy-shell transom toggle
    function show(): string { return root.showTaskbar() }
    function hide(): string { return root.hideTaskbar() }
    function toggle(): string { return root.toggleTaskbar() }

    // What the service knows about its top-bar widget.
    //   omarchy-shell transom widget
    function widget(): string {
      return JSON.stringify({
        onBar: root.widgetOnBar,
        inTopBarLayout: TopBarWidget.inLayout(root.topBarLayout),
        liveCopies: root.widgetCopies,
        iconShown: root.topBarIconShown,
        taskbarShown: root.taskbarShown,
        listedInPlugins: TopBarWidget.listedInPlugins(root.shellPlugins),
        removingTurnsTransomOff: root.iconKeepsTransomOn
      }, null, 2)
    }

    // Omarchy's bar widgets that can go on this bar, and where each is now.
    //   omarchy-shell transom widgets
    function widgets(): string {
      return JSON.stringify(root.omarchyWidgetList.map(function(widget) {
        var entry = root.entryFor(widget.id)
        return {
          id: widget.id,
          name: widget.name,
          bottomBar: !!entry && entry.enabled !== false,
          topBar: root.topBarPlace(widget.id) !== "",
          drawer: root.topBarPlace(widget.id) === "drawer",
          placedByTransom: Hosting.placedHere(root.topBarLayout, widget.id),
          blank: !!entry && entry.enabled !== false && root.widgetNeedsDrawer(widget.id)
        }
      }), null, 2)
    }

    // Every tray icon, the name to use for it in pinned/hidden, and where it
    // goes with the current settings.
    //   omarchy-shell transom tray
    function tray(): string {
      var parsed = Settings.parse(root.entryFor("tray"), TrayModel.SETTINGS)
      var values = SystemTray.items.values
      var icons = []
      for (var i = 0; i < values.length; i++) {
        var item = values[i]
        icons.push({
          key: i,
          id: String(item.id || ""),
          title: String(item.title || ""),
          tooltipTitle: String(item.tooltipTitle || ""),
          passive: item.status === Status.Passive
        })
      }
      var shown = icons.filter(function(icon) { return !icon.passive })
      // The same layouts the bar's tray reads (switched-off entries left out).
      var arranged = TrayModel.arrange(shown, parsed.settings, [root.topBarLayout, root.shownLayout])
      var place = Object.create(null)
      arranged.bar.forEach(function(key) { place[key] = "bar" })
      arranged.overflow.forEach(function(key) { place[key] = "overflow" })
      arranged.left_out.forEach(function(key) { place[key] = "left out (hidden, or a widget shows it)" })
      return JSON.stringify({
        settings: parsed.settings,
        settingProblems: parsed.problems,
        icons: icons.map(function(icon) {
          // What a left click's step-in goes by: the app's launcher and
          // the window classes it names (TrayModel.findEntry, appClasses).
          var names = TrayModel.iconNames(icon)
          var entry = TrayModel.findEntry(names, DesktopEntries.applications.values)
          return {
            name: TrayModel.nameFor(icon),
            id: icon.id,
            title: icon.title,
            tooltipTitle: icon.tooltipTitle,
            where: icon.passive ? "not shown (the app marked it passive)" : (place[icon.key] || "?"),
            launcher: entry ? String(entry.id) : null,
            windowClasses: TrayModel.appClasses(entry, names)
          }
        })
      }, null, 2)
    }
  }

  // --------------------------------------------------------------- screens

  // The screens that get a bar (bar option screens). Names that match no
  // connected monitor fall back to every screen, so an unplugged monitor
  // never leaves the bar nowhere.
  readonly property var barScreens: {
    var all = Settings.toList(Quickshell.screens) || []
    var wanted = root.settings.screens
    if (wanted === "all" || all.length <= 1) return all
    var names = []
    if (wanted === "primary") {
      var monitors = Settings.toList(Hyprland.monitors.values) || []
      var first = null
      for (var i = 0; i < monitors.length; i++) if (!first || monitors[i].id < first.id) first = monitors[i]
      names = first ? [first.name] : []
    } else {
      names = wanted.map(function(name) { return name.toLowerCase() })
    }
    var picked = all.filter(function(screen) {
      return names.some(function(name) { return name.toLowerCase() === String(screen.name).toLowerCase() })
    })
    return picked.length > 0 ? picked : all
  }

  readonly property int barCount: barVariants.instances.length
  Variants {
    id: barVariants
    // After the first read of the settings file (settingsRead).
    model: root.settingsRead ? root.barScreens : []

    delegate: Component {
      BarWindow {
        required property var modelData

        screen: modelData
        bar: root
      }
    }
  }
}
