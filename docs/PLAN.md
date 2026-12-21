# Transom: plan

What's left, what's decided, and what was found and left as it is (with
why). Read `CLAUDE.md` first; update this file in the same commit as the
work.

Every release and every review round up to 0.3.1 (R1-R16, the fix lists,
the mutation runs, the live checks) is in git: this file as it was at
`7ad7d3a`. The review reports are kept outside the repo.

## Status

0.3.1 (2026-12-20, tag `v0.3.1`) is the Omarchy 4.6 release and the target
of the verification request omacom/omarchy-plugin-marketplace#17761
(re-targeted from 0.3.0's `f477417`). It was checked by four strict-review
rounds (R13 and R14 by two fresh reviewers each on the whole plugin, R15
and R16 by one each on the previous round's fix code, the last with no
critical or high), a full mutation check (all 337 entries killed on the
final code), and a live check with the maintainer (2026-12-20).

## Open (for a later release)

- **A QML "binding loop" warning on the drawer note's `height`**
  (`BarMenu.qml`, `height: visible ? implicitHeight + …`), logged when the
  "Omarchy widgets" page opens, since `1ec8e2f`. Harmless (the note lays
  out right); not reproduced offscreen (the widget harness never lays the
  menu out, and a plain Qt probe of the same shape gives no warning), so a
  fix can't be shown yet. Likely: `bottomPadding` instead of the height
  (the menu's column skips a hidden row anyway). The widget test fails on
  any binding loop in Transom's files that it does lay out.
- **One component for helper runs.** Start, backstop, stale exits and the
  hand-off after the exit are written by hand in `CappedRead`,
  `CappedWrite`, `WallpaperSample`, `Runner`, the ghost check, show desktop
  and the thumbnail privacy check; Overherd has one `Run.qml` (R13 D1,
  R14 F8). A redesign, with its own review.
- **The save path's state** (about 17 properties) could be fewer with one
  "show this read" step setting `layout`, `layoutText`, `viewFile` and
  `lastGood` together (R13 D2); since R13 a drop with a read in hand goes
  through `takeUserRead`, the one path that shows reads.
- `bar.visible` lives in `transom.json`; a state file of its own was left
  for later (the maintainer, 2026-12-17).
- Keyboard support in the bottom bar's own menus (Esc, arrows); only the
  top-bar dropdown has it (Omarchy's `KeyboardPanel`).

## Decisions (the maintainer's; not to reopen without him)

- **0.3.1 took everything for Omarchy 4.6 in one release and one
  verification cycle** (2026-12-12).
- **Saves**: the writer stays Overherd 1.0.5's accepted `write-swap`
  (Transom keeps the file 0600; Overherd keeps the file's mode). Every
  replaced version is kept beside the file, never pruned; the README gives
  the `rm` line (2026-12-17). Saves wait 2 s for a quiet moment
  (2026-12-17).
- **Hosting**: only Omarchy's own widgets, even typed into the file
  (2026-12-19); on 4.6, through the top bar's drawer, put first
  (`putBarWidget` index 0) and marked on its entry (`placedBy`), only on a
  click, never at start or on an update (2026-12-14, 15).
- **Ghost windows**: Hyprland's own list after window bursts (option B),
  not Quickshell's Wayland handle (2026-12-17); not reported to Quickshell.
- **The clear bar**: the full match of Omarchy's (no `--spans`)
  (2026-12-12).
- **The drop's frame** (`DragSettle`) went into 0.3.1 (2026-12-17).
- 0.3.0's design (2026-12-05, 06): quick launch runs apps only (no
  `command`/`args`, a count-only notice once per shell run); tray icons by
  theme name only (the launcher's icon as the fallback); no FileGate (every
  read through `read-capped`); the summon payload an allow-list; a budget
  of 6 live previews.
- Theme icons load synchronously (2026-12-02).
- A settings change is decided at the moment of saving, on the file as
  read (2026-11-25).
- Transom's own `topBarIcon` switch, not removing the widget, is the way
  to go without the icon (2026-11-23; CLAUDE.md, Status).

## Accepted (found, and left as it is)

- **The writer's limits the marketplace reviewer accepted on Overherd**: a
  real folder renamed mid-save (exit 8 or 9, a hidden temporary file in
  the moved folder); the blind swap-back; `dev:ino` reuse on ext4 (btrfs,
  Omarchy's default, doesn't reuse); the read-only check made before the
  exchange; hard links detached by an exchange. A kept or conflict rename
  that fails leaves the version under the temporary name and the save
  counts as saved, as Overherd's writer does (Tracery's reports the
  location; a change for both writers together, if asked).
- **A save killed mid-write** (its disk stalled past the 5 s deadline and
  the kill 3 s later) can leave its temporary file: said in rule 1 and the
  README. The trade for a writer that can't outlive its deadline.
- **Changes in the 2 s wait are lost if the shell stops or a plugin update
  reloads Transom** before they're written: said (README, CLAUDE.md).
- **A watcher read started before a save and used after it** fails closed
  (a false "another file now" under load, the click dropped); a read
  generation would add state for a rare, safe case (R13-L5).
- **A write past its deadline that did land** makes the next click drop as
  "another file" (fails closed, R14-L4).
- **The file broken for a moment while a click waits, then fine again**:
  the click is shown again and saved on top, as an in-place edit is by
  design (R14-L2).
- **A reload between the drawer's put and its mark** leaves the widget in
  the drawer unmarked: Omarchy has no put-with-a-mark; the README says how
  to remove it (R15-L3). A mark that lands after its second deadline gets
  the "isn't marked" notice though it is.
- **A copy shown on the top bar between the check and Omarchy acting**
  (P8; Omarchy has no remove-by-section verb). A widget's shortcut opens
  its first copy.
- **The tray menu's depth cap** refuses the 9th submenu with a log line
  only.
- **The clear bar**, as Omarchy's own: one answer for every screen, sized
  for the first monitor; a run that fails keeps the theme's color until
  the next change.
- **Rule 24's limits**: a run that already started during a stall can
  still land late; a clean-up still waiting when the plugin reloads is
  lost (that window keeps `no_anim` until it closes).
- **Omarchy's bottom-bar setting** stacks its bar with Transom's (R1-M5).
- **The tray's left click**: an app whose launcher names no class its
  windows use is started rather than focused (`nativeClick` is the escape
  hatch).
- The skipped quick-launch notice comes once per shell run; a quick
  launch `icon` that isn't a theme name is dropped without a word (the
  README says it's a theme name).
- Nits left: `ran` is true for a run that couldn't start; `summon`
  answers true with no service; a dropped quick launch drag is logged
  twice; toggles reset to their default two ways (deleting the key, or
  writing the value); a steady stream of window events postpones the
  ghost check; `CaptureCache` grows by one entry per window previewed; the
  top-bar widget's service lookup polls every 5 s while the service never
  loads; the widget harness links the real theme folder (read only).
