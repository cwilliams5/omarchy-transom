<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/crossbar/lockup-dark.svg">
    <img alt="Transom" src="branding/crossbar/lockup-light.svg" width="360">
  </picture>
</h1>

**A Windows-style taskbar for [Omarchy](https://omarchy.org):** start button,
quick launch, this workspace's windows, tray, show desktop.

![Transom on Omarchy's Monokai theme, its icons in the theme's text color with the focused window's in color](media/hero-themed-text.png)

A second bar along the bottom of every screen, for people who think in
taskbars. It's as tall as Omarchy's top bar and dresses like it: theme
colors, font, and the clear, glassy or opaque background you picked for the
top bar. Change the theme and it follows. Clear, it reads the wallpaper under
it, much as the top bar does: its text takes whichever theme color stands
out there, and on a wallpaper too busy for either, a soft mist goes behind it.
(A transom is the horizontal bar across a window. This one sits across all
of yours.)

![The bar following nine Omarchy themes, its icons in each theme's accent color](media/themes.gif)

## What you get

- **Workspace aware.** The taskbar shows the windows on the workspace
  you're looking at, so each workspace gets its own taskbar: switch
  workspaces and the buttons switch with you. Prefer the whole screen, or
  every window everywhere? One click in the bar menu ("Windows: this
  workspace / this screen / all"). Windows you minimize stay with the
  workspace they came from.

  ![Switching between a workspace with 3 windows and one with 8](media/workspaces.gif)

- **Taskbar buttons for those windows,** in the order you drag them into.
  - Click to focus, middle-click to close, scroll to step through windows.
  - Windows minimized with Super+M stay on their workspace's taskbar,
    dimmed, until you click them back (from a screen without a bar, on the
    bars there are: a minimized window always has a button somewhere).
  - Right-click for New window, Pin to quick launch, Minimize, Move to
    workspace, Float/Tile, and Close.
  - Optional: *combine buttons* (never, when full, always) and live *window
    thumbnails*.

  ![Combined buttons with live thumbnails](media/combined-thumbnails.png)

- **A start button and quick launch.** Omarchy's own menu button, plus your
  apps. A click always opens a *new* window on this workspace. Right-click
  shows the app's own actions (Chrome's New Incognito Window). Pin apps
  from any window's button.

  ![Quick launch's menu](media/quicklaunch-menu.png)

- **A system tray that behaves like Windows'.** Click an icon and the app's
  window comes forward, or the app starts, even for apps that ignore tray
  clicks. Overflow "^", pinned and hidden icons, the apps' own menus, drag
  to reorder.
- **Omarchy's own widgets, unchanged:** network, Bluetooth, battery,
  Tailscale and most others (not Media or Indicators), with their real
  panels. Drag them anywhere along the bar.
- **Show desktop** in the corner, Windows-style.
- **A right-click bar menu** for everything that matters, so you rarely need
  the settings file: lock the taskbar, auto-hide, icon style, combine,
  thumbnails, widgets on/off.

  <img src="media/bar-menu.png" alt="The bar menu" width="320">

- **Icons in the theme's color, if you like.** Tray and quick launch icons
  (and, if you want, the window buttons, all but the focused one) drawn in
  the theme's accent color, or in gray, or in the text color to match
  Omarchy's own widgets.

  ![Icons in color, gray, the theme's text color, and its accent](media/icon-styles.png)

- **An optional icon on Omarchy's top bar** to show or hide the taskbar
  (middle-click it) and reach its main settings. See "Top-bar widget".

  <img src="media/top-bar-dropdown.png" alt="The top-bar icon's dropdown: Show the taskbar, then the bar, tray, quick launch, taskbar button and icon settings" width="480">
- **And:** auto-hide that gives windows the space back, emoji-free window
  titles, one bar per screen (or just the primary), and every option in one
  JSON file.

## Install

Transom is an Omarchy shell plugin (a service with its own bar, and an
optional widget for the top bar).

```bash
omarchy plugin add https://github.com/cwilliams5/omarchy-transom.git --enable
```

It's also listed in the Omarchy plugin marketplace:
[omarchyplugins.com](https://omarchyplugins.com/plugin.html?id=io.github.cwilliams5.transom).

`--enable` also puts Transom's icon on Omarchy's top bar (it asks where).
To get rid of it, switch it off rather than removing it: see "Top-bar
widget".

**Updating:** `omarchy plugin update io.github.cwilliams5.transom`, then
`omarchy restart shell`. Until the shell restarts, the version you had keeps
running beside the new one's files.

Then, optionally:

- **Put Omarchy's widgets on it:** right-click the bar, "Omarchy widgets",
  tick the ones you want. Omarchy 4.6 only runs a widget while its own bar
  has it, so ticking one also puts it in the top bar's drawer (hidden until
  you hover the tray). One that's on show up there can be dragged into the
  drawer.
- **Add a start button:** tick "Omarchy menu" on the same page.
- **Turn off Omarchy's dock**, which the taskbar replaces:
  `omarchy plugin disable omarchy.dock`. Omarchy's Super+M (and a title
  bar's minimize button) keep minimizing to the taskbar. Leave the dock's
  own visibility setting alone: `omarchy dock visibility off` also turns
  Omarchy's minimize off and brings every minimized window back.
- **On Omarchy 4.5, make Super+M minimize on every workspace** (4.5's own
  minimized on floating workspaces only), in your Hyprland config:

  ```lua
  o.rebind("SUPER + M", "Minimize window to the taskbar",
    os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.cwilliams5.transom/minimize")
  ```

The out-of-the-box bar is deliberately plain: the taskbar buttons in the
middle; the tray and show desktop on the right. Everything else is opt-in.

**Tested with** Omarchy 4.6.1, Hyprland 0.57.2 and Quickshell 0.3.2, on one
2x-scaled laptop screen (and on Omarchy 4.5.0-3 with Hyprland 0.56.2, there
and on a virtual second monitor).

**Dependencies:** none beyond Omarchy. Everything Transom runs ships with
it: Hyprland (`hyprctl`), `jq`, `timeout`, `notify-send`,
`uwsm-app`, `gtk-launch`, `xdg-terminal-exec` and Omarchy's own commands. Only for development:
Python 3 for the test tools in `dev/`, and Qt's shader compiler
(`qt6-shadertools`) to rebuild the icon tint shader.

**What it changes:** its own settings file,
`~/.config/omarchy/transom.json`, and, only on two clicks in its bar menu,
Omarchy's top-bar layout (`bar.layout` in `~/.config/omarchy/shell.json`),
always through Omarchy's own commands, which write that file themselves:
"Top-bar icon" puts Transom's widget back on the top bar, and ticking one
of Omarchy's widgets puts it in the top bar's drawer, marked as placed by
Transom (unticking takes out only a marked one). It never writes
`shell.json` or anything else of Omarchy's itself. Beside `transom.json`,
each save keeps the version it replaced as a hidden
`.transom.json.kept-*` file that Transom never deletes (how to remove them:
"Settings: where they live"); while it saves, a hidden temporary file sits
there for a moment; a `transom.json.conflict-*` copy appears only in the
rare case described in the same section. The rest, like moving other widgets or
turning off the dock, is up to you.

## Uninstall

```bash
omarchy plugin remove io.github.cwilliams5.transom
```

First, if you ticked any of Omarchy's widgets on the bar menu's "Omarchy
widgets" page, untick them there: that takes the ones Transom put in the
top bar's drawer out again. (Any left over afterwards stay in the drawer,
working as Omarchy's own: drag them out, or delete their entries from
`bar.layout.tray` in `~/.config/omarchy/shell.json`.)

Then, if you want everything back as it was:

- Delete your settings: `rm ~/.config/omarchy/transom.json`, and the old
  versions kept beside it: `rm -f ~/.config/omarchy/.transom.json.kept-*
  ~/.config/omarchy/transom.json.conflict-*` (see "Settings: where they
  live").
- If `~/.config/omarchy/shell.json` still lists `io.github.cwilliams5.transom`
  under `plugins` (installs from before the top-bar widget can keep it),
  delete that entry. Left there it does nothing.
- Remove the Super+M line from your Hyprland config, if you added it
  (Omarchy's own Super+M comes back).
- Put Omarchy's widgets back on the top bar (drag them out of its drawer, or
  add them to `bar.layout` in `~/.config/omarchy/shell.json`), and turn the dock back
  on if you turned it off: `omarchy plugin enable omarchy.dock`.

## Known limits

- **Hyprland 0.56.2 stacking bug:** a floating window can stay drawn over a
  focused *maximized* window. The bar works around it when it brings a
  maximized window forward (`maximizedRaiseWorkaround`, on by default).
- **Single-window apps** (Spotify, Steam, Notion) just come forward from
  quick launch; there's no second window to open.
- **The start button's menu** opens in the middle of the screen, as
  Omarchy's menu always does.
- **Omarchy widgets on two bars** (two screens, or top and bottom): their
  keyboard shortcuts open the first copy's panel. On Omarchy 4.6 every one
  here also sits in the top bar, at least in its drawer.
- **Omarchy's bar at the bottom:** Transom always takes the bottom edge, so
  with Omarchy's "Bottom Bar" setting the two bars stack there, and with
  auto-hide on, Transom covers Omarchy's bar while it's up.
- **Each click on the bar empties `hyprctl configerrors`.** The bar's actions
  run as one Lua chunk inside Hyprland (that's how the pointer stays put),
  and any Lua chunk clears Hyprland's list of config errors. The red error
  bar Hyprland draws at load stays on screen; a script that reads the list
  after a reload may find it empty once you've clicked the bar.
- **Tray icons come from your icon theme:** the tray protocol lets an app
  give its icon as a file (a name with a folder, or a path), which would
  let any app point the shell at any file you can read. Since 0.3.0 Transom
  never reads one: such an icon shows as the theme icon of that name, or
  else the app's own app icon (from its launcher). So an app that draws its
  status into a file (some `tray-icon` apps, like Superwhisper) shows its
  app icon on Transom's tray, not its status. Pictures an app sends
  directly (Chrome's) show as they are, as do apps' menu icons by theme
  name.
- **Hidden minimized windows:** with the taskbar setting `minimized:
  "hidden"`, or the taskbar buttons switched off, a minimized window has
  no button; a click on the active window (or Super+M) minimizes it out of
  sight. Show desktop still brings back what it minimized.
- English only, for now.

---

The rest of this page is the reference: every setting, how each part works,
and notes for changing it.

## Settings: where they live, how to change them

**`~/.config/omarchy/transom.json`** says which widgets sit in which
section, and each widget's settings. Until it exists, the release layout
(`src/Defaults.js`) is used. Three ways to change it, all applied live:

- **Right-click empty bar space** for the bar menu (below).
- **Right-click a tray icon** for Pin/Unpin and Hide.
- **Edit the file** (the bar menu's "Transom settings…" opens it), or from a
  terminal: `omarchy-shell transom set <widget> '<json>'`, for example
  `omarchy-shell transom set tray '{"maxIcons": 3}'`. `null` removes a
  setting.

Each entry is `{ "id": "<widget>", "enabled": false?, …settings }`. The
`"bar"` object at the top holds bar-wide options:

| Option | Default | What |
|---|---|---|
| `visible` | `true` | Show the taskbar. `false` hides it on every screen and gives windows the space back, but only while Transom's top-bar icon is on the bar (its switch is the way back). See "Top-bar widget". |
| `topBarIcon` | `true` | Show the top-bar widget's icon. `false` leaves the widget on the bar taking no room, so Transom keeps running. Never together with a hidden taskbar: hiding the icon shows the taskbar. |
| `locked` | `false` | "Lock the taskbar": nothing on the bar can be dragged (widgets, tray icons, window buttons). |
| `pointerToWindow` | `false` | Whether the bar's clicks move the pointer to the window they bring forward (Hyprland's habit). Off, as on Windows: the pointer stays on the bar. Only the bar's own clicks: your Hyprland settings (`cursor:no_warps`, `cursor:warp_on_change_workspace`) are switched for that one action and put back. Keyboard focus goes to the window as before, but on workspaces where focus follows the mouse (Omarchy's tiled ones), moving the pointer up from the bar focuses whatever window it crosses: turn this on if you'd rather the pointer landed in the window. |
| `iconStyle` | `"color"` | App icons (the tray and quick launch): `"color"` as they are, `"mono"` in grays, `"themed"` in shades of a theme color (`iconTint`), so they change with the theme. See "Icon styles". |
| `windowIconStyle` | `"color"` | Window icons (the taskbar buttons), the same three styles. The focused window's button keeps its color unless `iconStyleOn.activeWindow`. |
| `iconTint` | `"accent"` | The color `"themed"` uses: the theme's `"accent"` (changes most visibly from theme to theme) or its bar `"text"` color (matches Omarchy's widget glyphs exactly) |
| `iconStyleOn` | `{ "tray": true, "quickLaunch": true, "inactiveWindows": false, "activeWindow": false }` | `false` keeps the tray or quick launch in color on its own; `activeWindow: true` restyles the focused window's button too. `inactiveWindows` is the 0.1.0 way to style window buttons (see "Icon styles"). |
| `autohide` | `false` | Windows' "Automatically hide the taskbar". See "Auto-hide". |
| `hideWithTopBar` | `true` | Hide the taskbar while Omarchy's top bar is toggled off. `false` keeps it up then, for using Transom as your only bar. |
| `autohideDelay` | `600` | ms after the pointer leaves before it hides (0-10000) |
| `reveal` | `"instant"` | How it comes and goes: `"instant"` or `"slide"` (a 150ms slide) |
| `screens` | `"all"` | Which screens get a bar: `"all"`, `"primary"` (Hyprland's first monitor), or monitor names like `["eDP-1", "DP-2"]` (`hyprctl monitors` lists them). Names that match nothing connected fall back to all. |
| `iconStyleExceptions` | `[]` | Names whose icons stay in color, e.g. `["spotify"]` (any part of the app id or name, any case) |
| `maximizedRaiseWorkaround` | `true` | Works around a Hyprland 0.56.2 bug when bringing a maximized window forward (see "Maximized windows and stacking"). Temporary: turn off and remove once Hyprland fixes it. |

`"enabled": false` keeps a widget's settings but takes it off the bar. Leave a
setting out to get its default. A bad value is ignored, and the shell log says
why (the diagnostics commands list them too).

The file is outside the plugin folder on purpose. Omarchy reloads the whole
plugin whenever anything in its folder changes, and an update of the plugin
shouldn't touch anyone's settings.

## Bar menu

Right-click any empty part of the bar, including the sides of the taskbar:

| Row | Does |
|---|---|
| Lock the taskbar ✓ | The bar option `locked`: no dragging anything |
| Show on all displays ✓ | The bar option `screens`: all, or the primary only (shown with more than one screen) |
| Move the pointer to the window ✓ | The bar option `pointerToWindow` |
| Automatically hide the taskbar ✓ | The bar option `autohide` |
| Hide with the top bar ✓ | The bar option `hideWithTopBar`: unticked, the taskbar stays up while Omarchy's top bar is toggled off |
| Top-bar icon ✓ | The bar option `topBarIcon`: brings a hidden icon back, and puts the widget back on Omarchy's bar if it was dragged off |
| Icons: … | Cycles `iconStyle` (the tray and quick launch): color → gray → theme color |
| Window icons: … | Cycles `windowIconStyle` (the taskbar buttons) the same way |
| Taskbar buttons ✓ | Show or hide the window buttons (`tasks`) |
| ⤷ Centered, Icons only | Its `align` and `labels` |
| ⤷ Click the active window to minimize | Its `activeClick` |
| ⤷ Combine: … | Cycles `combine`: never → when full → always |
| ⤷ Window thumbnails | Its `thumbnails` |
| ⤷ Plain titles (no emoji) | Its `titleSymbols` |
| ⤷ Windows: … | Cycles `windows`: this workspace → this screen → all |
| Quick launch ✓ | Show or hide quick launch (the first time, it starts with your browser and terminal) |
| System tray ✓ | Show or hide the tray |
| ⤷ Overflow "^" | Its `overflow` |
| ⤷ Windows-style left click | Its `replaceLeftClick` |
| ⤷ Show hidden: *name* | One per hidden icon; brings it back |
| Show desktop ✓ | Show or hide the show-desktop button |
| Omarchy widgets › | A page listing Omarchy's own bar widgets: ✓ puts it on this bar (and, on Omarchy 4.6, in the top bar's drawer if it isn't up there). Each row says where the top bar has it; see "Omarchy's own widgets". "· 2 blank" on this row counts the ones on this bar that Omarchy isn't running: the page fixes each with a click. |
| Task manager | Omarchy's Activity (btop), as Super+Shift+T |
| Transom settings… | Opens `transom.json` in the editor |

Toggles keep the menu open, except "Show on all displays" (it can remove
the bar the menu is on); the last two rows close it.

While `transom.json` has a problem (invalid JSON, a section that isn't a
list, an entry without an `id`, a file that's there but can't be read,
isn't a regular file, isn't UTF-8 text, or is over 1 MB), a first row says so and opens
the file: nothing is saved over a file Transom couldn't fully read, so
your edits are safe. A notification says what's wrong, once. A file that
was only slow to read (a busy login) is read again a few seconds later
before it counts as a problem, and so is the read a change is saved on: a
change that still can't be saved is said until a save works.

A save never overwrites a change another program made: an editor, or a
dotfile manager writing the file at the same moment. The new file is
written beside the old one and reaches the disk first, then the two swap
places in one step (Linux's atomic exchange), and Transom checks that what
it replaced is the very file it read, holding what it read (a link
re-pointed meanwhile, or the file replaced by a copy, counts as a change
even with the same bytes). If another program saved in between, its
version goes back, and Transom applies your change on top of it. On a disk
that can't swap files that way, nothing is written, and the menus say so;
a read-only `transom.json` isn't written either. Should two other programs
both save during that same instant, the version that would be lost is kept
beside the file (beside its target, if `transom.json` is a link) as
`transom.json.conflict-<time>-<random>`, and a notification says so. A
change made while another program had a different file there (a link
re-pointed, the file replaced) isn't applied to that file: the menus say
so, the bar shows the file that's there, and your next click changes it.
`transom.json` is kept private to your account (0600), as Omarchy's own
`shell.json` is: it lists your apps. Each save makes it so (and the
version it keeps beside the file), and so does Transom's first read of it
after it starts (a file an older Transom left readable). A save never writes more than 256 KB (a change that would says
so); a bigger file an older version wrote is still read, up to 1 MB.

Changes are saved about two seconds after your last one, so a burst of
clicks (stepping through the clock's formats, say) is one save; the bar
shows each change at once. A change made in those two seconds is lost if
the shell restarts, or a plugin update reloads Transom, before it's saved.

**Old versions are kept, never deleted.** Each save keeps the version it
replaced beside the file, as a hidden `.transom.json.kept-<date>-<time>-<random>`
(about 2 KB each): an editor that still had the old file open when Transom
saved keeps its edit there instead of losing it. Transom never removes
them; remove them yourself whenever you like:

```bash
rm -f ~/.config/omarchy/.transom.json.kept-* ~/.config/omarchy/transom.json.conflict-*
```

A hidden `.transom.json.` file with six random letters after it is a save's
temporary file: it's left behind only if a save was killed mid-write (the
disk stalled for seconds), and it can go too.

(If `transom.json` is a link, they're beside the file it leads to: in a
dotfiles repo, add `.transom.json.kept-*` and `transom.json.conflict-*` to
its ignore file.)

## Top-bar widget (optional)

Transom's icon on Omarchy's top bar: the Transom window, with the taskbar
as its bottom rail (left out while the taskbar is hidden).

| Click | Does |
|---|---|
| Left or right | A dropdown with nearly everything the bar menu has. **Show the taskbar** across the top, then two columns. On the left, Bar: auto-hide, hide with the top bar, lock, move the pointer to the window, all displays (with more than one screen), and **Top-bar icon** (this icon); System tray (on/off): overflow, how many icons before "^" (a slider), Windows-style left click; Quick launch (on/off). On the right, Taskbar buttons (on/off): icons only, click the active window to minimize, combine, thumbnails, plain titles, which windows; Icons: the style for the tray and quick launch, for window buttons, whether the focused window stays in color, and which theme color. Buttons open the bar menu (for Omarchy's widgets and hidden tray icons) and the settings file. A section switched off hides its rows. Keyboard: j/k or the arrows, h/l on the slider, Enter. |
| Middle | Show or hide the taskbar |

**Hiding the taskbar** (the bar option `visible`) takes it off every
screen, and windows get the space back. It only works while the icon is on
the top bar, since its switch is how you get the taskbar back: take the
widget off the bar, or hide its icon, and the taskbar comes back by itself.
Nothing is written then: when the widget is back, the taskbar is hidden
again as you left it. If the widget
doesn't show up within 10 seconds of the shell starting, the taskbar shows
anyway. From a terminal or a key binding:
`omarchy-shell transom show`, `hide` or `toggle` (and `omarchy-shell
transom widget` says what Transom knows about its widget). For example, in your
Hyprland config (pick any free keys):

```lua
o.bind("SUPER + ALT + T", "Show or hide the taskbar", "omarchy-shell transom toggle")
```

**Don't want the icon? Switch it off rather than removing it:** the
dropdown's **Top-bar icon** switch (the bar option `topBarIcon`). The
widget then takes no room on the top bar and Transom keeps running; the
bottom bar's right-click menu has **Top-bar icon** to bring it back. That
row also puts the widget back on Omarchy's bar if it was dragged off
(through Omarchy's own command, and only on that click; the other change
to Omarchy's bar Transom ever asks for is a widget in or out of its drawer,
see "Omarchy's own widgets"). That only helps an install
listed in `shell.json`'s `plugins`: on an `--enable` install, dragging the
widget off turns Transom off, bar and all (below).

Why not remove it: Omarchy runs a plugin that has a top-bar widget only
while that widget is on a bar, unless the plugin is also in the `plugins`
list of `~/.config/omarchy/shell.json`. `omarchy plugin add --enable` puts
it on the bar and not in that list, so removing the widget turns Transom
off, taskbar and all. The dropdown says so under the switch when that's
the case on your computer. (Installs from before Transom had a widget are
in the list; for those, removing it changes nothing.)

**Omarchy's plugin list** (`omarchy plugin list`, and plugin managers built
on it) calls a plugin with a widget enabled only while the widget is on the
bar, so it can call Transom disabled while the taskbar runs. Its
enable/disable then puts the icon on the bar or takes it off.

## Taskbar buttons (`tasks`)

Every window Hyprland has gets a button, and only those: after windows open
or close, Transom checks Hyprland's own window list once, so a window that
closed a moment after it opened doesn't keep a button once Hyprland has
answered (Quickshell, the shell toolkit, can keep such a window in its own
list for good). If Hyprland doesn't answer, the button stays until the next
window opens or closes.

One button per window on the screen's current workspace, in the order they
opened, plus the windows **minimized from** that workspace (dimmed). A window
minimized on workspace 1 shows on workspace 1's taskbar only.

| Action | Result |
|---|---|
| Left click | Focus the window, or bring a minimized one back. Clicking the window that's already active minimizes it, as on Windows (`activeClick`), focus going back to the window before it. |
| Middle click | Close it (asked, as its own close button does: an app with unsaved work asks first) |
| Right click | Menu: New window, Pin to quick launch, Minimize/Restore, Move to workspace 1–5, Float/Tile, Close |
| Scroll | Step to the next or previous window (minimized ones are skipped) |
| Drag | Reorder. The order lasts until the shell restarts; new windows go last. |
| Hover | Full title in a tooltip, when it's cut off or hidden |
| Super+M | Minimize the active window, on any workspace (with the Super+M line from Install, which runs `./minimize`) |

A window tagged `skip-taskbar` gets no button unless it's minimized (so it
can still be brought back). Hyprland has no "skip taskbar" flag of its own;
Legato tags its picture-in-picture video window this way while it's set to
Always on top, and a rule of your own can tag any app, in your Hyprland
config:

```lua
o.window("^my-overlay-app$", { tag = "+skip-taskbar" })
```

Buttons are about 180px with icon and title. They shrink evenly when they
don't all fit, then go icon-only. Titles are cut off with "…" and never
scroll. The row is centered on the screen. Windows asking for attention get
a steady tint, never a flash. Thumbnail previews are off unless you turn
them on (`thumbnails`).
The bar hides under a real fullscreen window, and while Omarchy's top bar
is toggled off unless `hideWithTopBar` is off (Transom as your only bar).

### Tasks settings

On the `tasks` entry. The spec is `SETTINGS` in `TasksModel.js`, checked
by `Settings.js`.

| Setting | Default | Options |
|---|---|---|
| `align` | `"center"` | `"center"` (on the screen, like Windows 11), `"left"` (like Windows 10) |
| `labels` | `"title"` | `"title"` (icon + title), `"icon"` (always icon-only) |
| `buttonWidth` | `180` | Button width in px before shrinking to fit (40–600) |
| `minTextWidth` | `90` | Narrower than this, buttons go icon-only (0–600) |
| `windows` | `"workspace"` | `"workspace"`: this workspace's windows plus those minimized from it. `"monitor"`: every workspace on this screen. `"all"`: every window. |
| `minimized` | `"dimmed"` | `"dimmed"`, `"normal"`, `"hidden"` |
| `activeClick` | `"minimize"` | Clicking the active window: `"minimize"` (as on Windows) or `"nothing"`. A window that became active less than a second before the pointer reached the bar isn't minimized by that click: with focus following the mouse (Omarchy's tiled workspaces), the pointer focuses the window it passes on its way down. The next click does. Transom 0.1.0 wrote `"nothing"` into the settings of anyone who changed a setting: tick the row in the bar menu to switch it on. |
| `middleClick` | `"close"` | `"close"`, `"nothing"` |
| `tooltip` | `true` | Full title on hover, when it's cut off or hidden |
| `tooltipDelay` | `600` | ms of hovering before the tooltip shows (0–5000) |
| `scroll` | `true` | Scroll over the taskbar to step through windows |
| `reorder` | `true` | Drag buttons to reorder |
| `urgentTint` | `true` | Steady tint on windows asking for attention |
| `workspaces` | `5` | Workspaces in the menu's "Move to" (1–10) |
| `combine` | `"never"` | Windows' "combine taskbar buttons": `"never"` (one button per window), `"full"` (one per app once the windows' own buttons would be squeezed to icons), `"always"` (one per app, icons only, as on Windows 11). See "Combined buttons". |
| `thumbnails` | `false` | Hovering a window's button shows a live picture of the window instead of the title tooltip; a combined button's list becomes a strip of them. See "Thumbnails". |
| `titleSymbols` | `"keep"` | `"strip"` drops emoji and symbols from titles: "✳ Claude Code" shows as "Claude Code". It also stops animated titles (Claude Code's spinner) from moving. Letters, digits, punctuation and arrows stay. |

Example: left-aligned, icon-only, every window on the screen:

```json
{ "id": "tasks", "align": "left", "labels": "icon", "windows": "monitor" }
```

### Combined buttons

With `combine` on, an app's windows share one button: the app's icon with a
small window count, and its name as the label unless combining "always"
(icons only). The button sits where the app's first window would be.

| Do | What happens |
|---|---|
| Left click | A list of its windows: the active one ticked, minimized ones dimmed. Pick one to bring it forward (or back). |
| Middle click | A new window of the app |
| Right click | New window, Pin to quick launch, Close all windows |
| Drag | Moves the app's windows together |

An app with one window keeps a plain window button (with "always" it's
icon-only). Apps are told apart by desktop entry: every Chrome window is one
app, but each web app is its own, as on the taskbar anyway. Coding-agent
windows group as the agent.

### Thumbnails

Off by default: plenty of people turn them off on Windows too (visual noise). With
`thumbnails` on, hovering a window's button for `tooltipDelay` ms shows its
title and a live picture of the window, and a combined button's click shows
a strip of them, Windows-style: click one to bring it forward. Minimized
windows still have a picture (Hyprland keeps their last frame); a window that
gives none shows "No preview". Windows hidden from screen capture on purpose
(Omarchy marks password managers like Bitwarden and 1Password
`no_screen_share`) are never captured: their thumbnail is the app's icon and
"Hidden from screen capture". If Hyprland gives no clear answer about a
window, it isn't captured either ("No preview"). Pictures are captured only
while a thumbnail is on its way or shown (Quickshell's `ScreencopyView`,
`ui/WindowPreview.qml`).

## Quick launch (`quicklaunch`)

App buttons, Windows-style, by default left of the taskbar buttons. A click
always opens a **new window** of the app on the current workspace: the app's
own "New window" action when its desktop entry has one (Chrome, Firefox, VS
Code...), otherwise the app is started again. Apps that only ever have one
window (Spotify, Steam, Notion) just come forward.

| Do | What happens |
|---|---|
| Left or middle click | A new window |
| Right click | A menu: the app (a new window), the app's own actions (e.g. Chrome's "New Incognito Window"), Remove from quick launch |
| Drag | Reorder (`reorder`, off while the taskbar is locked) |
| Hover | The app's name |

**Pin to quick launch:** right-click any window's taskbar button. It adds the
app (and puts quick launch on the bar if it isn't there); "Unpin from quick
launch" takes it off.

### Quick launch settings

| Setting | Default | What |
|---|---|---|
| `apps` | `[]` | The buttons, in order (below) |
| `iconSize` | `16` | Icon size in px (8-32). 14 matches a tray set to 14. |
| `tooltip` | `true` | The app's name on hover |
| `tooltipDelay` | `600` | ms before it shows |
| `reorder` | `true` | Drag to reorder |

Each element of `apps` is one of:

- **An app:** its desktop entry id, e.g. `"google-chrome"`,
  `"org.gnome.Nautilus"`, `"code"` (case and `.desktop` don't matter much;
  a close name like `"chrome"` is looked up too).
- **Omarchy's launchers:** `"terminal"` (your default terminal, as
  Super+Enter: in the folder of the terminal you're in, else your home
  folder), `"browser"` (your default browser),
  `"agent"` (your default coding agent, as `omarchy agent`, with its logo).
- **An app with its own name or icon:** `{ "app": "google-chrome", "name": "Chrome", "icon": "web-browser" }`.
  `icon` is a theme icon name, as is the `app` name when it's used as an
  icon: never a path or a URL, so a settings file never points the shell
  at a file.

Quick launch runs apps only. A command, or an app with arguments, can't be
a button (Transom 0.2 took `"command"` and `"args"`): a settings file is
often synced between computers, and a command in it would run on another
one without asking. Such an element is left in your file, gets no button,
and one notification at start-up says how many. To launch a command, make a launcher for
it, and pin that: Omarchy's menu, Install, then **TUI** (a terminal app,
like `btop`) or **Web App**. It appears in the app launcher, and you pin
it here by its name, or with the taskbar button's "Pin to quick launch".

For example: `{ "id": "quicklaunch", "apps": ["google-chrome", "terminal", "agent"] }`.

## System tray

The icons apps show while running in the background, like Steam, Discord,
Notion, or Chrome with "continue running background apps" on. Apps publish
them over StatusNotifierItem, Linux's notification area, which Quickshell's
`SystemTray` reads. It's the same list Omarchy's top-bar tray shows; only one
of the two should be on screen: take `omarchy.tray` off the top bar
(`omarchy plugin disable omarchy.tray`; `enable` brings it back).

| Action | Result |
|---|---|
| Left click | The app's own action first. If nothing happens, Windows-style: bring its window forward (restoring it if minimized), else start it from its launcher (a running single-instance app then shows its window), else open its menu. See below. |
| Middle click | The app's secondary action |
| Right click | The app's menu, drawn in the theme's style, with submenus opening in place behind a back row. Below it: **Pin to bar** / **Unpin from bar**, and **Hide this icon**. Icons without a menu get just those two. |
| Drag | Reorder the icons on the bar (saved as `order`). It doesn't pin them. Apps that aren't running keep their place in the order. Icons in the flyout don't drag. |
| Scroll | Passed to the app (some use it) |
| "^" | Flyout with the icons that didn't fit |

**Left click, in detail.** Each app decides what a click on its icon does.
Some do something real: Discord toggles its window, Flameshot takes a
screenshot, a network applet pops up. Others do nothing at all: Chrome and
Notion take the click and ignore it. Steam's AppIndicator icon is only a
menu. So:

1. The click goes to the app. An icon that says it's only a menu
   (`ItemIsMenu`) opens its menu instead, which is the app's own answer.
2. `replaceLeftClickWaitMs` (300) later, the tray looks again. If any of the
   app's windows appeared, disappeared or took focus, the app handled it,
   and that's that. (So Discord's click-to-hide still works.)
3. Otherwise it steps in: bring the app's window forward; if it has none,
   start it from its launcher; if there's no launcher, open its menu.

`replaceLeftClick: false` turns steps 2 and 3 off everywhere. `nativeClick`
turns them off for the listed apps, for one whose own click does something
invisible (toggling a VPN, say), where stepping in would be a second action.

The tray can't tell which app owns an icon (tray icons carry no process id),
so it goes by the app's launcher: an icon's names (its name, tooltip, title)
find its desktop entry by id, window class, display name or the last part of
its id ("Google Chrome" finds `google-chrome`, "Claude" finds
`com.anthropic.Claude`), and the entry names the app's window class. The
window a click brings forward is the app's most recently used one with that
class, never a Chromium web app's (Chrome and its web apps share a class
prefix, but each web app is its own app with its own taskbar button). With
only web apps open, Chrome counts as having no window, so the click starts
it. An icon with no matching launcher goes by its own names as window
classes; with none of those either, the click is the app's own, and the menu
if nothing happened. `omarchy-shell transom tray` shows each icon's launcher
and the window classes a click looks for. Everything is read from the
shell's own window list at the moment of the click, so the app's click is
never delayed and no answer can come late.

Icons an Omarchy widget already shows are left out automatically, as on the
top bar. Superwhisper's icon is left out while its widget is on either bar.

### Tray settings

| Setting | Default | Options |
|---|---|---|
| `overflow` | `true` | `false` shows every icon on the bar |
| `maxIcons` | `6` | Icons on the bar before the rest go behind "^" (0–50). Pinned icons don't count against it. |
| `pinned` | `[]` | Names never put in the overflow, even past `maxIcons`. Set from the icon's menu. |
| `reorder` | `true` | Drag icons on the bar to reorder them. |
| `order` | `[]` | Names in the order the icons sit, set by dragging. Icons it doesn't name yet follow: pinned ones, then the rest in the order they appeared. The unpinned icons last in the order overflow first. |
| `hidden` | `[]` | Names never shown |
| `tooltip` | `true` | The app's name on hover |
| `tooltipDelay` | `600` | ms of hovering before it shows (0–5000) |
| `iconSize` | `16` | Tray icon size in px (8–32). Omarchy's own tray and widget glyphs are 12. Every icon sits on the same 27px grid either way. |
| `replaceLeftClick` | `true` | Step in when an app ignores a left click (see above) |
| `replaceLeftClickWaitMs` | `300` | ms the app gets before the tray steps in (0–5000) |
| `nativeClick` | `[]` | Names whose left click only ever goes to the app |
| `restoreTo` | `"origin"` | Where a click brings back an app's minimized window: `"origin"`, the workspace it was minimized from (the screen switches there), or `"current"`, this one |

**Names** match any part of an icon's id, title or tooltip, ignoring case,
so `"steam"` matches Steam's icon. Apps name their icons loosely: Notion's id
went from `Notion_status_icon_6` to `_7` between launches, so the short name
is what sticks. To see every icon with its name and where it goes:

```bash
omarchy-shell transom tray
```

Example: Steam and Discord always visible, at most 3 icons, Chrome's hidden:

```json
{ "id": "tray", "maxIcons": 3, "pinned": ["steam", "discord"], "hidden": ["chrome"] }
```

## Show desktop

A thin button in the bar's corner, as on Windows: a click minimizes every
window on the workspace; the next click brings those back, and the one that
was active last gets focus. If anything was opened or brought back in
between, the click minimizes everything again. A quick double-click shows
the desktop and comes back: a second click while the windows are still
going down waits for them, then brings them back. The minimized windows are
ordinary ones: they're on the taskbar, dimmed. Entry
`{ "id": "showdesktop" }`; settings `width` (px, default 10) and `tooltip`.
It's last in the right section, flush with the corner.

## Start button

Omarchy's own menu button (`omarchy.menu`, the Omarchy logo) makes a
Windows-style start button: put `{ "id": "omarchy.menu" }` first in the left
section, or tick "Omarchy menu" on the bar menu's "Omarchy widgets" page (it
lands on the right; drag it to the left). On Omarchy 4.6 it also needs a
place on the top bar: the drawer will do, and ticking it puts it there.

- **Left click:** Omarchy's menu (Apps, Learn, Appearance...), the same one
  as Super+Alt+Space. It opens in the middle of the screen, as Omarchy's menu
  always does; it has no option to open from a corner.
- **Right click:** a new terminal (Omarchy's choice for this button).

## Several screens

Every screen gets its own bar (or just some: the `screens` option), each with
the same layout. Each screen's taskbar buttons show that screen's workspace
(`windows`: "this workspace" or "this screen"; "all" shows everything
everywhere), show desktop and the tray's restore act on that screen's
workspace, and menus and Omarchy's panels open on the screen that was
clicked.

A screen without a bar (`screens` set to `"primary"` or a list, or "Show on
all displays" off) has its windows shown on the bars there are, as Windows
does with the taskbar on the main display only: the workspace it's showing
("this workspace"), or all its workspaces ("this screen"). A window
minimized there keeps its button too, even after Hyprland drops the empty
workspace.

Tested 2026-11-18 with a virtual second monitor
(`hyprctl output create headless`): a second bar, a window on it shown only
on its taskbar, the bar menu and the battery panel opening there, and
`screens` all/primary/by name. Omarchy's panels for a widget on both bars
log "handler was registered but will not be used" once: the first copy owns
the panel's command, as with the top bar.

## Auto-hide

With `autohide` on, the bar hides and gives its space back: tiled and
maximized windows reach the bottom edge. Push the pointer to the bottom
edge and it comes up *over* the windows, without resizing them. It goes
again `autohideDelay` ms after the pointer leaves. It never hides while
one of its menus or panels is open (the bar menu, a tray menu, the network
panel...) or while something is being dragged.

How: the bar's window stays mapped, but reserves no space
(`ExclusionMode.Ignore`). Hidden, its content sits below the screen edge and
only a 2px strip along the edge takes input (the window's input mask), so
clicks everywhere else reach the windows. Each widget tells the bar whether
one of its popups is open (`popupVisible`, read through `Service.popupOpen`).

## Icon styles

Two sets of icons, each with its own style, from the bar menu ("Icons" and
"Window icons") or the top-bar widget's dropdown:

- **App icons** (the tray and quick launch): the bar option `iconStyle`.
- **Window icons** (the taskbar buttons): the bar option `windowIconStyle`.
  The focused window's button keeps its color so it stands out, unless
  `iconStyleOn.activeWindow` is on ("Focused window in color" in the
  dropdown).

Each is `"color"` (as they are), `"mono"` or `"themed"`. Omarchy's own
widgets are already one color.

- `"mono"`: grays.
- `"themed"`: shades of one theme color, picked by `iconTint`. The default,
  `"accent"`, is the theme's accent (blue on Tokyo Night, orange on Matte
  Black, pink on Hardlight...), so icons change visibly with the theme.
  `"text"` uses the bar's text color: the same color as Omarchy's widget
  glyphs, for a quiet, all-matching bar.
- **Leaving some out:** `iconStyleOn` keeps the tray (`"tray": false`) or
  quick launch (`"quickLaunch": false`) in color on its own, and
  `"activeWindow": true` restyles the focused window's button too. Its
  `inactiveWindows` is how Transom 0.1.0 styled window buttons (with
  `iconStyle`); it still works while `windowIconStyle` is `"color"`, and
  picking a window style from a menu turns it off.
- `iconStyleExceptions` keeps chosen apps in color everywhere.

How: `shaders/tint.frag` turns each pixel's brightness into a shade of the
color, from about 60% to 120% of it on a dark bar (darker shades on a light
one), so dark icons such as Steam's stay visible and busy ones keep their
detail. It's compiled to `tint.frag.qsb` by Qt's `qsb` 6.12.1 (package
`qt6-shadertools`, only needed to change the shader), and
`dev/shader-check` proves the shipped file is that build of `tint.frag`,
byte for byte (a GitHub workflow runs it on every push;
`dev/shader-check build` rebuilds it after a change to the shader).

Symbolic icons (made to be recolored) are always painted in the text color,
whatever the style. Coding-agent windows (`org.omarchy.agent`, from
`omarchy agent`) show the default agent's logo instead of a terminal icon.

## Moving widgets

Drag one of Omarchy's widgets (network, battery, the start button...) along
the bar to move it: within its side, or across to the other side. The others
step aside to show where it will land; let go to drop it. A short press is
still a click. Show desktop stays in the corner. Transom's own tray, taskbar
buttons and quick launch don't move this way, since dragging inside them
reorders their icons; change their place in the settings file. "Lock the
taskbar" turns all dragging off.

The drop saves the layout. Saving keeps every widget alive (each section is a
model keyed by widget id), so only the moved one changes place.

## Omarchy's own widgets (network, power, bluetooth…)

Any of Omarchy's own bar widgets can sit on the bottom bar, unchanged. Tick
it on the bar menu's "Omarchy widgets" page, or add its id to a section,
e.g. `{ "id": "omarchy.network" }` after the tray. Other plugins' widgets
aren't hosted, not even typed into the file: on this bar they'd get
Transom's access to the shell, not their own, and with it Transom's own
settings and actions. Omarchy's Media and Indicators widgets aren't
offered: they read services Omarchy gives only to its own bar, so on this
one Media never appears and most indicators never light (the same goes for
the media card in the audio widget's panel). (Typed into the file, one
still loads; on Omarchy 4.6, only while it's on the top bar too.) Omarchy's Agents widget
isn't hosted at all, not even typed in: each copy of it runs its own usage
updates (requests to the AI providers you're signed in to) with its own
settings, so a copy here would ask every provider, whatever you switched
off in the top bar's.
Transom's own top-bar widget is never hosted here: it would hide along
with the taskbar it brings back. Ids are the
same as the top bar's (`omarchy plugin list`). It's the same widget code Omarchy's
top bar runs, with its real panel, which opens upward.

- **On Omarchy 4.6, each one also needs a place on the top bar.** Since 4.6,
  Omarchy only runs a widget while its own bar has it, and the one place
  there that stays out of sight is the tray's drawer, hidden until you hover
  the tray. So ticking a widget puts it on this bar and first in that
  drawer, and marks that entry as placed by Transom (a `"placedBy"` key on
  it in `shell.json`, set through Omarchy's own command). Unticking takes it
  out of the drawer again only if it carries that mark and the drawer has
  its only copy; one you placed yourself, or moved onto the bar, stays
  where it is. Each copy runs on its own, hidden or not: Weather, for one,
  fetches a forecast for the drawer's copy and for this bar's, each with
  its own settings. What the rows say:

  | Row | Means |
  |---|---|
  | "adds to the drawer" | Ticking it also puts it in the top bar's drawer. |
  | "blank, click to fix" | It's ticked, but Omarchy isn't running it (after updating to 4.6, or after it was dragged off the top bar). A click puts it in the drawer; nothing does that by itself. |
  | "blank, not added" | Omarchy was asked and didn't add it, usually because your own clone of it is on the top bar. A click takes it off this bar; ticking it again asks again. |
  | "top bar's drawer" | It's in the drawer. |
  | "top bar" | It's on show on the top bar. |

  Omarchy makes each change itself (`omarchy-shell shell putBarWidget`,
  `setBarWidget` for the mark, and `setPluginEnabled` to take it out, which
  only removes it from the bar: the Omarchy menu, say, keeps working). With
  no tray on the top bar the drawer is never drawn, and widgets in it work
  here all the same. If the shell restarts, or a plugin update reloads Transom, between
  the two commands of a tick (the put and the mark), the widget is left in
  the drawer unmarked, and unticking won't take it out: drag it off the
  drawer to remove it. A mark that doesn't take for any other reason is
  asked for again, then a notification says so.
- **How:** `widgets/OmarchyWidget.qml` loads the widget from Omarchy's widget
  catalogue (the `barWidgetRegistry` the plugin host hands this service). It
  gives the widget `ui/OmarchyBarApi.qml` as its `bar`, mirroring Omarchy's
  `PluginBarApi` (its interface for widgets on other bars) plus a few extras.
  No widget is rebuilt.
- **Panel buttons that open other panels** (the network panel's Wi-Fi QR and
  speed test) go through `omarchy-shell shell summon`, because this plugin's
  own shell access can't open them. **Options a widget saves** (the power
  widget's battery percentage) are saved on its entry here.
- **Moving one off the top bar:** drag it into the tray's drawer. (On
  Omarchy 4.5 it can go altogether: drag it off, or delete its entry from
  `bar.layout` in `~/.config/omarchy/shell.json`.) **Don't** use `omarchy
  plugin disable` for a widget wanted here: that takes it off the top bar,
  and it goes blank on this one. Options set on the top bar's entry (e.g.
  the power widget's `showPercentage`) move to this bar's entry by hand.
- **Keyboard shortcuts and menu items that open a widget's panel** open the top
  bar's copy while the widget is on both bars (the first copy registers the
  command), the drawer's included. On Omarchy 4.5, removing it from the top
  bar makes the bottom one the target; 4.6 needs both.
- **Tooltips:** a widget's own tooltip text shows, as on the top bar. A
  widget that gives none gets no tooltip, not an empty bubble.
- **If an Omarchy update breaks one:** compare `ui/OmarchyBarApi.qml` with
  `/usr/share/omarchy/shell/Ui/PluginBarApi.qml`, and with what the widget
  reads from `bar.`, in its folder under `/usr/share/omarchy/shell/plugins/`.
  Tested on Omarchy 4.6.1 (and 4.5.0-3).

## Files

The code is in `src/`; the paths in this table are inside it, except
`manifest.json`, `tests/`, `minimize`, `dev/`, `media/` and `branding/`,
which sit at the top of the repo.

| File | What |
|---|---|
| `manifest.json` | Plugin id `io.github.cwilliams5.transom`, kinds `service` and `bar-widget`. Runs while its id is in `plugins` or its widget is in `bar.layout`, in `~/.config/omarchy/shell.json`. |
| `Service.qml` | Reads the look and the layout, saves settings (`updateWidget`), runs Hyprland commands and app launches for the widgets, the one-popup-at-a-time rule, the diagnostics commands. Opens a `BarWindow` per screen. Also the list of widget ids (`widgets`). |
| `BarWindow.qml` | One screen's bar: background, the three sections, loading widgets into them, the right-click on empty space. |
| `BarMenu.qml` | The bar's right-click menu. |
| `BarWidget.qml`, `TopBarWidget.js`, `Registry.js` | The optional top-bar widget: its icon and dropdown; when the taskbar may be hidden and the dropdown's choices; how the widget finds the service on a bar that isn't Omarchy's. |
| `IconStyle.js` | Which style each app icon gets (`iconStyle`, `windowIconStyle`, `iconStyleOn`, exceptions). |
| `ui/CrossbarIcon.qml` | The Transom mark, drawn for the top-bar widget. |
| `Defaults.js` | The layout used until `~/.config/omarchy/transom.json` exists: which widgets, in which section. Settings left out of a file take each widget's own defaults. |
| `CappedWrite.qml`, `write-swap` | How Transom saves `transom.json`: the new file swapped in for the old in one step (`mv --exchange`), only if the old one is still what was read, so another program's save is never lost. |
| `CappedRead.qml`, `read-capped` | How Transom reads its files (`transom.json`, `shell.json`, Omarchy's default agent): a small helper prints a regular file under a size cap, under a deadline, so a pipe or a huge file there can't stall the desktop shell. |
| `WallpaperSample.qml`, `Look.js` | A clear bar's look: asks Omarchy's `omarchy-bar-text-color` which theme color reads on the wallpaper under the bar, or for the mist, and checks the answer. |
| `Runner.qml` | Runs Transom's short commands (Hyprland actions, notifications, opening a hosted widget's panel) one at a time, each under a deadline, so a busy Hyprland can't pile them up; only app launches start on their own. |
| `widgets/Tasks.qml` | The taskbar buttons (`tasks`) and their right-click menu. |
| `widgets/QuickLaunch.qml`, `QuickLaunchModel.js` | Quick launch: buttons, launching, its menu; the model parses `apps` and does pinning. |
| `ui/AppIcon.qml` | An app icon that falls back through candidate images, in the bar's icon style. |
| `shaders/tint.frag` (`.qsb`) | The icon tint shader for mono and themed, and its compiled form. |
| `ui/WindowPreview.qml`, `ui/ThumbnailPopup.qml` | A live picture of a window, and the hover thumbnail built on it. |
| `widgets/Tray.qml` | The system tray: icons, "^" flyout, app menus, pin/hide, drag. |
| `widgets/OmarchyWidget.qml`, `ui/OmarchyBarApi.qml` | Hosting Omarchy's own widgets (see above). |
| `widgets/ShowDesktop.qml` | The show-desktop button. |
| `TasksModel.js`, `TrayModel.js` | Each widget's settings spec and pure logic (which windows or icons show, order, sizes, pins). |
| `Settings.js` | Checks a widget's layout entry against its spec. |
| `Reorder.js` | Drag-to-reorder math: the taskbar, tray and quick launch icons, and whole widgets along the bar. |
| `ui/AnchoredPopup.qml` | Base of every popup: sits above an item, closes on an outside click. Handles the two popup traps (see Developing). |
| `ui/TooltipPopup.qml`, `ui/MenuCard.qml`, `ui/MenuItemRow.qml` | Tooltip, menu card and menu row in Omarchy's popup style. |
| `Hosting.js` | Which of Omarchy's widgets the bottom bar hosts. |
| `CaptureCache.js`, `Registry.js` | Which windows are hidden from capture, remembered; the service handed to the top-bar widget. |
| `tests/` | `run` runs everything: `run.js` (node, the `.js` files), `scripts.test.sh` (`minimize` against a stand-in `hyprctl`, and its pointer chunk in Lua), `widget.test.sh` (the real top-bar widget and service, offscreen). `mutate.js` plants `mutations.json` one at a time to check the tests catch each. |
| `minimize` | Minimizes a window (the active one, or an address). Omarchy's minimize minus its check for a dock. |
| `dev/` | Test tools: `vclick.py` (click and drag from a script) and `clicklog.py` (a terminal that counts clicks). |
| `media/` | The README's screenshots. |
| `branding/` | The logo (`crossbar/`), the options not picked (`alternatives/`), `BRANDING.md`, and `build.py` to regenerate them all. `icon.svg` at the root is the app icon. |

## Adding a widget

1. Create `src/widgets/<Name>.qml`, an `Item` with `implicitWidth`/`implicitHeight`.
   It can declare any of these, which the bar fills in:
   - `bar`: the service, for `foreground`, `background`, `urgent`, `fontFamily`, `barSize`, `pluginDir` (the plugin's folder; the code is in its `src/`), `topBarLayout`
   - `panel`: this screen's bar window, for `panel.screen`
   - `settings`: its layout entry. Give the widget a `SETTINGS` spec in a model `.js` file and read it with `Settings.parse(settings, SPEC)`.
   - `screenCenterX`: the screen's center in its own coordinates
   - `fills: true`: take all the width left in the center section
2. Build popups from `ui/` (`import "../ui"`): `AnchoredPopup`, `TooltipPopup`,
   `MenuCard`, `MenuItemRow`. Before opening one, call
   `bar.claimPopup(<the widget>)`, and give the widget a `closePopups()`
   function. That keeps one popup open at a time across the bar, and a click
   on empty bar space closes it.
3. Add its id to `widgets` in `src/Service.qml`.
4. Put `{ "id": "<id>" }` in a section of `src/Defaults.js` (and your own `transom.json`). To save settings from the widget, call `bar.updateWidget("<id>", { … })`.

Omarchy's own bar widgets (like `omarchy.network`) need none of this: put
their id in a section (see "Omarchy's own widgets").

## How it fits with Omarchy

- **Not a "bar" plugin.** Omarchy's `bar` kind replaces the top bar rather
  than adding one, so this is a `service` that opens its own layer-shell
  windows.
- **Namespace `omarchy-bar`** (the top bar's), on purpose: Hyprland's layer
  rules for the top bar then apply here too. Those are the glassy blur, no
  slide-in animation, and the window-glassy toggle. A clear bar's mist is a
  window of its own (`omarchy-bar-mist`, as the top bar's), on the bottom
  layer: it softens only the wallpaper, never a window, and takes no clicks.
  Its text color and the mist come from Omarchy's `omarchy-bar-text-color`,
  the sampler Omarchy's clear top bar uses (it limits ImageMagick's memory,
  disk, time and threads, and reads one frame), asked about the strip under
  the bottom bar when the wallpaper, the theme or the bar's size changes,
  under an 8 s deadline. Only a still picture is asked about: a JPEG, PNG
  or WebP of at most 64 MB (by its first bytes), opened once and handed
  over as that same open file (a file put in its place after the checks is
  never the one sampled), with ImageMagick's width, height and area limits
  added. On a video wallpaper
  the text keeps the theme's color.
- **Minimize protocol:** a minimized window sits on `special:minimized` with
  the tag `omarchy-minimized-from-<workspace id>`. Omarchy's own minimize
  (Super+M and the title bar's button, on every workspace since 4.6) does
  the same, so the taskbar shows windows minimized either way.
- **Omarchy's dock** (`omarchy.dock`) does the same job as the taskbar, so
  turn it off (`omarchy plugin disable omarchy.dock`; `enable` brings it
  back).
- **Popup traps** (both handled in `ui/AnchoredPopup.qml`):
  - Outside clicks close a popup through a `HyprlandFocusGrab`, set up like
    Omarchy's `PopupCard`. The grab arms 50ms after the popup appears, so the
    popup is in its allowed list. Armed too early, every click on a menu
    counted as outside and closed it before the option ran. If menu options
    ever stop responding, check the log for "menu closed by a click outside
    it".
  - A popup keeps its last anchor after it closes. Clearing the anchor while
    it was still on screen moved it to the bar's corner for a frame.
- **Maximized windows and stacking** (bar option `maximizedRaiseWorkaround`,
  temporary): Hyprland 0.56.2 keeps drawing floating windows over a
  maximized window even after the maximized one gets focus. Neither
  `alter_zorder` nor `bring_to_top` changes that, and the windows left on top
  look clickable but aren't. So when the bar brings forward a maximized
  window (`raiseSteps` in `Service.qml`), it un-maximizes it, raises it and
  maximizes it again, with animation off. Reproduced 2026-11-17 with two
  solid-colored `foot` windows on a spare workspace. Omarchy's dock and
  keyboard focus have the same problem. A "maximize" that's really a resize
  (some setups do this on floating workspaces) doesn't hit it, since
  `fullscreen` stays 0. Keep `isMaximized` meaning real maximized
  (`fullscreen == 1`); other windows only need the plain raise. Re-tested on
  Hyprland 0.57.2 (2026-12-12): still there. When a later Hyprland fixes it,
  turn the option off and remove the workaround. Re-checked 2026-11-24 in a nested Hyprland with the
  steps run as one Lua chunk: still works. One rough edge while the bug
  lasts: a maximized window that's already active but drawn under floating
  ones is minimized by a click on its button (`activeClick`), like any
  active window; a second click brings it back on top.
- **App tray menus** are drawn by us. Qt's native menus can't open in
  Omarchy's shell (it isn't started in QApplication mode), as Omarchy's own
  tray notes.
- **Third-party plugin limits:** no access to Omarchy's app library or the
  full shell config, so apps launch with `uwsm-app -- gtk-launch` (as
  Omarchy's launcher does) and the layout lives in its own file, not
  `shell.json`.

## Developing

`CLAUDE.md` has the maintainer's notes: the rules and why they exist, the
platform facts Transom depends on, and how to test it live.

- **Tests:** `tests/run` (about three minutes; nothing appears on screen and nothing
  outside temp folders is touched). `node tests/mutate.js` checks that every
  regression in `tests/mutations.json` fails a test. CLAUDE.md says what each
  suite covers and what none does.
- **Clicking and dragging from a script:** `dev/vclick.py` drives the pointer
  through Wayland's virtual-pointer protocol (Python only).
  - `--click-here` clicks where the pointer is (`--right`, `--middle` for
    other buttons); `--drag DX` presses, moves DX pixels sideways and lets go.
  - On a 2x-scaled screen Hyprland confines a virtual pointer's *absolute*
    moves to the top-left quarter, so place the pointer with
    `hyprctl dispatch 'hl.dsp.cursor.move({ x = X, y = Y })'` first.
    Relative moves (`--drag`) work anywhere.
  - `dev/clicklog.py` runs in a test terminal and counts the clicks it
    receives.
  - Editing anything in the plugin folder, `dev/` included, reloads the
    plugin. Don't do it in the middle of a test.
- **Restart the shell after editing QML:** `omarchy restart shell`. Saving a
  file here triggers Omarchy's plugin reload, but QML files that are already
  loaded stay cached, so the reload runs the old code. (Seen 2026-11-17: the
  log kept pointing at line numbers of the previous version.) The restart
  refuses while the screen is locked.
- **Logs:** `/run/user/$UID/quickshell/by-pid/<shell pid>/log.log`. Get the pid
  with `pgrep -f 'quickshell -n -p /usr/share/omarchy/shell'`. Grep for
  `transom:`.
- **Check the bar exists:**
  `hyprctl layers -j | jq '.. | objects | select(.namespace? == "omarchy-bar")'`
  lists the top bar and this one, which is `h=26` at the bottom.
- **What the taskbar sees:** `omarchy-shell transom windows` prints every
  window with its workspace, tags, the workspace it was minimized from, and
  which screens' taskbars show it. Start here when a window is missing.
- **What the tray sees:** `omarchy-shell transom tray` prints every tray
  icon, its name for `pinned`/`hidden`, and where it goes.
- **Window data:** Quickshell keeps `workspace` and `title` current, but
  `lastIpcObject` (tags, floating, fullscreen) only changes on
  `Hyprland.refreshToplevels()`. `Service.qml` calls that after window
  events.
- **Lists from `lastIpcObject` aren't JS arrays.** `tags` arrives as a Qt
  `V4Sequence`: indexable with a `length`, but `Array.isArray` is false. Use
  `TasksModel.toList()`. (This hid every minimized window in the first
  version.)
- **Dispatch syntax** is Hyprland's Lua API (`hl.dsp.window.move({ … })`).
  Copy forms from `/usr/share/omarchy/default/hypr/` and Omarchy's dock
  (`/usr/share/omarchy/shell/plugins/dock/Dock.qml`).
- **Work in a clone of the repo, not in the installed copy.**
  `omarchy plugin update` only fast-forwards, so a commit made inside
  `~/.config/omarchy/plugins/io.github.cwilliams5.transom` blocks updates.
  To try a branch live, fetch it into the installed copy (CLAUDE.md,
  "Working on it", has the commands). Your settings
  (`~/.config/omarchy/transom.json`) live outside both.

## Not built yet

- Translations (menus and tooltips are English only)

Decided against: flashing for attention, and a per-window audio indicator
or volume slider. Omarchy's sound menu already has per-app volume, and
Chrome and its web apps share one process, so sound can't be tied to one of
their windows.

## License

MIT. See [LICENSE](LICENSE). A few parts are adapted from Omarchy and keep
its MIT notice: see [NOTICE](NOTICE).
