# CLAUDE.md: Transom

For an agent (or the maintainer, months later) picking this up with no memory
of how it was built. Read this first, then `README.md` (what users see: every
setting, how each part works) and `branding/BRANDING.md` (the name, logo and
palette). The reasons below matter as much as the rules.

This file is public with the repo: no personal details, nothing about the
maintainer's work setup.

## Status (2026-12-20)

Released and listed. 0.3.1 (2026-12-20, tag `v0.3.1`) is the latest
release, for Omarchy 4.6 (tested with 4.6.1 and Hyprland 0.57.2), and the
target of the open verification request
omacom/omarchy-plugin-marketplace#17761 (filed at 0.3.0's `f477417`, whose
one Medium, a save writing past the read cap, 0.3.1 fixes). Until that's
approved the listing stays on 0.2.0 (`0c6072e`, #15885, approved-and-verified
2026-12-03; the first listing was #15342 at `eb20a13`) and shows "Update
unverified". While the request is open, push only fixes for it: any later
commit on main shows "Update unverified" again.

0.3.1 took everything since 0.3.0 in one release and one review cycle (the
maintainer's call):
- that Medium fixed (`Settings.overCap`), and files read up to 1 MB;
- the save as the marketplace accepted it on Overherd 1.0.5 (rule 19): an
  atomic exchange that never loses another program's save, never deletes
  a version it replaced (kept as `.transom.json.kept-*`), and never lands
  in a file other than the one the click was made on; saves wait 2 s for a
  quiet moment; the file made private at the first read and every save;
- Omarchy's widgets shown again on 4.6, through the top bar's drawer
  (rule 1), and only Omarchy's own hosted;
- a clear bar that reads the wallpaper as Omarchy's does (its text color,
  or the mist), handed on as the very file checked;
- `barHidden` and `sessionLocked` for hosted widgets; no false "no widget
  called" warnings; Agents never hosted;
- ghost windows (closed, but still in Quickshell's list) left off the bar;
- a dropped item held where it's seen, then eased (`ui/DragSettle.qml`);
- "Transom settings…" opening the file again on 4.6;
- capped tray menus, show desktop letting go only of windows that came
  back, `minimize`'s window list capped, the shader's build checked by CI
  (`dev/shader-check`).
Its checks: strict-review rounds R13-R16, a full mutation check (all 337
killed on the final code), a live check with the maintainer.

`docs/PLAN.md` holds what's open, the maintainer's decisions and the
accepted findings. Every earlier release (0.1.0 to 0.3.1) and every review
round (R1-R16) is in its git history (the file as it was at `7ad7d3a`);
the rules below carry what they taught. 0.2.1 went out without a
verification request on purpose: the reviewer re-checks every new commit
against the December 2026 rules, so 0.3.0 was built to them first and got
the one request.

Unreleased work stays on a branch until its release (rule 21).

Decided 2026-11-23: removing the widget turns Transom off for installs
made with `--enable` (see "Platform facts", the bar-widget kind), and
nothing Transom may do changes that. So the way to go without the icon is
Transom's own switch, the bar option `topBarIcon` (the dropdown, and the
bottom bar's menu to bring it back), and the dropdown warns under it when
removing would turn Transom off (`Service.iconKeepsTransomOn`, from a
read-only look at shell.json's plugins list). A first try used a widget
setting ("Show icon" in `barWidget.schema`) until it turned out Omarchy 4.5
shows those nowhere.

## What Transom is

An Omarchy shell plugin: a Windows-style taskbar in a second bar along the
bottom of the screen, styled like Omarchy's top bar (theme colors, font,
height, the clear/glassy/opaque background). Left to right: an optional
start button (Omarchy's own menu widget) and quick launch, the taskbar
buttons, then the system tray, any of Omarchy's own bar widgets, and show
desktop. The taskbar is workspace-aware: it shows the windows on this
screen's workspace plus the ones minimized *from* it, so minimizing works on
every workspace, with or without Omarchy's dock. It replaces that dock.

It's for people who came from Windows and want its taskbar habits: one
button per window, click to focus, middle-click to close, right-click menus
worded like Windows', no Mac-style dock. It only writes its own settings
file. It never edits Omarchy's config, Hyprland's config or anything else
of the user's: moving widgets off the top bar or turning off the dock is the
user's call, and the README tells them how.

## The people and the projects around it

- **Maintainer: Cody** (GitHub `cwilliams5`). Came to Linux from Windows and
  knows Windows deeply. Explain Linux things plainly, with Windows
  comparisons where they help. Cody reviews anything outward-facing
  (publishing, posting, filing upstream) before it happens, and writes any
  upstream bug report in his own words.
- **Sister projects** (Cody's, each in its own repo):
  - **Latch** (Windows-style Alt+Tab) leaves `skip-taskbar` windows out of
    Alt+Tab the same way, and lists minimized windows using the same
    `omarchy-minimized-from-<id>` tags.
  - **Legato** (a Pocket Casts player) tags its picture-in-picture video
    window `skip-taskbar` while it's set to Always on top, and re-tags it
    when that changes; Transom re-reads window data on `pin` events for it.
  - **Sash** (Windows-style maximize on floating workspaces) maximizes by
    resizing, so its windows have `fullscreen` 0 and never need the
    stacking workaround below.
  - **Locus** (night light) and **Quiesce** (power options) are independent;
    their bar widgets were the models for Transom's (a service lookup with
    a fallback, a dropdown in Omarchy's panel style), and Quiesce's panel
    test for `tests/widget.test.sh`.
- **Omarchy** (the desktop: Arch + Hyprland + a Quickshell shell) is the
  platform. Transom borrows its minimize protocol, its dock's dispatch forms
  and drag math, its tray's icon matching, and hosts its bar widgets
  unchanged.
- **On Cody's laptop:** working copy `~/Work/omarchy-transom`; installed
  with `omarchy plugin add` from this repo, so the live folder
  `~/.config/omarchy/plugins/io.github.cwilliams5.transom` is a plain git
  clone, updated with `omarchy plugin update`. **Never commit inside the live
  folder:** a local commit blocks `omarchy plugin update`. (Transom was
  developed inside its live folder until 2026-11-23; that's why older notes
  say "edit in place".)
- **Origin:** started 2026-11-17 as a local plugin (`local.bottom-bar`) in
  the maintainer's own config, then split out and renamed (first commit
  `ee7afb1` imports it). Most features were built in one planned overnight
  run, from a plan kept outside this repo.

## Identity

- Name: Transom (the horizontal bar across a window: a bar on windows, and a
  building-trade word, like Omarchy's Arch). Repo `cwilliams5/omarchy-transom`.
- Ids:
  - plugin id `io.github.cwilliams5.transom`; manifest kinds `service` and
    `bar-widget` (the optional top-bar widget, `BarWidget.qml`; its
    dropdown's IPC target is the plugin id, as for any Omarchy panel)
  - settings file `~/.config/omarchy/transom.json` (until it exists, the
    layout in `src/Defaults.js`)
  - IPC target `transom`: `omarchy-shell transom windows | widgets | tray |
    set <id> '<json>' | show | hide | toggle | widget`
  - log prefix `transom:`
  - layer-shell namespace `omarchy-bar` (Omarchy's own, on purpose; see the
    rules)
  - window tags it reads: `omarchy-minimized-from-<id>` (Omarchy's), and
    `skip-taskbar` (leave a window off the taskbar)
  - widget ids in the layout: `tasks`, `quicklaunch`, `tray`, `showdesktop`,
    plus any Omarchy bar widget id (`omarchy.network`, `omarchy.menu`...)
- Version: 0.3.1 in `manifest.json`; tag `v0.3.1`.
- Branding: `branding/` (`python3 branding/build.py` regenerates it); the
  mark is "Crossbar", `icon.svg` at the root is the app icon.

## Layout

```
manifest.json         plugin id, kinds service and bar-widget; its entry
                      points are src/Service.qml and src/BarWidget.qml
src/                  the code (QML and JS; the paths below and elsewhere
                      in this file are inside it):
  Service.qml           the service: look, layout + settings (transom.json),
                        saving (updateWidget), Hyprland dispatches and app
                        launches for the widgets, the one-popup rule, the IPC
                        commands; one BarWindow per screen
  BarWindow.qml         one screen's bar: layer-shell window, the three
                        sections, WidgetSlot loader, auto-hide, widget drag
  BarMenu.qml           the right-click menu on empty bar space
  BarWidget.qml         the optional top-bar widget: icon + dropdown
  TopBarWidget.js       its pure logic: when the taskbar may hide, choices
  Registry.js           hands the service to the widget on non-Omarchy bars
  IconStyle.js          which style each app icon gets: app icons (tray,
                        quick launch) and window icons apart
  Hosting.js            which of Omarchy's widgets the bottom bar hosts
  Defaults.js           the release layout (widgets and sections only)
  CappedRead.qml        reads a small file through read-capped (rule 23)
  CappedWrite.qml       writes transom.json through write-swap (rule 19)
  WallpaperSample.qml   asks Omarchy which text color reads on the wallpaper
                        under the bar (a clear bar), or for the mist
  Look.js               that answer, checked; a theme color as #rrggbb
  Runner.qml            runs short helpers one at a time, under a deadline,
                        never detached (rule 24)
  read-capped           prints a regular file under a cap, or says why not
  write-swap            swaps new text in for a file, only if it's still
                        what was read (mv --exchange; rule 19)
  Settings.js           reads transom.json (readLayout: problems pause saving)
                        and checks an entry against a widget's spec
  TasksModel.js         taskbar settings spec + pure logic (which windows,
                        order, sizes, grouping)
  TrayModel.js          tray settings spec + pure logic (names, pins, overflow)
  QuickLaunchModel.js   quick launch settings + pinning
  Reorder.js            drag math: icons within a row, whole widgets on the bar
  IconSource.js         which icon references may reach a Qt Image
  CaptureCache.js       which windows are hidden from screen capture
  widgets/              Tasks, QuickLaunch, Tray, ShowDesktop, OmarchyWidget
  ui/                   CrossbarIcon (the mark, drawn for the top-bar
                        widget), AnchoredPopup (base of every popup), MenuCard,
                        MenuItemRow, TooltipPopup, AppIcon, WindowPreview,
                        ThumbnailPopup, OmarchyBarApi (the `bar` Omarchy's
                        widgets expect), DragSettle (holds a dropped item
                        where it's seen until the reorder lands, then eases)
  shaders/tint.frag     icon tint for mono/themed; .qsb is the compiled form
                        (rebuild with qsb from qt6-shadertools)
minimize              minimize a window (Omarchy's, minus its dock check);
                      stays at the top: users' Super+M lines point at it
tests/run             every test (`tests/run quick` skips the widget test)
tests/run.js          node tests for the .js files
tests/widget.test.sh  the real top-bar widget and service, offscreen, on
                      scratch files: dropdown, keyboard, saves, way back
tests/scripts.test.sh minimize against a stand-in hyprctl; the pointer chunks in Lua
tests/sealed.sh,      the widget test's private D-Bus (a bus that can start
  nested-bus.conf     nothing) and the checks on its own seals
tests/check-async-    fails on an asynchronous Image that may load a theme
  icons.py            icon (rule 22; scripts.test.sh runs it)
tests/mutate.js       plants tests/mutations.json one at a time; every
                      mutant must fail a test (--all adds the widget test)
dev/                  vclick.py (scripted clicks/drags), clicklog.py;
                      shader-check (tint.frag.qsb is tint.frag built by
                      qsb 6.12.1, byte for byte; `build` rebuilds it)
.github/workflows/    shader.yml: shader-check on every push, in a pinned
                      Arch image with that qsb (the only CI: the tests need
                      Omarchy's shell)
media/                README screenshots and GIFs
branding/             logo, lockups, alternatives, BRANDING.md, build.py
LICENSE, NOTICE       MIT; NOTICE carries Omarchy's MIT notice for the parts
                      adapted from it (keep its file list current)
```

## Rules that must not be broken (and why)

1. **Only ever write `~/.config/omarchy/transom.json`** (private to the
   user's account, rule 19; beside it, every version a save replaced, as
   hidden `.transom.json.kept-*` files never deleted, a hidden temporary
   file while a save runs (left behind only by a save killed mid-write:
   its disk stalled past the deadline and the kill 3 s later), and, only if two other programs save at the
   same moment as Transom, a `transom.json.conflict-*` copy kept rather
   than lost). Never `shell.json`,
   Hyprland config or anything else. Two exceptions, each on a click only
   and by Omarchy's own `omarchy-shell shell` commands (Omarchy writes its
   own file, as when a widget is dragged):
   - the bar menu's "Top-bar icon" puts Transom's widget back on Omarchy's
     bar after it was dragged off (`putBarWidget`), so the taskbar can
     always bring the widget back as the widget brings back the taskbar;
   - ticking one of Omarchy's widgets that 4.6 hasn't built puts it first
     in the top bar's drawer (`putBarWidget`), then, once the top bar's
     layout shows it there, marks that entry as Transom's (`setBarWidget
     <id> placedBy '"io.github.cwilliams5.transom"'`; a mark the layout
     doesn't show once that command is over is asked for once more, then
     said, since unticking couldn't take the widget out without it:
     `Service.markInDrawer`); unticking takes it
     out (`setPluginEnabled <id> false`) only if the drawer has the only
     copy and it carries the mark (`Hosting.placedHere`;
     `Service.toggleOmarchyWidget`). The proof sits on the entry: one the
     user added has no mark, and Omarchy removes the first copy it finds,
     so a copy on show is never risked. (The mark goes where Omarchy moves
     the entry: Transom's entry, dragged out of the drawer and back, is
     still Transom's.) What's judged is the layout once a command is over, never its
     answer: "ok" also comes when Omarchy did nothing (a clone of the
     widget on its bar). (A first version kept a list in transom.json: a
     failed command or a hand re-add made it wrong in both directions.)
     Never at start-up or on an update: a widget that went blank offers
     the click in its row.

   Users trust a plugin that keeps to its
   own file, the README promises it, and the marketplace review checks what
   a plugin writes.
2. **The settings file lives outside the plugin folder.** Omarchy reloads a
   plugin whenever any file in its folder changes, and the bar writes its
   settings from its menus: a file inside would reload the plugin on every
   click.
3. **Strings from outside never index a plain object.** Window classes, tray
   ids, group keys and setting names go into `Object.create(null)` maps or
   are read through `hasOwnProperty`. A window class named `constructor`
   crashed the grouping (marketplace review round 2, fixed in `eb20a13`).
4. **Icons never load from the network, and an app's menu icon never from
   a file.** Anything an app controls (a window's app id, a tray menu
   icon) is only a theme icon name; any other reference becomes a local
   URL or nothing (`IconSource.js`). Qt's Image fetches whatever URL it's
   given. A menu icon loses the folder an app gives it
   (`image://icon/<name>?path=`): Quickshell's icon provider reads a file
   there on the shell's main thread, so a pipe would hang the shell. The
   tray icon is a theme name too (since 0.3.0, `IconSource.trayIcon`): its
   own name when the theme has it, else its launcher's icon (the launcher's
   `Icon=`, a theme name or a file as for the taskbar's buttons: never a
   file the tray app names over D-Bus). Quick launch takes icons from the
   settings file as theme names only, its `app` names too
   (`QuickLaunchModel.icons`). Until then it
   used the app's folder or file, a known limit Omarchy's tray shares; the
   marketplace reviewer's December rules made it a likely finding.
5. **Windows hidden from screen capture are never captured.** Omarchy marks
   password managers `no_screen_share`; thumbnails show their icon and say so
   instead (`ui/WindowPreview.qml`, `CaptureCache.js`). A check with no
   clear answer ("window not found", a failed hyprctl) captures nothing
   either, and an answer is only ever filed under the window it was asked
   for (R1-L5). Hyprland itself also blanks such windows.
6. **No motion or noise by default.** Titles are cut off with "…" and never
   scroll; nothing flashes for attention; every animation goes through
   `Style.duration()` so reduced motion turns it off; slide-in reveal is an
   option, off by default.
7. **Release defaults stay plain** (`Defaults.js`: taskbar in the center,
   tray and show desktop on the right, everything else off). Anything
   optional is a setting with a sensible default, and the important ones are
   a switch in the bar menu. Nobody's personal setup goes in the defaults.
   `Defaults.js` holds the layout only (which widgets, where), never a
   setting's value: the first save copies it into the user's file, and a
   value written there stays even when its default changes (0.1.0 wrote
   `"activeClick": "nothing"` into every file, so 0.2.0's new default never
   reached those users). Defaults live in each widget's spec.
8. **Minimize the way Omarchy does:** the window goes to `special:minimized`
   with the tag `omarchy-minimized-from-<workspace id>`. Omarchy's own
   minimize, Latch and Transom all read it; don't invent another protocol.
9. **A minimized window always has a button somewhere** (`belongsTo`
   checks for minimized first): a dialog, a hidden or `skip-taskbar`
   window, one with no minimized-from tag, or one minimized on a screen
   with no bar. Otherwise nothing on screen could bring it back (R1-H1,
   R1-H2, R1-M2: each of those once vanished). `minimize` doesn't move a
   window whose tag didn't land. The exceptions are the user's choice: the
   taskbar setting `minimized: "hidden"` takes minimized windows off it,
   and the taskbar buttons can be switched off, so a window minimized then
   (a click on the active one, Super+M) has no button. Show desktop keeps
   every window it minimized that's still down, so its next click brings
   them all back even then.
10. **`isMaximized` means Hyprland's real maximized state (`fullscreen` 1).**
    Only those need the stacking workaround; a resize-style maximize (Sash)
    takes the plain raise.
11. **Lists from Quickshell aren't JS arrays.** `tags` from `lastIpcObject`
    and lists passed through QML properties are Qt sequences:
    `Array.isArray` is false. Use `toList()` (`Settings.js`,
    `TasksModel.js`). The first version hid every minimized window this way.
12. **Re-read window data on events, never on title changes.**
    `lastIpcObject` (tags, floating, fullscreen, hidden) only updates on
    `Hyprland.refreshToplevels()`. `Service.qml` refreshes after
    `TasksModel.REFRESH_EVENTS` (window events, pins, groups, the active
    window), with a timer that's started, not restarted
    (`TasksModel.startsRefresh`), so a stream of events can't starve it.
    Titles are left out: an animated title (a coding agent's spinner)
    changes several times a second.
13. **A save must not rebuild widgets.** `BarWindow.qml` keeps each section in
    a ListModel keyed by widget id and moves or updates entries in place;
    rebuilding every widget made Omarchy's hosted widgets re-register their
    panels.
14. **Popups go through `ui/AnchoredPopup.qml` and the one-popup rule.** Call
    `bar.claimPopup(owner)` before opening and give the owner
    `closePopups()`. The outside-click grab arms 50 ms after showing (armed
    earlier, a click on the menu counted as outside and closed it before the
    row ran), and the popup keeps its last anchor while hiding (dropping it
    moved the popup to the corner for a frame).
15. **Use the `omarchy-bar` layer namespace.** Hyprland's layer rules for
    Omarchy's top bar (glassy blur, no slide-in, the window-glassy toggle)
    then apply to this bar too, so it always looks like the top one.
16. **The top-bar widget stays optional, and a hidden taskbar always has a
    way back.** Transom must work the same with no widget anywhere. The bar
    option `visible` only hides the taskbar while a live copy of the widget
    has counted itself (`Service.widgetLive`), with its icon showing
    (`topBarIcon`). For the first 10 s after start-up Omarchy's layout
    listing it counts too, so a hidden taskbar doesn't flash up at every
    start; after that a widget listed but never drawn (broken by an update,
    a replacement bar) is no way back (R1-M1). Transom's own widget is never
    hosted on its own bar (`Hosting.canHost`, R1-H3). When the last copy
    has been gone a second, the taskbar shows; nothing is written, so a
    saved "hidden" applies again when the widget comes back (R2-L7: a
    monitor change used to rewrite the file). Hiding the icon shows the
    taskbar in the same save, and a hidden icon is invisible with no width,
    so Omarchy's bar skips it for Tab and its numbered panel keys (R2-L11).
    On an install Omarchy lists only on the bar, removing the widget stops
    Transom outright, so it comes back as it was. Transom reads shell.json
    (the plugins list) but never writes it.
17. **The bar's clicks leave the pointer alone, without touching the user's
    setting.** Hyprland moves the pointer to a window focused by command.
    Unless `pointerToWindow` is on, every action goes to Hyprland as one Lua
    chunk (`hyprctl repl`, `TasksModel.dispatchChunk`) that saves
    `cursor.no_warps` and `cursor.warp_on_change_workspace`, turns the
    pointer moves off, runs the steps (each in its own `pcall`), and puts
    the values back. Hyprland runs a chunk start to finish, so nothing else
    sees the change (Latch does the same). `minimize --keep-pointer` does it
    for the bar's minimizes; Super+M (no flag) keeps Hyprland's behaviour.
    Saving and setting are guarded too: if Hyprland ever drops or renames
    one of those options, the steps still run and nothing stays switched
    off (unguarded, every action stopped, or `warp_on_change_workspace`
    stayed 0). Verified in a nested Hyprland, 2026-11-24; the chunks also
    run in Lua against a stand-in API in `tests/scripts.test.sh`. A
    `dispatch` action's steps can't interleave with another action's;
    `minimize`'s tag dispatches run before its chunk.
18. **Strings in `hyprctl` Lua dispatches are only Hyprland's own values**
    (window addresses, workspace ids). The marketplace reviewer blocks
    untrusted text reaching Hyprland's Lua. `Service.target()` accepts only
    `0x` + hex. Quote shell arguments with `Util.shellQuote`.
19. **Never save over a settings file Transom couldn't fully read.** Every
    change goes through `Service.saveChange`: it shows at once (memory),
    and is queued; the file is read afresh (`saveRead`, rule 23), every
    queued change is applied to what was read, and the result is swapped
    in for the file by `src/write-swap` (`CappedWrite.qml`), only if the
    file still holds what was read (below). A missing file starts from the
    defaults (`Defaults.js`); one that's there but can't be read, isn't a
    regular file, is over the cap, or that `Settings.readLayout` finds a
    problem in (invalid JSON, a section that isn't a list, entries without
    an id) is never written. Memory (`layout`) mirrors the file for the bar
    to draw; a save is built on the file it just read, so the rule doesn't
    depend on the watcher having seen every change (a replaced symlink,
    R2-M1) or on any flag being set by another path (R3-5 was such a path).
    A change while the watcher knows of a problem is refused at once, and
    that refusal points the watch at the path afresh and reads the file
    again, so a fix the watch missed is found and the next change goes
    through. A read that was too slow or couldn't read, the watcher's or a
    save's, is tried once more 3 s later before it counts (a busy login),
    never in a loop; once the watcher's has counted (said, the bar on what
    it last had or the safe defaults), the file is read again up to three
    times, 5 s apart, so it shows when the load has passed without a click
    (`readRecoveries`); a save's second failure loses its changes and says
    so (`saveError`, until a save works: the file may read fine by then, so
    it isn't filed as a file problem a later read would clear).
    Saves are asynchronous since 0.3.0 (the read is a helper process, rule
    23): callers learn the result from `saveError` and `settingsError`,
    and the replies say so (`set` answers "saving: ...", show and hide
    "(saving)"). While a save runs the watcher doesn't read (the save reads
    for the bar at its end): a click costs three short helper runs (the
    fresh read, the write, the read for the bar).
    **The write never loses another program's save, never deletes a
    version, and never lands in a file the click wasn't made on** (an
    editor, a dotfile manager; the README invites hand edits). Overherd's
    settings writer is this one, and the marketplace reviewer took it
    through four rounds on Overherd (#18670) before accepting it at
    Overherd 1.0.5; `write-swap` is that accepted version (Transom keeps
    the file 0600; Overherd keeps the file's mode). What it does:
    - The save's read gives its digest and the file it read
      (`read-capped --digest`: `<sha256>@<dev>:<inode>`, from the
      descriptor read; for a missing file the folder it was missing from,
      `-@<dev>:<inode>`). `write-swap` resolves every link on the way and
      writes only into that very file (or, for a missing one, only into that
      folder), holding what was read.
    - The new text (on its stdin, never its command line) goes to a private
      temporary file beside the file, must be whole (a full disk cuts it
      short: nothing written), is synced to disk (Qt's `QSaveFile` did; an
      exchange doesn't get the kernel's rename flush), then swaps in with
      `mv --exchange` (Linux's atomic exchange) and what came out is
      checked.
    - Two kinds of "not what was read", told apart: the same file holding
      other bytes (another program saved it in place: exit 7, "changed")
      is retried once, the change applied on top of the file read again; a
      different file (a link re-pointed, the file replaced, removed, made
      where there was none, or turned into a folder, pipe or link: exit 10,
      "moved") is never retried: every pending change is dropped, the bar
      shows the file that's there (at once when the drop came from a read
      of it; else once it's read, and meanwhile what it showed: the
      defaults if it showed no file), and the next click is the user's
      decision (`Service.dropPending`). Until then the binding stays on the
      file the bar showed, so a click in that moment is dropped too. The
      reviewer refused the retry of a "moved" save: it replayed the click
      onto the new file.
    - **Nothing is ever deleted after the swap**: every version the name no
      longer holds (the one a save replaced, and a save's own text swapped
      back after a refused swap) is kept beside the file as
      `.transom.json.kept-<date>-<time>-<random>`, renamed, never copied,
      so an editor still writing into it through a descriptor it opened
      keeps its write (each keeps the mode the file had: a file Transom
      made is 0600; one an older Transom or another program made may not
      be). Nothing prunes them; the README gives the `rm` line
      (Cody, 2026-12-17). The reviewer refused deleting one after a check
      "at one instant" (Tracery #18687, Overherd 1.0.4). Only the
      temporary file before any exchange may be deleted; a static check in
      `tests/scripts.test.sh` fails on any other deletion.
    - Should yet another program save during that same instant, the
      version that would be lost is kept as
      `transom.json.conflict-<time>-<random>`, the user is told (a
      notification), and that save is dropped, never retried (exit 9,
      "kept").
    - Where the disk can't swap files, nothing is written (a check followed
      by a plain replace could lose a save: #18192, #18281, #18327). A
      read-only file isn't written. A write past its deadline isn't known
      to have landed, so it's never counted as saved.
    - Stopped by its deadline before the swap, the helper removes its
      temporary file (its own TERM trap, which matters: GNU `timeout`
      signals the script and then its process group, and under load bash
      without one lost its EXIT trap, 3 leaks in 3 runs; 0 in 6 with it);
      after it, it ignores the stop until the check and its clean-up are
      done (milliseconds; only the kill three seconds later could cut
      that short: `timeout -k 3 5`, as Overherd's accepted writer has it).
      The writer runs directly under that deadline (`CappedWrite`): with a
      shell between, the shell dies at the stop, `timeout` sees its child
      gone and never sends the kill, and a writer past its swap would run
      on with no deadline at all.
    - **A click is bound to the file the bar showed** (`viewFile`, the
      identity of the read the bar's settings came from, or of the file the
      last save made: `write-swap` prints it). A save whose own fresh read
      finds another file drops the changes the same way, and so does the
      watcher's read of another file while changes wait for their quiet
      moment (below: an editor's rename-save then would otherwise become
      the file shown, and the waiting click be saved into it). A read of
      the same file meanwhile shows the waiting changes on top of it
      (`withQueued`).
    - **Saves wait for a quiet moment** (`saveDelayMs`, 2 s after the last
      change), so a burst of clicks (stepping through the clock's formats)
      is one write and one kept version; changes show at once. A change
      something waits on (a widget going into the top bar's drawer, the
      file opened in an editor) writes at once (`now`). A change in those
      2 s is lost if the shell stops or the plugin reloads (a plugin
      update) before it's written (Cody chose the batching, 2026-12-17).
    The temporary file is private (0600, `mktemp`), so the file is after
    every save, as Omarchy's own `shell.json` is: it lists the user's
    apps. The first read after a start, and every save's own read, make
    it private too if it isn't (`read-capped --private`: on the descriptor
    read, so on that very file, and only when group or other bits are
    set), so a file an older Transom left readable doesn't stay so until a
    save, and the version a save keeps beside the file is private too. Not
    the watcher's later reads: a chmod makes a change event the watcher
    reads again, and where one is taken and ignored (a vfat or network
    folder) that would be a loop. A list setting
    (tray pins, hidden names and order, quick launch's apps) changes as a
    function of the list as read (`updateWidget(id, { key: function })`,
    `Settings.listEdit`): pin and unpin (which one is decided at the
    click, from what the menu offered), hide, unhide and remove go by name
    or value,
    and a quick launch drag applies only to the list it was made on (else
    it's dropped, and logged), so a hand edit to the same list that the bar
    hasn't read yet is kept (the reviewer's #17590, 0.3.0). A save whose
    text would be over the cap writes nothing and says so (`saveError`,
    `Settings.overCap`, counted in UTF-8 bytes): pretty-printed, a compact
    file under the cap can grow past it, and the next read would refuse the
    file Transom wrote, pausing saving for good (the reviewer's finding on
    0.3.0, #17761). Redesigned this way in
    R4, after three rounds each found a path that left memory out of step
    with the file. The watcher's reads and the save's own read set
    `settingsError`: the bar menu and the dropdown say so, and one
    notification is sent (once the problem has lasted half a second, so an
    editor's in-place save doesn't trigger it; again after one clears).
    Keys Transom doesn't know are kept (a `__proto__` key too). A change
    that couldn't be saved puts the display back to what's on disk and
    says so until a save works (`saveError`). Showing the taskbar works
    while saving is paused, since it's the way back (R2-L3): `shownAnyway`
    holds it over any layout read with a problem (a file that can still be
    partly read says hidden again), and the next save that lands writes
    it; a good file that changed, or hiding, ends it (the same text read
    again after a problem doesn't). A file broken at start-up runs on the defaults minus
    anything that closes or launches (`Settings.safeLayout`, R2-L4), and
    the bars wait for the first read (`settingsRead`), so neither the
    defaults nor a taskbar saved as hidden flash up at start (a first read
    too slow twice counts as a read: the bars come up on the safe defaults
    and the file is read again, above). Why: a typo
    made the next click replace the whole file with the defaults (R1-H4).
20. **Helpers have deadlines, and a late or failed answer does nothing.**
    Every `hyprctl` call has a deadline of its own (`timeout -k 1 1` or
    `-k 1 2`, in `minimize`, `Service.dispatch` and the thumbnail check), so
    nothing outlives a shell that killed only its direct child, and a helper
    that ignores the polite stop is killed a second later (without `-k` it
    would keep its Process running, and a Process that waits for its end
    never runs again). Every helper output the shell collects is cut at the
    source (`| head -c 4097`, a longer answer counting as none), or bounded
    by what its helper prints (read-capped's cap; write-swap's one line it
    builds itself), each such collector marked `output-capped:`: a
    `StdioCollector` buffers it whole. The deadline wraps the whole pipeline
    (`timeout -k 1 2 bash -c 'cmd | head -c 4097'`), never sits inside it:
    there, the reader could wait on anything that kept the output open (the
    marketplace reviewer's #16241). `tests/scripts.test.sh` checks both
    over the code. `minimize` reads the window list the same way (cut at
    4 MB), and a list it can't read is no answer: it tags and moves
    nothing rather than leave a window with two minimized-from tags.
    Show desktop's chain
    runs under `timeout`, which ends everything the chain started, not just
    its shell (R3: a QML watchdog that set `running = false` signalled bash
    only; each `hyprctl` inside has its own 2 s deadline, in a process group
    of its own). A chain timeout had to kill ends by a signal, not an exit
    code: that counts as past the deadline too. Better still is nothing to
    wait for: the tray's left click reads
    the app's windows from the shell's own window list at the moment of the
    click (R4). Its helper script, which asked D-Bus and the process tree,
    needed deadlines, staleness rules and failure flags, and every review
    round found another way for it to answer late or wrong (R1-M3, R2-M2,
    R2-L6: a hung app once made a click land a minute late, then launch a
    second copy).
21. **Unreleased work stays on a branch.** `omarchy plugin update` pulls
    main, so main is what every user runs, marketplace verification or not
    (R1-M4).
22. **Theme icons load synchronously, on the main thread; only files load
    in the background.** An Image whose source can be an `image://` URL
    binds `asynchronous: !String(source).startsWith("image://")` to its own
    source, under an `// async-image-ok:` comment (bound to what the source
    is worked out from instead, a load can start before the binding
    flips). Asynchronous, Quickshell's icon provider runs on Qt's loader
    thread and uses Qt's icon cache, which has no lock, while the main
    thread uses it for every synchronous icon (another plugin's, Omarchy's)
    and every `Quickshell.iconPath(name, true)`. The whole shell crashed,
    ten times in a week, as windows opened and two plugins asked for the
    new app's icon at once. `tests/check-async-icons.py` fails on an
    asynchronous Image whose source isn't plainly a file or marked, and the
    widget test checks the real loads.

23. **No file is read in the shell.** `transom.json`, `shell.json` and
    Omarchy's default-agent file are read by `src/read-capped`, run under
    `timeout -k 1 2` (`CappedRead.qml`): a regular file of at most a cap
    (1 MB, 2 MB, 256 bytes) holding UTF-8 text, and what it prints is the snapshot the shell
    parses, never reopened. A watch-only `FileView` (`preload: false`) says
    when to read again, and there's no other `FileView` (writes go through
    `write-swap`, rule 19). A pipe, a device
    or a huge file there is a problem the menus show, never a stall of the
    whole desktop shell. NUL bytes become `\001` before the byte count
    (bash would drop them, shrinking the count): such a file is never
    taken for valid JSON. `transom.json` is read up to 1 MB though a save
    never writes past 256 KB (`configReadCap`, `configCap`): a file an
    older Transom wrote past 256 KB (0.3.0 could) is shown; a change that
    would leave it over 256 KB says so, and one that fits is saved (the
    writer gets the read cap, so it checks the version it replaces whole). The type is checked again on the descriptor
    opened (a pipe swapped in after the first check is no file to print).
    Bytes that aren't UTF-8 (a hand edit saved as
    Latin-1) are refused too: the shell would decode them as U+FFFD, and
    the next save would write that instead of the user's byte.
    `tests/scripts.test.sh` checks that every
    `FileView`, namespaced or not, has `preload: false` and that nothing
    calls `reload()` or `text()` on one, and tests the helper against a
    pipe, a link to `/dev/zero`, a folder, over the cap, NUL bytes,
    unreadable and a stalled read. Why:
    the marketplace's reviewer blocks a file loaded whole in the shell
    (#16930, December 2026) and asks for the read itself to be bounded, not
    a check followed by a read (#16472, #16912). `defaults.json` became a
    constant (`Defaults.js`) for the same reason.

24. **Short runs go one at a time, never detached.** Every Hyprland
    action, the bar's minimize, hosted widgets' `omarchy-shell` calls,
    putting the top-bar widget back and the notifications run through
    `Runner.qml`: one Process at a time under `timeout -k`, at most 8
    waiting (the oldest that may be dropped goes),
    a run that waited over 3 s dropped when its turn comes, a newer focus
    replacing one still waiting, an action's clean-up (its window's
    animation back on, 0.4 s later, and only for an action that ran) never
    dropped, a backstop tied to its run, and done(ok, ran) for the caller.
    Two known limits: a run that already started during a stall can still
    land late (its request waits in Hyprland's socket after `timeout` ends
    `hyprctl`), one per deadline instead of one per click; and a clean-up
    still waiting when the plugin reloads is lost, leaving that window's
    animations off until it closes. Three runners (Hyprland actions,
    `omarchy-shell`, notifications), so one stalled service never holds up
    another. Show desktop's record lets go of windows only once Hyprland
    has answered the restore, only if no click minimized on that
    workspace since, and then
    only of those the window list shows back a moment later (a move
    Hyprland refused leaves its window recorded; with the taskbar buttons
    off the record is their only way back); its minimize chain is a Process of its own (rule 20). Only app
    launches stay detached (and a hosted widget's own `bar.run`, as
    Omarchy's API runs it): an app outlives what started it, as with
    Omarchy's dock. Each says so in a `// detached-ok:` comment, and
    `tests/scripts.test.sh` fails on any other. Why: during a Hyprland
    stall, a spun wheel started a run per notch, landing in any order and
    late, and show desktop forgot windows it never got back (the
    marketplace reviewer's #17219, #17433, #17056; 0.3.0).

## How it works, in one screen

- **Service.qml** loads as an Omarchy `service` plugin. Omarchy's `bar` kind
  would replace the top bar, so this opens its own layer-shell windows: one
  `BarWindow` per screen in `barScreens` (bar option `screens`).
- **Look** comes from Omarchy: `Commons.Color.bar`, `Style.font`,
  `Style.bar.sizeHorizontal`, and the top bar's `background` choice read
  from `shell.barConfig`. The bar hides when the top bar does
  (`shell.bar.barHidden`, Omarchy's toggle flag) unless the bar option
  `hideWithTopBar` is off (Transom as the only bar), and under a real
  fullscreen window (`fullscreen` bit 2), not under a maximized one.
- **A clear bar** (Omarchy's background `none`) reads the wallpaper as
  Omarchy's clear top bar does: `WallpaperSample.qml` asks Omarchy's
  `omarchy-bar-text-color bottom <size> <bar text> <background>` which of
  the two theme colors reads on the strip under the bottom bar. The
  picture is opened once and every check (a regular file, at most 64 MB, a
  JPEG, PNG or WebP by its bytes) and the helper work on that one file
  (`--background /dev/fd/3`): a file put at the path after the checks is
  never handed on. As on
  Omarchy's bar there are two text colors: `barForeground`, for what's
  drawn on the bar itself (labels, icons, the flyout's "^"; hosted
  widgets' `bar.barForeground`), takes the answer; `foreground`, for cards,
  menus, the tray's flyout and hosted widgets' panels (on the theme's
  background), stays the theme's. When neither reads, the answer is
  `mist`: the text keeps the theme's color and a band of the bar's color
  goes behind the bar (`BarWindow.qml`'s mist window, Omarchy's own
  `EdgeMist`). An answer is taken only for the question it answers (the
  colors, the size and the wallpaper it was asked about); while a newer one
  is asked on a bar that stayed clear, the last answer stays (as Omarchy's
  does: no flash at a wallpaper switch), and coming back to a clear bar
  only an answer to the current question shows. Asked on start and when the
  look, the theme's colors, the bar's size or the wallpaper change (a watch
  on `current/theme`), never on a window event; never while opaque or
  glassy, even by an ask still waiting on its 300 ms timer. Hosted widgets
  get the theme's bar color as `bar.background` (their panels draw with
  it), and an app icon's shades follow what's behind it
  (`AppIcon.backdrop`: `barForegroundInverse` on the bar). Known limits, as Omarchy's: one answer for every screen,
  sized for the first monitor; a run that fails or times out leaves the
  theme's color until the next change. Unlike Omarchy's, it doesn't check
  the stretches under widgets apart (`--spans`): the taskbar's change with
  every window.
- **Layout and settings:** `transom.json` holds `left`, `center`, `right`
  (lists of `{ id, enabled?, ...settings }`) and a `bar` object (bar-wide
  options, `barSettingsSpec`). `Settings.readLayout` reads the file and
  reports anything it can't use; while it has a problem nothing is saved
  (rule 19). `Settings.parse` checks each entry against its widget's spec;
  bad values fall back to defaults and are logged. Menus save through
  `updateWidget` (or `moveWidget`) → `saveChange`, which queues the
  change, reads the file afresh (read-capped) and swaps in the whole file
  with every queued change (write-swap, only if the file is still what was
  read); `layoutText` stops our own write
  coming back through the file watcher as a second rebuild.
- **Widgets** are loaded by `WidgetSlot` (BarWindow.qml) from the `widgets`
  map in Service.qml, or `widgets/OmarchyWidget.qml` for an Omarchy widget
  id. A widget can declare `bar`, `panel`, `settings`, `screenCenterX`, and
  `fills: true`; the slot fills them in. The README's "Adding a widget" has
  the recipe.
- **Windows** come from Quickshell's `Hyprland.toplevels`, minus the ones
  Hyprland no longer has (`Service.toplevels`, below), turned into plain
  objects by `TasksModel.describe`; `TasksModel.belongsTo` decides which
  taskbar shows each one (`windows`: workspace, monitor or all).
- **Ghost windows:** Quickshell can keep a window after it closed, for
  good (platform facts, "Quickshell's window list"): a button nothing
  closes. About 1.5 s after a burst of windows opening or closing, the
  service asks Hyprland's own list once (`hyprctl -j clients`, capped,
  under a deadline, about 20 KB and 20 ms for 20 windows), and any window
  Quickshell had when it asked that the answer doesn't list is left out
  everywhere: the taskbar, the tray's window lookup, show desktop, the
  bar's fullscreen check (`TasksModel.ghosts`, `Service.checkWindows`).
  Only a clean answer counts: a failed or late one changes nothing, so a
  real window never loses its button to this. A window opening at a
  ghost's address (Hyprland reuses them, and Quickshell then revives the
  ghost's object for it) is shown at once, and a check asked before it
  opened isn't the judge of it (`Service.windowOpened`). Chosen over trusting
  Quickshell's Wayland handle for each window (`HyprlandToplevel.wayland`),
  which could hide a real window when that protocol is late.
  `omarchy-shell transom windows` marks a ghost (`ghost: true`).
- **Actions** are Hyprland Lua chunks run with `hyprctl repl` through the
  actions runner, one at a time (`Service.dispatch`, `Runner.qml`, rule 24;
  logged with the `transom:` prefix). Bringing a window forward is focus + `alter_zorder
  top`; a real maximized window gets the un-maximize/raise/re-maximize
  workaround (`raiseSteps`, bar option `maximizedRaiseWorkaround`) for a
  Hyprland 0.56.2 stacking bug.
- **The tray** reads Quickshell's `SystemTray` (StatusNotifierItem). Its
  Windows-style left click finds the icon's app through its launcher
  (`TrayModel.findEntry`: id, window class, display name or the id's last
  part), takes the app's windows by the classes it names from Hyprland's
  window list (`TrayModel.appView`), compares them before and after the
  app's own click, and steps in only if the app did nothing. App menus are
  drawn by Transom: Qt's native menus can't open in Omarchy's shell. At
  most 200 entries of a level are drawn and 8 levels entered
  (`TrayModel.MENU_ROWS`, `MENU_DEPTH`): the app fills its menu, and a
  huge one would cost a row and an icon lookup each on the shell's main
  thread. The rows are a plain list of at most 200 entries
  (`TrayModel.shownEntries`), worked out once a burst of changes has landed
  (`Qt.callLater`), not at each: Quickshell adds a menu's entries one at a
  time, and a list rebuilt at each entry (then a delegate made per entry)
  each made a big menu cost far more than its rows as it filled.
- **Omarchy's own widgets** come from `barWidgetRegistry` (injected by the
  host a moment after load). Omarchy's own only (`Hosting.canHost`, by
  `metadata.firstParty`), typed into the file or picked from the menu:
  another plugin's widget would get Transom's scoped shell, and with it
  Transom's own service (platform facts, the widget catalogue). Not Agents (`Hosting.NOT_HOSTED`): each copy
  runs its own usage updates with its own settings, so one here would ask
  every AI provider, whatever the top bar's copy switched off. Omarchy 4.6 builds one only while its own bar
  has it, so the bar menu's page (`Service.toggleOmarchyWidget`,
  `Hosting.needsDrawer`) also puts it in the top bar's drawer; where the top
  bar has each comes from the live `shell.barConfig`. They get `ui/OmarchyBarApi.qml` as their `bar`;
  their panels open upward. Their settings are saved on their entry in
  `transom.json`, as Omarchy saves them on its bar: what a widget gives is
  its whole settings, so a key it leaves out is removed (Elsewhen drops its
  home city that way); Transom's own `enabled` for it stays
  (`OmarchyBarApi.updateEntryInline`).
- **Auto-hide:** the window stays mapped; hidden, its content sits below the
  edge and the input mask is a 2 px strip that brings it back. It reserves
  no space while auto-hiding, so windows reach the edge.
- **The top-bar widget** (`BarWidget.qml`, an Omarchy `Panel`) finds the
  service through `shell.serviceFor` (Omarchy's top bar) or `Registry.js`
  (any other bar), counts itself in `Service.widgetCopies`, and only reads
  state and calls the service: `toggleTaskbar`, `updateWidget`,
  `openBarMenu` (BarWindow opens BarMenu mid-bar on that screen),
  `openSettingsFile`. Its icon is `ui/CrossbarIcon.qml`, a Shape on the
  logo's 64-unit grid that Omarchy's `BarIconContent` scales into the slot.
  Its dropdown is built from Omarchy's kit (`KeyboardPanel`, `PanelHero`,
  `ToggleSwitch`, `Dropdown`, `Button`), so it looks and moves like
  Omarchy's own panels.
- **Diagnostics:** `omarchy-shell transom windows` prints every window, its
  tags, where it was minimized from and which screens' taskbars show it;
  `tray` does the same for tray icons; `widgets` lists Omarchy's widgets and
  which bar has them.

## Platform facts this depends on (re-check after updates)

Tested with Omarchy 4.6.1, Hyprland 0.57.2, Quickshell 0.3.2 (r7), on a
2x-scaled laptop screen (before that Omarchy 4.5.0-3 and Hyprland 0.56.2,
there and on a virtual second monitor).

- **Omarchy 4.6** (checked 2026-12-12 against its v4.5.0 and v4.6.1 tags):
  - its own minimize (Super+M) works on every workspace unless the dock's
    visibility is `off` (`omarchy dock visibility`); 4.5's worked on
    floating workspaces only. Disabling the dock plugin
    (`omarchy plugin disable omarchy.dock`) leaves the visibility as it was.
    The tag protocol and the dock's dispatch forms are unchanged;
  - `PluginBarApi` gained `barHidden` and `sessionLocked` (and dropped the
    center-reveal properties). `OmarchyBarApi` has both: Transom's own
    hidden state, and the scoped shell's `sessionLocked`, which 4.6.1 sets
    for "bar" plugins only (`shell.qml`, `barCapabilities`), so for Transom
    it stays false. Only the Media widget reads them, and it can't run on
    Transom's bar anyway (`firstPartyServiceFor`, below); a clear bar's
    `foreground` stays the theme's (panels) and `barForeground` takes the
    wallpaper's answer (`Bar.qml`);
  - a clear top bar gets a "mist" when no theme color reads on the
    wallpaper behind it: a band of the bar's color 1.5 times its height
    (`omarchy-bar-mist`, on the bottom layer, under windows, no input).
    The answer comes from `omarchy-bar-text-color` (since 4.5 it picked the
    text color; 4.6 added `mist`), which bounds its own ImageMagick work and
    prints one line. Transom asks it the same for its strip ("How it
    works", a clear bar);
  - `$HOME/.local/state/omarchy/current/theme` is a folder: a watch on it
    reports changes in `current/` too, where a wallpaper switch re-points
    the `background` link (`ln -nsf`, `omarchy-theme-set`). Omarchy's bar
    watches the same path;
  - the widget catalogue a service is handed can arrive in pieces after a
    reload: an id missing at first may come a moment later;
  - a plugin widget is built only when it's in Omarchy's own bar layout
    (`bar.layout` in shell.json; the `tray` section, the drawer hidden
    until hovered, counts); elsewhere its catalogue entry keeps its
    metadata with `component: null` (`shell.qml`, the widget loader), so a
    widget Transom hosts must also be on the top bar. There's no flag to
    keep an entry on the bar undrawn; the drawer is the only hidden place.
    `omarchy-shell shell putBarWidget <id> '{"section":"tray","index":0}'`
    puts one first in the drawer (`index`, `before`/`after` and `section`
    are accepted), `moveBarWidget` moves a placed one. A plugin's
    `barConfig` is up to date by the time either answers (`pluginsChanged`
    → `syncPluginApis`, in the same call),
    `setPluginEnabled <id> false` takes it off. For a bar widget that only
    drops its first bar entry (sections in the order left, centerBegin,
    center, centerEnd, right, tray), even one with another kind like
    `omarchy.menu`: nothing is disabled (`PluginRegistry.setEnabled`). And
    `putBarWidget` answers "ok" and does nothing while a clone of the
    widget is on the bar;
  - `omarchy-shell` talks to a socket of the shell's own (through `socat`),
    so commas in an argument arrive whole; only its fallback is `qs ipc
    call`, which splits at them (below);
  - the host creates a service with `createObject` and only then sets its
    `omarchyPath`, `shell`, `manifest`, `barWidgetRegistry` and
    `pluginRegistry` (`shell.qml`, the service loader): in
    `Component.onCompleted` they're still unset, so anything keyed on them
    (a clear look) happens on their change, not at completion;
  - `omarchy-launch-config-editor` (4.5's "open a config file" launcher,
    which also posted a toast) is gone: `omarchy launch config editor`
    answers "Unknown Omarchy command", and a detached run says nothing, so
    the bar menu's "Transom settings…" opened nothing until 0.3.1.
    `omarchy-launch-editor <path>` (in 4.5 too) opens the default editor.
    `tests/scripts.test.sh` checks that every Omarchy command in the code
    exists in the installed Omarchy;
  - Omarchy's Style reads its Hyprland options in one batched call
    (`hyprctl -j --batch getoption ...`);
  - every Lua call Transom's actions use still exists in Hyprland 0.57.2
    (checked with a read-only `hyprctl repl`). The stacking bug (below)
    is still there on 0.57.2 (re-tested 2026-12-12 with the clean nested
    repro from the maintainer's dotfiles), so the workaround stays.

- **A third-party service gets a narrow `shell` API:** `barConfig` (the
  `bar` section of shell.json) and `bar` (the top bar's size and hidden
  state). No app library and no full config, hence `gtk-launch` for apps and
  a settings file of its own.
- **Omarchy enables a plugin when its id appears anywhere in shell.json:**
  in `plugins[]`, or as a widget in `bar.layout` (`PluginRegistry.isEnabled`).
- **The bar-widget kind changes what enable and disable mean.** For a plugin
  with a `bar-widget` kind, `omarchy plugin enable` (and
  `omarchy plugin add --enable`) puts its widget on the top bar and adds no
  `plugins[]` entry; `disable` and dragging the widget off the bar only remove
  that bar entry; `omarchy plugin list` (and Omaplug, which reads it) calls
  it disabled unless its widget is on the bar (`setEnabled`, `listPlugins`,
  `inBar`). So a plugin installed that way stops entirely when its widget
  is removed, while one already in `plugins[]` keeps running. No Omarchy
  command adds a bar-widget plugin to `plugins[]`. `omarchy plugin remove`
  only clears an entry when the list says enabled, so it can leave a stale
  `plugins[]` entry behind (harmless). Checked in Omarchy 4.5.0-3's source,
  and live on 2026-11-23 for the `plugins[]` case.
- **Omarchy 4.5 has no screen for a widget's own settings**
  (`barWidget.schema` in a manifest): only third-party settings apps show
  them, or `omarchy-shell shell setBarWidget <id> <key> <json> '{}'`. So
  anything users must find goes in Transom's own menus. A widget saves its
  own settings by assigning `settings` (Omarchy's power widget does), which
  rewrites shell.json; Transom keeps its settings in transom.json instead.
- **Inside a property's change handler, a binding that depends on it can
  still hold its old value.** `BarWidget.syncCount` read `serviceReady` in
  `onServiceChanged` and never counted the widget; read the property
  itself there.
- **Omarchy's bar doesn't claim right or middle clicks on widgets** (only
  its custom-command widget uses them), so the widget can.
- **The widget catalogue** Omarchy hands a service (`barWidgetRegistry`)
  lists every bar widget, other plugins' and Transom's own included; each
  entry's `metadata.firstParty` says whether it's Omarchy's. Another
  plugin's widget hosted on Transom's bar would get Transom's scoped shell,
  and Omarchy's scoped `serviceFor` answers a plugin for its own id: such a
  widget would find Transom's own service, not its own (so Transom hosts
  Omarchy's own only; the marketplace reviewer gave two Mediums for that
  shape on another plugin, #18513).
- **`omarchy plugin update` leaves the old QML running** until the shell
  restarts (it reloads plugins from the compiled cache), with the new
  helpers beside it: a helper keeps taking the previous release's
  arguments for a release (`read-capped --private`, 0.3.0's, is still
  taken and means nothing), and the README says to restart the shell.
- **`hyprctl repl '<lua>'` runs a Lua chunk inside Hyprland**, start to
  finish, before anything else is handled (`hl.dispatch(hl.dsp…)`,
  `hl.get_config`, `hl.config`). Focusing a window by command moves the
  pointer to its center unless `cursor.no_warps`; switching workspace
  moves it too while `cursor.warp_on_change_workspace` (Omarchy sets 1).
- **`hyprctl` exits 0 even when Hyprland refuses**: read the reply.
  `hyprctl dispatch` answers `ok` (even for an address that no longer
  exists); `hyprctl getprop` answers `window not found` with exit 0.
- **`DesktopEntries.heuristicLookup` matches desktop entry ids only**
  (and a few window classes): "chrome", "Google Chrome" and "Claude" find
  nothing, though `google-chrome.desktop` and `com.anthropic.Claude.desktop`
  are installed (checked 2026-11-25). `TrayModel.findEntry` matches names
  itself. In a fresh shell `DesktopEntries.applications` is empty until
  something reads it: read it at load (`Tray.qml`'s `desktopEntries`).
- **Hyprland groups:** a group's other tabs are windows with `hidden: true`,
  and switching tabs changes only the active window (hence
  `activewindowv2` among the refresh events).
- **Omarchy's "Bottom Bar" setting** (`omarchy-bar position bottom`) puts
  its bar on the bottom edge too; Transom always takes the bottom, so the
  two stack there (R1-M5, a known limit; following Omarchy's bar to the
  other edge would need every popup to open downward).
- **A Quickshell Process that can't start sends no `exited`**, and setting
  `running = false` signals only its direct child: give a helper a deadline
  of its own (`timeout`, which signals its whole process group) and a
  backstop timer.
- **A Process with no `stdout` parser discards its output.** Quickshell's
  docs (v0.3.2) say the channel is "closed", but a helper's writes succeed
  and nothing reaches the shell's log (a 200 KB write, measured in a sealed
  Quickshell, 2026-12-08), so a helper that prints (`hyprctl`'s "ok") is
  fine without a reader.
- **`qs ipc call` splits an argument at its commas** (the widget harness
  passes JSON base64-encoded).
- **FileView** (Quickshell 0.3.2):
  - sends `saved` or `saveFailed` after `setText`, and nothing for text
    that's unchanged;
  - once a watched symlink is replaced or re-pointed, the watch stays on the
    old file, so later edits go unseen: point it at the path afresh
    (`reattachUserFile`). (`reload()` reads the path again; the watch is
    the problem.) Clearing `path` reports nothing, and the load after
    setting it again comes a moment later, even with `blockLoading`;
  - `setText` of text equal to what it holds is skipped without a signal,
    and after a failed write it holds the text that failed;
  - `blockLoading` doesn't make `reload()` wait; `blockAllReads` makes
    `text()` wait for the read.
  - `loadFailed(error)` comes for a missing file and an unreadable one
    alike: tell them apart with `FileViewError.FileNotFound`. A FileView
    with `blockAllReads` says which, synchronously, by the time `text()`
    returns (`loaded` or `loadFailed` has run).
  - `setText` writes on a background thread unless `blockWrites`, and a
    newer write cancels one still queued (`fileview.cpp`, `saveAsync`).
  - With `preload: false` it never reads, and `watchChanges` still works
    (a watch-only FileView): the watch covers the file and its folder, and
    a file created later is reported (`onWatchedDirectoryChanged`). A
    FileView whose path is a folder reports every change in that folder
    and its parent (a folder is never in the watcher's `files()`): watch a
    folder only until it exists. A file that appears while its watch is
    being pointed afresh can end up unwatched: rewrites go unseen until
    something else is created, deleted or renamed in that folder (seen as a
    flaky check on the agent file, 2026-12-08; rewrites of a file that was
    there when its watch was set are reported): point the watch at it again
    once a read finds it. A
    missing folder isn't watched: watch the folder's own path from its
    parent to see it appear (the agent file's `defaults/`). A watched path
    that was a symlink stays on its old target after the link is replaced,
    and a deletion isn't reported: point it at the path afresh.
- **Quickshell's icon provider runs on whichever thread the Image loads
  on:** the main thread for a synchronous Image, Qt's loader thread for an
  asynchronous one (Wayland has threaded pixmaps). It shares Qt's icon
  cache, which has no lock, with every lookup on the main thread, so theme
  icons stay on the main thread (rule 22). (R3 and R4 wrote here that a
  pixmap provider ignores `asynchronous`; believing it caused the crash.)
  For `image://icon/<name>?path=<folder>` it reads `<folder>/<name>`
  itself when the theme has no such icon (`iconimageprovider.cpp`). It
  never fails: a missing icon comes back as a purple and black "missing"
  picture with status Ready, logging "Could not load icon". A tray item's
  icon and its menu entries' icons come with the app's folder.
- **A synchronous Image that fails does so while its source is being
  set:** moving the source on from `onStatusChanged` then is a binding
  loop, and the failed picture stays. `AppIcon.skip` runs after the load
  (`Qt.callLater`).
- **Offscreen, with no platform theme, Qt has no icon theme folders**
  (only `:/icons`); unthemed icons still come from `<XDG_DATA_DIRS>/pixmaps`,
  where the widget test puts its theme icons.
- **`hyprctl repl` and `eval` empty `hyprctl configerrors`** (any Lua chunk
  does). Transom's actions are Lua chunks, so each click clears the list.
- **A request of exactly k * 1023 bytes freezes Hyprland 0.56** until
  hyprctl gives up: it reads 1023 bytes at a time and waits after a full
  read. The request is `/repl ` and the chunk (measured in a nested
  Hyprland, 2026-11-26: a 1017-byte chunk hung for the whole 4 s timeout,
  1016 and 1018 answered in 8 ms). `TasksModel.padRequest` adds a space.
- **GNU `timeout` kills its own process group, itself included,** when it
  has to send KILL (`-k`): it then ends by a signal (Quickshell: exit
  status 1, a crash), not with exit code 137.
- **Omarchy ships web apps as desktop entries named like native apps**
  (`~/.local/share/applications/Discord.desktop`: `Exec=omarchy-launch-webapp
  https://discord.com/...`, `StartupWMClass=chrome-discord.com__…`).
- **Omarchy's `Dropdown` assigns its own `value` on a pick**, which breaks
  a binding on it: re-bind in `onChanged` (R2-M3). `PanelSlider` emits
  `released` on every wheel event, so debounce saves (R2-L8).
- **Omarchy's bar counts a panel for Tab and its numbered panel keys only
  while it's visible with a size** (`Bar.qml` `panelNavigationSlots`).
- **`firstPartyServiceFor`** (media, idle, nightlight, notifications,
  remote-session) is given only to plugins of kind `bar`, so Omarchy's
  Media widget and most indicators can't work on Transom's bar (R2-M4).
- **Quickshell caches QML.** Saving a file in the plugin folder makes Omarchy
  reload the plugin, but already-loaded QML stays cached, so the old code
  runs. `omarchy restart shell` after any QML change (it refuses while the
  screen is locked; the bar blinks once).
- **Hyprland's IPC is the Lua API** (`hl.dsp.window.move({ ... })`). Copy
  forms from `/usr/share/omarchy/default/hypr/` and Omarchy's dock
  (`/usr/share/omarchy/shell/plugins/dock/Dock.qml`).
- **Tags a window rule set read back with a trailing `*`**
  (`skip-taskbar*`, `omarchy-minimized-from-3*`); match both forms.
- **Quickshell's window list** (`Hyprland.toplevels`, read in its source at
  `2b4501a`, `src/wayland/hyprland/ipc/connection.cpp`):
  `refreshToplevels()` adds and updates the windows in Hyprland's reply and
  never removes one missing from it, so a refresh asked just before a
  window closes and answered just after brings it back for good;
  `windowtitlev2`, `urgent` and `activewindowv2` events create a window
  they don't know. And `openwindow` for a workspace name it doesn't track
  is dropped: Hyprland 0.57 names a renamed workspace by its id there
  ("5" for Kumiko's "Game"; logged as "Got openwindow for workspace "5"
  which was not previously tracked"), so a window opened there appears
  only through a refresh, the racy path. Seen live 2026-12-16: a web app
  opened and closed within a moment left a button for good. Hence the
  ghost check ("How it works").
- **`lastIpcObject` is a snapshot** from the last `refreshToplevels()`;
  Quickshell keeps `workspace` and `title` current on its own.
- **Hyprland 0.56.2 stacking bug:** floating windows stay drawn over a focused
  maximized window and look clickable but aren't; neither `alter_zorder` nor
  `bring_to_top` helps. Tracked upstream as omacom/omarchy#16241 (fix PR
  #16404). When Hyprland or Omarchy fixes it, re-test, then remove
  `raiseSteps`' maximized branch, `isMaximized` and the bar option.
- **Omarchy's dock** does the same job; users turn it off with
  `omarchy plugin disable omarchy.dock`.
- **Omarchy's own widgets on two bars** (two screens, or top and bottom):
  their keyboard shortcuts open the first copy's panel.
- **On a 2x-scaled screen a virtual pointer's absolute moves are confined
  to the top-left quarter** (dev/vclick.py): place the pointer with
  `hyprctl dispatch 'hl.dsp.cursor.move({ x = X, y = Y })'` first; relative
  moves work anywhere.

## Working on it

- **Tests:** `tests/run` before every commit (about three minutes, nothing on
  screen, nothing written outside temp folders):
  - `node tests/run.js` (158 tests): every pure `.js` file but `CaptureCache.js`
    and `Registry.js` (`.pragma library`, which node can't load).
  - `tests/scripts.test.sh` (90 checks): `minimize` against a stand-in `hyprctl` that
    logs and answers from fixtures (one that never answers, too), both
    pointer chunks run in Lua against a stand-in Hyprland API (skipped if no
    `lua` is installed), `read-capped` against a pipe, a device, over the
    cap, unreadable and a stalled read (rule 23), static checks over the
    code (every `timeout` has `-k` and wraps its pipeline, every collected
    output is capped, no `FileView` reads), `write-swap` (a save, a file
    changed since its read, missing then made, cut short, a symlink, a
    disk that can't swap, a save landing mid-swap, a read-only file, a
    pipe, a stop before and after the swap, a link re-pointed, a file adopted by a dotfile manager), the compiled shader against a fresh build (where qsb 6.12.1 is installed), and `check-async-icons.py` over
    the QML (rule 22), plus a fixture it must fail.
  - `tests/widget.test.sh` (292 checks): the real `BarWidget.qml` and
    `Service.qml` in a throwaway Quickshell on Qt's offscreen platform,
    `BarWindow.qml` stubbed (layer-shell windows can't exist offscreen) and
    Omarchy's `KeyboardPanel` stubbed (as Quiesce's panel test does).
    It's sealed off the desktop: a private D-Bus that can start nothing
    (`tests/sealed.sh`, `tests/nested-bus.conf`), HOME and the XDG folders
    in a temp folder, no Hyprland connection, and no display
    (`WAYLAND_DISPLAY`, `DISPLAY` and `QT_QPA_PLATFORMTHEME` unset: a gtk3
    platform theme starts GTK even offscreen and would reach the real
    compositor). Its `qs ipc` calls need `--any-display` for that
    (`XDG_RUNTIME_DIR` stays real: the IPC socket is there). The test ends
    by reading the seals back from the running Quickshell
    (`sealed_problems`, and the four variables gone); never give it the
    display or the real bus back to make something pass, and never plant a
    mutation that does (the bus mutation plants a dead address). On the desktop's bus its SystemTray joined the
    session as a second tray host, and Qt reached the real portals.
    Every command Transom could run is a logging stand-in, and the test
    fails if any but a notification ran. It also loads the real
    `widgets/ShowDesktop.qml` on a stand-in bar with fake windows (its
    `toplevels` and `workspaceId` are settable for this), its minimize
    chain a `sleep`. And the real `ui/AppIcon.qml` and `ui/MenuItemRow.qml`
    with icons of its own: theme icons ready in the call that sets them
    (synchronous), files still loading (asynchronous), a tray app's
    `?path=` icon, and both ways to the next candidate. It checks loads,
    not pixels (no window offscreen to grab).
  - **Mutation check:** `node tests/mutate.js` (`--all` adds the widget
    test: about 7 minutes a run, so about a day and a half on one worker, half that on two clones at once) plants each of the 337 entries in
    `tests/mutations.json` on a scratch copy and expects a test to fail.
    It runs the unmutated suite first and stops if that fails, and a
    mutant that doesn't parse (node --check, qmllint's `[syntax]`, bash -n)
    is reported BROKEN, never as caught. `--confirm` runs each kill's suite
    again (a check that doesn't fail twice is FLAKY); a kill that includes
    "no QML errors" is marked, since it may only have stopped a file
    loading. Add an entry for every fix.
  - **Not covered by any test** (checked live, or by reading): the bars
    themselves (`BarWindow.qml`, auto-hide, drag, and the drop's frame
    where `Tasks.qml`, `QuickLaunch.qml` and `Tray.qml` use `DragSettle`:
    the component itself is tested), `Tasks.qml`'s actions,
    `Tray.qml`'s click wiring (its matching and decisions are tested in
    node: `findEntry`, `appView`, `afterClick`), `ShowDesktop.qml` with
    real windows and the real `minimize` chain, `WindowPreview.qml`'s
    privacy check, `BarMenu.qml` but for its
    "Omarchy widgets" row and page (the widget test loads the real menu,
    never shown, and clicks its rows),
    and Service.qml's workspace memory (`workspaceScreens`). Nor the call
    sites of pure functions the node tests check: quick launch's icons
    (`QuickLaunch.qml` → `QuickLaunchModel.icons`), the tray's
    (`Tray.qml` → `IconSource.trayIcon`, the launcher icon by id and
    title), the strip's budget (`Tasks.qml` → `hasLivePreview`); that the
    bars wait for the first read (only that a fresh install gets them);
    and `CappedRead`'s and `CappedWrite`'s backstops and stale exits (a
    helper that stalls past its deadline and the kill). The ghost check's
    filter on every reader and its trigger on window events, the unmark on
    `openwindow` included (no Hyprland
    offscreen; checked by reading and live; `checkWindows` itself is tested
    with given addresses against a stand-in `hyprctl`), and the batching's
    `now` path (the tests save without the wait, but for the burst check and
    the file replaced, edited or missing during the wait). The list changes' call sites (`Tray.qml`, `QuickLaunch.qml`,
    `BarMenu.qml`: the model functions are tested in node, and the service
    path with a pin and a hide shaped like Tray's), the tray menu's cap
    and depth in `Tray.qml` (`shownEntries` is tested; the pattern measured
    offscreen: 200 rows for 50,000 entries added one at a time, 95 ms),
    `read-capped`'s second type check on the descriptor it opened (the swap
    it closes can't be timed in a test), `minimize`'s 4 MB cap on the
    window list, the agent watch's
    re-point once the file is found (the race it closes can't be made to
    happen on demand), that an action's clean-up is queued as one that's
    never dropped (Runner's `keep` is tested on its own), and Runner's
    `Qt.callLater` before the next run (likely equivalent). The clear
    bar's mist window (`BarWindow.qml`: by reading, then the live check) and
    `WallpaperSample`'s backstop and its asking again when a question came
    during a run (by reading). Hosted widgets' summons are tested through `OmarchyBarApi`. The widget test
    does run the real dispatch path (`focusWindow`, `restoreWindow`) through
    a stand-in `hyprctl`.
- **Try a change live:** commit on a branch in the working copy, then
  ```bash
  live=~/.config/omarchy/plugins/io.github.cwilliams5.transom
  git -C "$live" fetch ~/Work/omarchy-transom <branch>
  git -C "$live" checkout --detach FETCH_HEAD
  omarchy restart shell
  ```
  Afterwards `git -C "$live" checkout main` and, once pushed,
  `omarchy plugin update io.github.cwilliams5.transom --yes`.
- **The top-bar widget without clicking:** open its dropdown with
  `omarchy-shell shell toggle io.github.cwilliams5.transom '{}'` (and `hide`
  to close it); hide and show the taskbar with `omarchy-shell transom
  hide|show`. Never script clicks on the top bar: leave clicking the icon
  to a person. Check `QML` syntax first with
  `/usr/lib/qt6/bin/qmllint --bare <file>` (it can't resolve Omarchy's
  imports, so read only its syntax errors). Try icon drawings offscreen
  with `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qml` and `grabToImage`.
- **Log:** `/run/user/$UID/quickshell/by-pid/<pid>/log.log`, pid from
  `pgrep -f 'quickshell -n -p /usr/share/omarchy/shell'`. Grep `transom:`.
- **Is the bar there:**
  `hyprctl layers -j | jq '.. | objects | select(.namespace? == "omarchy-bar")'`
  lists the top bar and this one (`h=26` at the bottom on a default setup).
- **Settings from a script:** `omarchy-shell transom set bar '{"autohide": true}'`
  (null removes a setting). The user's `transom.json` is theirs: note it
  before a test and put it back after.
- **Clicking and dragging from a script:** `dev/vclick.py` (Wayland virtual
  pointer; `--click-here`, `--right`, `--middle`, `--drag DX`).
  `dev/clicklog.py` runs in a test terminal and counts the clicks it gets.
  Before every press, read `hyprctl cursorpos` and abort unless the pointer
  is where you meant and below the top bar: a drifted press once dragged
  widgets off Omarchy's top bar. Hyprland warps the pointer when the taskbar
  focuses a window, so positions go stale after a click.
- **Test windows:** open them on a workspace that's on screen, never a hidden
  one (a window on an unseen workspace never draws, stops answering pings,
  and Hyprland shows a "not responding" dialog). `foot --app-id=<desktop id>
  -T "<title>"` stands in for a real app on the taskbar (icons are looked up
  by app id).
- **Screenshots:** `grim -g "X,Y WxH"` (logical coordinates). Check visual
  features by pixel color, not by eye: "themed" icons once looked right and
  weren't. Nothing personal in anything kept: no email-titled windows, no
  network panel (SSID, IP), no notifications.
- **Don't run `omarchy agent` with no arguments** to check it: it opens an
  agent window. (It's the right command for quick launch's agent item.)
- Comments explain why. Each widget's header comment lists its clicks;
  keep it and the README's tables current with the code.

## Credits

Everything Transom builds on or borrows from. Add each one when it lands.
The README's "Built on" section should be made from this list.

- Omarchy: the platform, and pieces borrowed from it: the minimize protocol
  and script (`minimize` is `omarchy-hyprland-window-minimize` minus its
  check that there's a dock to bring the window back from), the dock's dispatch forms and drag-reorder math,
  the tray's icon-name matching and its list of icons a widget stands in
  for, the popup outside-click grab (PopupCard), and the bar API its widgets
  expect (PluginBarApi) (https://omarchy.org, https://github.com/omacom/omarchy)
- Quickshell: the shell toolkit (layer-shell windows, Hyprland and
  SystemTray services, ScreencopyView for thumbnails) (https://quickshell.org)
- Hyprland: the compositor, its IPC and window rules (https://hyprland.org)
- (The parts copied or adapted from Omarchy keep its MIT notice in
  `NOTICE`, which a marketplace reviewer asks for on reused Omarchy code.)
- Windows' taskbar: the model for the behavior and the wording of the menus
  ("Lock the taskbar", "Automatically hide the taskbar", "Combine taskbar
  buttons", show desktop)

## Distribution

The Omarchy plugin marketplace. Transom is a shell plugin with nothing to
install in Hyprland (the Super+M line is optional and printed in the
README), so `omarchy plugin add <url> --enable` is the whole install. Listed
2026-11-19 after two review rounds (both fixed: rules 3 and 4).

## Releasing

1. CLAUDE.md current (status, rules, platform facts, Credits).
2. `dev/shader-check` passes (the CI runs it too), if `tint.frag` changed:
   `dev/shader-check build` with qsb 6.12.1, never another version.
3. The `ship-update` skill (it points to the go-public skill's
   `updates.md`): review the diff since the verified commit, check the
   whole plugin against what the reviewer blocks today (the omarchy-plugin
   skill's `marketplace.md`: the reviewer doesn't grandfather), version
   bump, tag, GitHub release, then the marketplace's "Plugin verification"
   form with the full SHA. The privacy scan runs last before every push.
   The shader workflow must have run green on the pushed commit before the
   request's target moves to it, with its run linked in the update (the
   reviewer asks for the run itself, #18878).
4. The maintainer approves the release notes and the verification request
   before they're filed.

## Voice and conventions

Plain, practical, Windows terms where they help, no hype, no emoji. Menu
wording follows Windows' where Windows has a name for the thing. Commit
messages say why. "Transom" in sentences; the wordmark only as a logo.
