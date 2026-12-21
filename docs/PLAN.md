# Transom: plan

What's left to build and fix. Read `CLAUDE.md` first; update this list in
the same commit as the work.

## 0.3.0 (released 2026-12-10): the reviewer's December rules, then the verification request

0.2.1 went out without a `[Verify]` (Cody, 2026-12-05): checked against the
patterns the marketplace's reviewer added in December 2026 (the
omarchy-plugin skill's `marketplace.md`; not grandfathered), Transom would
likely draw Mediums. 0.3.0 fixes them, then one `[Verify]: Transom` (both
acknowledgment boxes). Cody decided the design on 2026-12-05 (all items
below, as proposed). 0.3.0, not 0.2.2: quick launch loses its commands.

The full mutation check on the final code: 169 of 169 killed (2026-12-07,
at `a61c25a`, about 6 h). R7 met the strict-review stopping rule (no
critical or high, every planted mutant killed). Left: the live check with
the maintainer, the version bump, the release, the `[Verify]`. Then (2026-12-08)
the check against the reviewer's newest findings added items 10 and 11.

- [x] Before the `[Verify]`: checked against reviewer findings Overherd's
  release review met after ours (its CLAUDE.md rules 6 and 8) and the
  reviewer's comments of 2026-12-07/08 (2026-12-08). Apply: #17219 and
  #17433 (one-shot runs detached, no limit, no order) with #17056 (a
  record cleared before the command landed): item 10; #17590 (a list
  written whole from a separate read): item 11. Cody chose both
  (2026-12-08). Nothing to do: toasts (#15528, #17307: a fixed text, the
  file's path, the layout problem, a count); lines (#16425: no line
  reader, every collected output capped); totals (#17159: three fixed
  files, each capped, no folder listing); #15104 (bounded read, fresh
  read, read back: done; no native text field; rule 18). App launches
  stay detached: an app outlives what started it, as with Omarchy's dock.
- [x] **10. Short runs one at a time, never detached** (#17219, #17433,
  #17056). Every Hyprland action (`Service.dispatch`), the bar's minimize,
  hosted widgets' `omarchy-shell` calls and the notifications are
  detached today: during a Hyprland stall a spun wheel starts a run per
  notch, they land in any order, and stale ones still land on recovery.
  Show desktop clears its record before its restore lands (with the
  taskbar buttons off, a failed restore loses its only way back). Fix:
  `src/Runner.qml`, one Process at a time under `timeout -k`, a capped
  queue (the oldest droppable run goes), runs that waited past their
  moment dropped, a newer focus replacing a queued one, a backstop tied
  to its run, done(ok) to the caller; an action's `after` steps (animation
  back on) run 0.4 s later and are never dropped. Three runners: Hyprland
  actions, `omarchy-shell` calls, notifications (one stalled service
  never holds up another). Show desktop clears its record only when the
  restore's run says it landed. `chmod 600` moves into the save's
  read-back (`read-capped --private`): no run of its own. App launches
  (and hosted widgets' `bar.run`, Omarchy's own API) stay detached,
  marked `// detached-ok:` with the reason; a static check fails on any
  other. Tests: order, one at a time, the cap, stale drops, the focus
  replaced, `after` kept, a hung run given up on, show desktop's record
  kept after a failed restore; mutations for each. Done 2026-12-08:
  `src/Runner.qml` (done(ok, ran)); three runners in `Service.qml`;
  `runLater` for clean-ups, only after a run that ran (found while
  building: one per dropped click would pile up, since clean-ups are
  never dropped); `read-capped --private`; `// detached-ok:` on the
  seven launches and `bar.run`. The test's hyprctl stand-in now prints
  "ok" as the real one does. (A `/dev/null` wrapper, added because
  Quickshell's docs say an unread output is "closed", was taken out
  after R8: its mutant survived, and a sealed check showed the output is
  discarded, a 200 KB write succeeding.) Widget
  checks: the Runner on its own (order, one at a time, the key, the cap,
  stale and keep, deadline and exit code, the backstop), a focus
  replaced behind a slowed Hyprland, clean-ups only for runs that ran,
  a restore's done, show desktop's record kept after a failed restore,
  notifications and summons through their runners; static checks
  (detached-ok, `--private`, `"timeout", String(` now seen by the `-k`
  check). Five old mutation entries re-pointed, fifteen new.
- [x] **Found while testing 10: the agent file's watch could be lost.**
  "...an id that isn't one is none" failed once (8 s wait). A sealed
  experiment showed rewrites of an existing file are reported, so the
  likely cause is the folder and file appearing at once: the file shows
  up while its watch is being pointed afresh and stays unwatched. Fix:
  once a read finds the file, its watch is pointed afresh and it's read
  once more. No mutation: the race can't be made to happen on demand (by
  reading). (A first version also kept the folder's watch until the file
  appeared; R8-M1 showed that read on every save in `~/.config/omarchy`
  when `defaults/` exists without an agent, so it was taken out.)
- [x] **11. List settings edited on the file as read** (#17590, #17314,
  #17188). Tray pins, hidden and order, quick launch's apps: the new list
  is worked out from what the bar shows and written whole, so a hand edit
  to the same list the bar hasn't read yet is lost (rule 19's known
  limit). Fix: such a change is a function of the list in the file as
  read (`updateWidget(id, { key: function(list) })`): pin, unpin, hide,
  unhide by name; remove an app by its value; a drag applied only to the
  list it was made on (otherwise dropped and said in the log); the
  tray's order merged as now. Tests: each with the file changed behind
  the bar's back; mutations. Done 2026-12-08: `Settings.listEdit`,
  `updateWidget` calls a function value with the key's value as read;
  `QuickLaunchModel.appsAfterRemove` by value (nearest its old index),
  `appsAfterReorder` with `madeOn`; node tests, a widget check (a hand
  edit while the bar's read is slowed, then a pin and a hide); five
  mutations.

Order: the "predict the reviewer" pass first (done); then 3, 2 (done), 6,
4, 8, 7, then 1 with 1b and 9, then 5; each fix with a test that fails
without it and a mutation; a strict review of the delta; the full mutation
check; release; the `[Verify]`.

- [x] **0. Predict the reviewer** on 0.2.1 (`e83402f`), 2026-12-06: the
  reviewer's comments on ~60 issues, `marketplace.md`, go-public's
  `omarchy.md`. It found the cap form in item 3 was flagged on #16241
  (fixed: the deadline wraps the whole pipeline), item 1's FileGate and
  item 4's gated file at risk (check-then-reopen, #16472; folder
  enumeration, #16930), and items 6-9. Cody chose (2026-12-06): a bounded
  helper read for item 1, theme names only for item 4, and all of 6-9.
- [x] **1. Files read only by a bounded helper.** `transom.json`,
  `shell.json` (the plugins list) and `~/.config/omarchy/defaults/agent`
  are read whole in the shell today, so a pipe or a huge file there stalls
  it (#16930, #16929). The reviewer's wording: "bound the file read
  itself" (#16912), a "time-bounded regular-file read" (#16902). So: a
  watch-only `FileView` (`preload: false`) notices changes; the read is
  `timeout -k 1 2 bash -c` (a regular file, `head -c cap+1`, the byte count
  checked), and the bytes it prints are the snapshot (no reopen). Missing,
  not a regular file, over the cap, unreadable and too slow are told apart
  by its exit code. Caps: `transom.json` 256 KB (over = a broken file:
  saving paused, one notification, safe defaults at start-up), `shell.json`
  2 MB, the agent file 256 bytes. **Rule 19 stays, asynchronous:** a change
  queues; the file is read afresh by the helper; every queued change is
  applied to what it read, and written once. The writer is a `FileView`
  that never reads. Callers learn the result from the state
  (`saveError`, `settingsError`), not a return value; `omarchy-shell
  transom set` says "saving". Tests: a pipe and a link to `/dev/zero`
  named like the file (the shell still answers), over the cap, a link to a
  regular file, a replaced symlink, the queue (five changes in one tick),
  all the save checks adapted. Done 2026-12-06: `src/read-capped` (exit
  codes 3 missing, 4 not a regular file, 5 over the cap, 6 unreadable;
  twelve checks in `scripts.test.sh` incl. a stalled read),
  `CappedRead.qml`, rule 23; the save queue (`saveChange`, `saveAfterRead`,
  `saveAfterCheck`, `saveDone`); the bars wait for the first read
  (`settingsRead`, by reading: the bars are stubbed in the tests); the
  agent file's folder watched from its parent (no reads on window events
  any more); a static check that every `FileView` has `preload: false`.
  Found while building it: a refusal on a known problem must also point
  the watch at the path afresh and read again, or a problem fixed behind a
  replaced symlink stopped saving for good (the R2-M1 class); fixed, with
  a mutation. Fifteen old mutation entries re-pointed at the new code, one
  dropped (`args-unchecked`), eight new. The re-pointed
  `r4-unreadable-read-as-missing` survived at first: every test let the
  watcher see the problem first, so the save's own read of an unusable
  file was never tested; a check for one behind a replaced symlink now
  kills it.
- [x] **1b. `defaults.json` becomes a constant** (`src/Defaults.js`): no
  file read at all; README's "defaults.json is used" follows.
- [x] **2. Quick launch runs nothing from the settings file.** `{ "command": ... }`
  items (`bash -lc`) and `args` (a terminal app with `["-e", "sh", "-c",
  ...]` runs anything) get no button: the Locus block (#16774). An old item
  stays in the file untouched, and one notification says how many (R6:
  no names) and points to the README (a launcher from Omarchy's Install > TUI
  or Web App, pinned by id). Done: `QuickLaunchModel.runsCommand`
  (`normalizeItem` gives it no button; `launches` never counts it as the
  app), `skipped()` labels it by its own name, never its command;
  `Service.quickLaunchSkipped` sends the notice once per list; Omarchy's
  launchers take no arguments; `commandWith` keeps only an action's
  field-code cleanup. Four mutations, killed.
- [x] **3. Helpers.** `timeout -k` on `Service.dispatch`, `WindowPreview`'s
  privacy check and `minimize`; quick launch's two helpers (terminal id,
  browser id) get a deadline and, like `WindowPreview`'s, output capped at
  4 KB (failing closed: `QuickLaunchModel.helperId`); `gtk-launch --`
  before the id; the deadline wraps the whole pipeline, reader included
  (#16241, found by item 0). Tests: a `hyprctl` that ignores TERM (minimize
  ends in ~3 s), static checks (every `timeout` has `-k`, every collected
  output a `head -c`, no deadline inside a pipeline), the dispatch deadline
  and `gtk-launch --` in the widget test, `helperId` in node. Six
  mutations, killed.
- [x] **4. A tray icon by theme name only.** Quickshell makes every
  name-based tray icon `image://icon/<name>?path=<folder>`, and an absolute
  name is loaded as that file: an app-chosen file read in the shell, on the
  main thread since the crash fix. Now: the theme icon when the theme has
  that name (`Quickshell.iconPath(name, true)`: the provider never fails,
  so ask first), else the app's launcher icon (`TrayModel.findEntry`), else
  a generic one; in-memory pictures (Chrome's) unchanged. #13977's
  precedent. Such apps show their app icon instead of their own status
  picture (on the maintainer's machine: Superwhisper, hidden, and omacal,
  passive). Closes the README's known limit. Done: `IconSource.trayIcon`,
  `Tray.qml`'s `ownIcon` and `launcherIcon` (own by theme name, launcher, generic); node test; two
  mutations, killed; live check with the next UI items.
- [x] **6. Quick launch icons and the agent id.** An `icon` in
  `transom.json` is a theme name only (any path or `image://` URL let the
  synced file point the image decoder anywhere, #15761); the agent id read
  from Omarchy's file must match `^[a-z0-9][a-z0-9_-]*$` before it becomes
  part of a logo's path. Done: `QuickLaunchModel.themeName` in
  `normalizeItem`, `QuickLaunchModel.agentIdFrom`; node tests; two
  mutations, killed.
- [x] **7. A budget for live previews.** A group's hover strip gave every
  window a live screen copy and a privacy check (#15760: a combined
  texture budget). At most 6 live; the rest show icon and title, with no
  capture and no check (`TasksModel.hasLivePreview`; node test, mutation
  killed; the strip itself by reading and live).
- [x] **8. Hygiene.** The Wi-Fi QR payload stays out of argv
  (`Hosting.argvPayload`: Omarchy's network panel says the card finds the
  network itself with none; every other payload Omarchy's widgets send is
  an OSD's icon and value or a menu's name; Transom can't summon
  in-process, a service may summon only its own panels); no tray menu
  labels or setting values in the log (keys only; settings problems show
  values briefly, `Settings.briefly`, never a whole entry); "Close all
  windows" as one Hyprland chunk (by reading: Tasks.qml's actions have no
  test); a `__proto__` key in the file kept on save (node and the widget
  test, in Quickshell's engine). Five mutations, killed.
- [x] **9. Every save read back.** After a write, the file is read back
  (the bounded helper) and compared, so a full disk is no longer reported
  as saved (today a documented limit; #17096, #17077); "put back" says it
  asked Omarchy. Done with item 1 (`saveAfterCheck`; tested with a read
  that prints a byte more, as a full disk's would read back).
- [x] **5. Shared check.** `check-async-icons.py`'s blind spots (namespaced
  types, `file://` anywhere in a source, assignments, no fixture) fixed in
  go-public's `omarchy-qt-pitfalls.sh` (dotfiles `249bc15`: same results
  as before on six plugins), then copied here again.
- [ ] Not changing: the settings-problem notification stays on
  `notify-send` (a fixed message, the file's path and the JSON error).

### R6. Strict review of the 0.3.0 delta (2026-12-07, at `69ac9ec`)

Two fresh reviewers (`transom-review6-{safety,fit}.md` in the maintainer's
review folder). Safety: "not ready" (one high). Fit: no critical or high.
Each finding below checked by the author first (confirmed unless noted).
Their own mutants: safety 4 of 4 survived, fit 12 of 31 survived (the
survivors cluster at call sites the tests don't load, and CappedRead's
failure states).

- [x] **R6-H1 A quick launch `app` reaches the image loader** (S1, confirmed
  in node; the reviewer froze a sealed shell with a pipe): `QuickLaunch.qml`
  pushes the raw `app` text as an icon candidate, so `/dev/zero`,
  `~/x.png` or `image://icon/x?path=<dir>` (read on the main thread) come
  from the synced file. Item 6 closed `icon`, not `app`. Fix: theme names
  only for every icon candidate from the file.
- [x] **R6-M1 The way back is undone by a refusal's re-read** (S2): for a
  file with a partial problem (an entry without an id), the re-read puts
  `bar.visible: false` straight back. Fix: the way back as its own state
  (`shownAnyway`), applied over any layout read with a problem.
- [x] **R6-M2 The speed test's payload (the Wi-Fi name) still goes on argv**
  (S3, F1, confirmed in Omarchy's network panel): an allow-list of
  display payloads (`omarchy.osd`, `omarchy.menu`), `{}` for the rest.
- [x] **R6-M3 A read that fails for a moment is never retried** (S4, F5): a
  slow or unreadable first read leaves the bar on the safe defaults with a
  false notice until a click. Fix: one delayed retry; a slow read-back
  isn't "not saved".
- [x] **R6-L1 NUL bytes** (S5, confirmed): bash drops them before the byte
  count, so an over-cap file can read as ok. Fix: map NUL to a byte JSON
  refuses, before counting.
- [x] **R6-L2 CappedRead's backstop and exit not tied to their run** (S6,
  F6).
- [x] **R6-L3 The agent folder's watch fires on every change in
  `~/.config/omarchy`** (S7, F3, measured by both): watch the folder only
  until it exists.
- [x] **R6-L4 The skipped-items notice** (S8, F2): names in argv, the log
  and the toast's markup, and sent again at every plugin reload. Fix: a
  count, no names; once per shell run (Registry.js outlives reloads).
- [x] **R6-L5 `set`, `hide` and `show` answer before the save** (S9, F7):
  say "saving".
- [x] **R6-L6 Cost** (F4, F8): the watcher's read of our own write is
  wasted (no read while a save runs; the save reads at its end); tray
  icons re-run the launcher search on every icon or tooltip change (the
  launcher icon by id and title only).
- [x] **R6-W Weight and docs** (fit): `saveBusy` duplicates `saveStep`,
  `readGood` duplicates `lastGood`, three in-flight fields for one write,
  "what to show when the file can't be used" answered three ways, the way
  back kept by two mechanisms, review IDs and issue numbers back in code
  comments, the skipped items logged on every parse; claims: the tray's
  launcher fallback can be an app-written file (F9), the README's settings
  problems list, test run times, the agent watch comment.
- [x] **R6-T Tests** (both): no test drives a slow read or a never-started
  helper through the shell (a slow read taken for "missing" would write the
  defaults over the user's file: the worst outcome, untested); the new call
  sites (`OmarchyBarApi` payloads, the tray's icon sources, the strip
  budget, the bars' start-up gate) aren't loaded by any test; the static
  checks are easy to word around (a removed `timeout`, `reload()`/`text()`
  on a watch-only FileView, a namespaced `FileView`).
Fixed 2026-12-07, each with a test that fails without it (mutation entries
named for each, all killed, unless "by reading"):
- H1: `QuickLaunchModel.icons` (theme names only from the file; node
  test); the call in `QuickLaunch.qml` by reading.
- M1: `shownAnyway` (the way back as its own state) replaces the in-memory
  layout edit and the `edit.wayBack` flag; the next save that lands
  writes it.
- M2: `Hosting.argvPayload` is an allow-list; tested through the real
  `OmarchyBarApi` in the widget test.
- M3: one retry 3 s later for a slow or unreadable watcher read; a slow
  read-back counts as neither saved nor failed.
- L1: NUL → `\001` before the count. L2: `staleExits` (by reading: needs a
  helper stalled past 5 s). L3: the folder watched only until it exists.
  L4: a count, no names, once per shell run (`Registry.skippedNotified`);
  a command item is skipped without a parse problem (`normalizeItem`
  returns undefined). L5: "saving" in the replies. L6: no watcher read
  while a save runs; the tray's launcher icon by id and title.
- W: `saveBusy` derived from `saveStep`; `readGood` gone (`lastGood`);
  one `inFlight` object; one `fallbackLayout()`; review IDs and issue
  numbers out of code comments.
- T: a read stalled past its deadline during a save (nothing written), and
  a read-back stalled; a fresh install's bars (a second sealed
  Quickshell); summons through `OmarchyBarApi`; the agent watch's cost;
  static checks for namespaced `FileView`s and `reload()`/`text()`.
  Fifteen mutation entries added or re-pointed. Still by reading: the
  three call sites in `QuickLaunch.qml`, `Tray.qml` and `Tasks.qml`
  (the bars aren't loaded in the tests), the bars' start-up wait beyond
  "they come", `CappedRead`'s backstop.

Weight of the round (code lines, comments and blanks left out): 117 added,
83 removed; branches +45, -34. State: added `shownAnyway`, `readRetried`,
`agentFolderSeen`, `inFlight`, CappedRead's `staleExits`,
`Registry.skippedNotified`; removed `readGood`, `saveBusy` (now derived),
`saveWritten`, `saveNext`, `saveBase`, `skippedNotified`, and the
`edit.wayBack` flag: no net new state.

- Reconsidered in R7: `transom.json`'s permissions (below).

### R7. Strict review after the R6 fixes (2026-12-07, at `12a5a0a`)

Two fresh reviewers (`transom-review7-{safety,fit}.md`). No critical or
high from either; one medium each. Checked by the author first.

- [x] **R7-M1 A save whose own read fails once drops the change silently**
  (S M1, F F2; the safety reviewer reproduced it): a read past its deadline
  (or a one-off "unreadable") during a save is filed as a file problem, the
  next good read clears it, and nothing says the change was lost (`set`
  had answered "saving"); "Show the taskbar" can be undone the same way
  (a good re-read of the same text ended the way back). Fix: the save's
  read gets the watcher's one retry; a second failure is a `saveError`
  (says so until a save works); only a changed file ends the way back.
- [x] **R7-M2 A flaky check** (F F1): "an id that isn't one is none" failed
  3 of 6 runs from the reviewer's clone (a fixed 0.6 s sleep), and a red
  baseline stops the mutation runner. Fix: wait on the condition.
- [x] **R7-L1 `transom.json` created 0644** (S L3: the reviewer flagged
  "app lists" files left readable by other accounts on #17089, #17073;
  Omarchy's own `shell.json` is 0600): `chmod 600` after each write that
  lands, which also tightens files 0.2 created.
- [x] **R7-L2 Claims** (S L2, F F3, F F10): a slow read-back counts as
  saved (CLAUDE.md said "neither"); stale `defaults.json` and
  `reattachUserFile` mentions; the README's run time.
- [x] **R7-L3 Quick launch logs names and values** (F F6): ids only.
- [x] **R7-L4 A dangling or looping symlink read as "missing"** (S nit):
  then a save writes the defaults over the link. Fix: refused, as not a
  regular file.
- [x] **R7-L5 Tests** (both): "nothing else ran" exempted every command
  under `timeout` (F F9); the asynchronous save's promises (a change shown
  at once, a click queued during a save kept on screen, both written) had
  no test; the save's own slow read only checked the problem, not the
  change (S); `CappedRead`'s backstop untested (a helper that hangs).
- [x] **R7-L6 Cost** (F F11): the tray works out its launcher icon even
  when its own is there.
Fixed 2026-12-07, each with a test that fails without it (mutation
entries: `save-read-not-retried`, `save-loss-as-file-problem`,
`file-not-private`, `dangling-link-missing`, `queued-not-shown-after-save`,
`change-not-shown-at-once`, `backstop-never-armed`; `save-over-broken-file`
re-pointed): the save's read retried once, a second failure a
`saveError`; the way back ends only on a changed file (by reading: the
case needs a file problem whose text comes back unchanged); `chmod 600`
after each write; a dangling or looping link refused; quick launch logs
a button's place, not its name (by reading); "nothing else ran" names the
commands allowed under `timeout`; the asynchronous save's promises tested
with reads slowed to 1 s; a helper that hangs past every deadline given up
on by the backstop; the flaky agent check waits on its condition (green 4
runs of 4 afterwards); the tray's launcher icon only when its own is
missing (by reading).

Weight of the round (code lines, comments and blanks left out): 30 added,
7 removed; branches +5, -2. New state: `saveRetried` (the save's
own retry, apart from the watcher's `readRetried` so one can't use up the
other) and its timer.

- Accepted (Cody to overrule): an outside edit landing in the few
  milliseconds between a save's read and its write is written over (S L1,
  F F5; the window is the helper's run, 2-4 ms idle); the skipped-buttons
  notice comes once per login (F F7, as decided); a quick launch `icon`
  that isn't a theme name is dropped without a word (F F8; the README
  says it's a theme name); invalid UTF-8 in the file becomes U+FFFD on the
  next save (S nit).

### R8. Strict review of items 10 and 11 (2026-12-08, at `24c71fa`)

One fresh reviewer on the delta (`transom-review8-delta.md`, safety and
fit together). No critical or high. Checked by the author first.

- [x] **R8-M1 The agent folder's watch read on every save** (verified):
  the first version of the agent-watch fix kept the folder's watch until
  the file appeared, and Omarchy makes `defaults/` for dictation too, so
  with no agent picked every save in `~/.config/omarchy` ran a read.
  Fix: dropped at its first event again; the re-point once the file is
  found stays.
- [x] **R8-L2 Show desktop's record undone by a late answer** (verified
  with a late stand-in): a restore's answer arriving after a later click
  minimized the windows again cut that click's record. Fix: the answer
  lets go only if no click minimized since (`minimizeClicks`).
- [x] **R8-L3 "Pin to bar" could unpin** (verified in node): the pin was
  a toggle on the file's list. Fix: `TrayModel.withPin(icon, list, on)`,
  pin or unpin decided at the click.
- [x] **R8-L6 A caller that throws stopped the queue**: callbacks run
  after the queue is settled, each in a try (`Runner.answer`).
- [x] **Claims**: rule 19's pin wording; rule 24 now names its two limits
  (R8-L4 a clean-up lost on a reload, R8-L5 a run already started during
  a stall still lands); the FileView fact (unseen until the folder
  changes again, not for ever); the defaults folder's makers.
- [x] **Tests**: show desktop's stand-in answers later, as the real one
  does, and never for an empty restore; checks for a late answer, the
  answer's workspace, a failed restore's done, the clean-up timer's
  second run, the cap with a clean-up in it, a caller that throws, the
  defaults folder without an agent; the Runner checks' limits widened
  (they hung on `qs ipc` speed); `mutate.js` reports a suite that ran out
  of time as TIMEOUT, never a kill (three of the round's "kills" were
  that); "...and stays shown when the first save ends" timed from the
  first write (it flaked: a fixed sleep left the qs ipc calls too little
  room). Mutations: eight new, three re-pointed, two dropped
  (`show-desktop-forgets-on-empty`: only the stand-in's answer to an
  empty restore, which the real one never gives, killed it;
  `runner-output-kept`: it survived, and a sealed check showed Quickshell
  discards an unread output, so the `/dev/null` wrapper went too). The
  27 new or moved mutants: all killed by the checks aimed at them.
- Accepted: R8-L4 and R8-L5 (rule 24's limits); nits (`ran` true for a
  run that couldn't start; `summon` answering true with no service; a
  dropped quick launch drag logged twice; `runLater` beside the Runner).

- [x] Live check with the maintainer (2026-12-10): bars, tray, quick
  launch, taskbar clicks and scrolling, minimize and restore, show
  desktop twice, a pin and unpin, the top-bar dropdown, one real save
  (byte-for-byte, now 0600); no errors, drops or crashes in the log.
- [x] Released 2026-12-10 (tag `v0.3.0`); the `[Verify]` filed with it.

## 0.3.1 (2026-12-12): the verification request's finding, and Omarchy 4.6

`[Verify]: Transom`, #17761, filed 2026-12-10 at `f477417` (0.3.0). The
bot's checks passed; the reviewer found one Medium.

- [x] **Medium: a save could write past the 256 KB read cap**
  (`Service.qml` 566-567, 813-831, 839-853; `read-capped` 33-35): saves
  pretty-print, so a compact file under the cap can grow past it; the
  read-back then failed after the usable file was replaced, and every
  later read refused it. Fix: `Settings.overCap` (UTF-8 bytes, counted
  only when the length alone can't settle it) before the write; over it,
  nothing is written and `saveError` says so. Widget check (a 120 KB
  compact file that pretty-prints to about 420 KB): on `f477417` the file
  was replaced and nothing said. Node tests for the count; mutations
  `save-past-cap` and `utf8-pair-miscounted`, killed.
- [x] **Omarchy 4.6.1, Hyprland 0.57.2** (2026-12-12): the suite passes once
  the "nothing else ran" check allows 4.6 Style's batched `getoption`;
  every Lua call the actions use exists in 0.57.2; the shell runs Transom
  with no errors or crashes. 4.6's minimize works on every workspace
  unless the dock's visibility is `off`: README, `minimize`, NOTICE and
  CLAUDE.md say so (platform facts, "Omarchy 4.6").
Cody (2026-12-12): one 4.6 version and one review cycle, so 0.3.1 takes
everything that was "later" too, then one fresh review of the whole delta,
a live check, the full mutation check on the final commit, and one push.

- [x] **The clear bar reads the wallpaper**, as Omarchy's clear top bar:
  `WallpaperSample.qml` asks Omarchy's `omarchy-bar-text-color bottom` which
  theme color reads on the strip under the bar; the bar's `foreground` takes
  it, or on `mist` keeps the theme's and a mist window goes behind the bar
  (`BarWindow.qml`, Omarchy's `EdgeMist`, bottom layer, no input). Asked on
  start and on look, theme, size and wallpaper changes (a watch on
  `current/theme`, a folder); never while opaque or glassy; no `--spans`
  (Cody chose the full match, 2026-12-12). Transom never adapted its text
  color before, even on 4.5. Widget checks with a stand-in helper; node
  tests for `Look.js`; five mutations.
- [x] **`barHidden` and `sessionLocked` on `OmarchyBarApi`** (4.6's
  `PluginBarApi`): Transom's hidden state, the scoped shell's lock flag.
  Widget checks; two mutations.
- [x] **The stacking workaround re-tested on Hyprland 0.57.2** (2026-12-12,
  the sealed `repro-clean.sh 9` from Cody's dotfiles): still broken, so
  `maximizedRaiseWorkaround` stays. omarchy#16241 and PR #16404 still open.
- [x] **"no widget called omarchy.…" warnings**: the catalogue can arrive in
  pieces (35 in one 4.6 session, none in the next). An unknown id is said
  once, and only 2 s after the catalogue first arrives. Widget checks; two
  mutations.
- [x] **R9, one fresh review of the 0.3.1 delta** (`f477417..e27b8dd`,
  `transom-review9-delta.md`, 2026-12-12). The #17761 fix holds. One high,
  checked by the author against Omarchy's `Bar.qml` and `PluginBarApi.qml`:
  - **R9-H1 Panels and the flyout took the wallpaper's color.** Omarchy's
    clear bar keeps `foreground` (the theme's, for panels on the theme's
    background) apart from `barForeground` (the answer, for the bar
    itself); Transom gave hosted widgets the answer for both, and its
    tray's flyout tinted icons with it: on a light wallpaper with a dark
    theme, panel text and flyout icons vanish. Fix: the same two colors
    (`Service.foreground`, `barForeground`), `iconTintFor(style, onCard)`,
    and `barForegroundInverse` for a count bubble's number (it vanished in
    its own bubble the same way).
  - R9-L3 an answer to an older question could still be applied: each
    answer now carries its question (`WallpaperSample`), a late one is
    dropped (`takeClearAnswer`) and a stored one counts only while its
    question is current (`clearNow`).
  - R9-L4b the watch now uses `$HOME/.local/state`, as Omarchy's bar does.
  - R9-L2 `sessionLocked`: Omarchy 4.6.1 sets it for "bar" plugins only, so
    it stays false for Transom; kept (passed on if Omarchy ever gives it),
    the claims corrected.
  - Claims: CLAUDE.md's status (0.3.1 not released yet), the stacking bug
    (re-tested, still there), the mist window "checked live" (not yet), the
    README's dock advice (`omarchy dock visibility off` also brings every
    minimized window back and turns Omarchy's minimize off), its file table.
  - Tests: the helper's exact arguments, worked out from Omarchy's own
    values; the watch's reach (a file elsewhere in Omarchy's state folder);
    a late answer; a change while the helper runs (asks again); back to
    clear after a change; the save cap with multi-byte text (bytes and
    units disagree); polling waits instead of fixed sleeps; the "nothing
    else ran" check takes only batched `getoption`s. Nine mutations; two
    dropped as equivalent (the "is clear" guards: `clearQuestion` is empty
    unless clear).
  - Accepted (as Omarchy's own): one answer for every screen, sized for the
    first monitor; a failed run leaves the theme's color until the next
    change.
- [x] **R10, a fresh review of R9's fixes** (`e27b8dd..603bb19`,
  `transom-review10-delta.md`). The two-color split is right on every
  surface. No high; one medium, checked by the author:
  - **R10-M1 After a quick trip through clear, a glassy or opaque bar drew
    in the wallpaper's color** (the reviewer reproduced it): R9 dropped the
    "is clear" guard as equivalent, but the 300 ms ask timer still fired
    with an empty question, and its answer matched the empty question of a
    bar that isn't clear. Fix: the timer never asks without a question;
    the guard is back where the colors are decided.
  - R10-L1 every wallpaper switch flashed the theme's color and dropped the
    mist until the new answer: the shown answer (`clearShown`) now stays
    while a bar that stayed clear asks again, as Omarchy's does.
  - R10-L2 icon shades went by the theme's bar color, not what's behind a
    clear bar: `AppIcon.backdrop`.
  - R10-L3 hosted widgets got a transparent `bar.background` on a clear bar
    (Omarchy gives the theme's): their panels' slider notches vanished.
  - R10-L4 the README said "as the top bar does": "much as".
  - Hover and selected fills follow the theme, as on Omarchy's bar: not
    changed.
  - Tests: the quick trip through clear; no flash at a switch; the flyout
    tint and the opaque branch of the inverse color (through the service);
    hosted widgets' background; icon shading; a shell that starts clear
    asks at once (the second Quickshell); `XDG_STATE_HOME` set apart from
    `~/.local/state` so the watch's path is tested; longer waits for
    "nothing asked". Eight mutations, two re-pointed. Redundant guards
    dropped rather than kept untested; `clear &&` where the colors are
    decided stays (its mutant is equivalent: leaving clear resets the
    shown answer).
  - Not covered: `Tasks.qml` and `Tray.qml` aren't loaded by any test, so
    their call sites of the two colors and the backdrop are checked by
    reading.
  - Found by the mutation run: the start-up ask in `Component.onCompleted`
    never ran under Omarchy (its host sets `shell` after creating the
    service, so the look turns clear afterwards and the change asks): taken
    out, and the second test Quickshell now hands its service the shell
    after creating it, as the host does.
- [x] **Hosted Omarchy widgets on 4.6, through the top bar's drawer**
  (found in the live check, 2026-12-14; design chosen by Cody; built
  2026-12-14). 4.6 builds a widget only when it's in its own bar's layout;
  elsewhere its catalogue entry has `component: null`, so Transom's hosted
  widgets that aren't also on the top bar were blank, silently.
  - `Hosting.js`: `topBarPlace` (on show, in the drawer, nowhere; two copies
    count as on show), `needsDrawer`, `rowNote`.
  - `Service.toggleOmarchyWidget`: ticked on, or ticked but blank, asks
    Omarchy to put it first in the drawer; unticked takes it out only if
    Transom put it there and the drawer has the only copy (first a list in
    transom.json, then, after the reviewer prediction below, a mark on the
    entry: P2). Where the top bar has a widget comes from the live
    `shell.barConfig`, not a file read.
  - `BarMenu.qml`: each row says which; a note under the rows says why while
    any isn't built; the main page's "Omarchy widgets" row counts the blank
    ones (Cody, 2026-12-14), so someone updating to 4.6 finds the page.
    Short row notes: the menu is about 40 characters wide.
  - `omarchy-shell transom widgets` has `drawer` and `blank`.
    `OmarchyWidget.qml`'s old `onCompleted` warning ran before its id was
    set, so never: taken out.
  - Unticking is safe for widgets with another kind (`omarchy.menu` is also
    the menu): Omarchy only drops the bar entry (`PluginRegistry.setEnabled`).
  - Accepted: a copy shows in the drawer, and a widget's shortcut opens the
    first copy.
  - Rejected: compiling Omarchy's widget files in Transom (works around 4.6's
    design and its scoping); only asking upstream (Cody doubts it'd land).
- [x] **R11, one fresh review of the drawer change** (`5b5b004..a7955b9`,
  `transom-review11-delta.md`, 2026-12-14; run against Omarchy's own
  registry code). Two mediums, both confirmed by the author in Omarchy's
  source and by a failing check:
  - **R11-M1 With a clone of the widget on the top bar, its row stuck on
    "blank, click to fix"** and nothing unticked it: Omarchy answers "ok"
    and does nothing. Now the row says "blank, not added" and a click takes
    it off. One state property (`notAdded`): nothing else can say "asked,
    and Omarchy didn't".
  - **R11-M2 The record changed before Omarchy had acted.** A failed untick
    left Transom's copy in the drawer, off the record; a tick that did
    nothing made a copy the user added later count as Transom's. Fix: the
    record is made from what the layout shows once the command is over.
  - R11-L1 a fast double click left a widget ticked and blank: a click that
    another one followed no longer asks for anything.
  - R11-L2 the "is blank" log line came during the tick that was fixing it,
    then never again: deleted (the menu's count and row say it).
  - R11-L3 claims corrected (README, rules 1 and 19, a comment).
  - R11-L4 a widget under a mistyped section of shell.json reads "top bar":
    accepted (a hand-edit typo; a list of Omarchy's sections here would go
    stale).
  - Tests: 7 of the reviewer's 14 mutants survived. The stand-in
    `omarchy-shell` now acts, refuses, fails or lands late, with Omarchy
    4.6's rule for what's built, and the checks click the real `BarMenu.qml`
    (never shown). All seven are covered, the last by the save each record
    follows (it reads the file afresh).
  - Cost: `Service.qml` about 20 lines more, one state property; the log
    line, its record and `OmarchyWidget`'s property gone.
- [x] Live check with the maintainer: the clear bar on a light and a busy
  wallpaper (the color, the mist; passed 2026-12-14); the drawer at
  `4c9a621` (passed 2026-12-15): "5 blank" on the menu, each fixed by its
  row, their panels open, Weather ticked into the drawer and out again, the
  clock (the user's) left in the drawer when unticked; no errors, no
  crashes, `transom.json` still 600. Seen in the log: at a shell exit, a
  "no widget called" line per hosted widget (Omarchy empties its catalogue
  first): log only, accepted.
- [x] **Predicting the reviewer on all of 0.3.1** (2026-12-15, at `78a2e98`:
  their comments on 40 issues fetched fresh, the plugin read whole; report
  in the session scratchpad, `predict-0.3.1.md`). The 0.3.0 Medium's fix
  holds. Built (each checked by the author in the reviewer's comments and
  Omarchy's source):
  - **P1 (likely Medium) A save could overwrite a hand edit** made between
    its read and its write: the reviewer's newest rule (#18192, #18281,
    #18327 → #18370, #18417; check-then-replace refused, only an atomic
    exchange passed). Now `src/write-swap` (`CappedWrite.qml`): the text on
    stdin, a private temp file beside the file, `mv --exchange`, the
    displaced file checked against the read's digest (`read-capped
    --digest`); another program's save swapped back and the change
    reapplied once; a version caught between two saves kept as
    `transom.json.conflict-<time>`; no exchange: nothing written; a write
    past its deadline isn't counted as saved. Replaces the writer
    `FileView`, the read-back and `read-capped --private` (the temp file's 0600 makes the
    file 0600).
  - **P2 (Medium/Low) What unticking removes wasn't proved Transom's**: an
    id list in transom.json (a synced file; a hand re-add fooled it;
    #17946, #16364, #18045, #18251). Now a mark on the entry itself
    (`setBarWidget <id> placedBy`, set once the layout shows it arrived);
    only a marked sole drawer copy is taken out. `drawerWidgets`, its
    second save and its bookkeeping are gone.
  - **P3 (likely Medium) Agents hosted**: each copy runs its own usage
    updates with its own settings, so a copy here asked every provider
    (#18161, the exact finding on Overherd). Never hosted
    (`Hosting.NOT_HOSTED`), not even typed in.
  - P4 README: "What it changes" names the top bar's layout and how;
    Uninstall unticks first; the conflict file; middle click asks a window
    to close.
  - P5 a clear bar samples only a still picture (JPEG, PNG, WebP by its
    bytes, at most 64 MB, by path) with ImageMagick's width, height and
    area limits (#15661); a video wallpaper keeps the theme's color.
  - P9 a lone surrogate in a value stayed raw in Qt's JSON.stringify and
    came back as U+FFFD: escaped (`Settings.toText`).
  - Accepted: P8 (a copy put on show between the check and Omarchy acting:
    no remove-by-section verb); the README's middle-click wording covers
    P10.
  - For Cody: GitHub's private vulnerability reporting is off on the repo;
    the reviewer asks for it before sending a confidential note.
- [x] **R12, a fresh review of those changes** (`78a2e98..5a55d01`,
  `transom-review12-delta.md`, 2026-12-15). No critical or high; the
  stdin path measured whole (250 KB of multibyte text through
  `Process.write`), the digest the same on both sides, every failure path
  closed. Fixed, each with a check:
  - **R12-M1 No sync before the swap**: Qt's `QSaveFile` synced before its
    rename, and the kernel's flush on a plain rename isn't in the exchange
    path, so a crash just after a click could leave the file empty with
    the old version gone. `sync -d` on the temp file first.
  - R12-L2 a read-only `transom.json` was rewritten (an exchange checks the
    folder, not the file): left alone now, as the old writer did.
  - R12-L3 a deadline stop just after the swap could leave a version in a
    hidden file: the helper ignores the stop from the swap until its check
    and clean-up are done; before the swap a stop removes the temp file.
  - R12-L4 `changeRetried` stayed set when a retried save ended another way:
    reset at every save's end (`saveDone`).
  - R12-L5 a link re-pointed, or a file turned into a link, during a save:
    the name must still lead where it did after the swap, and the
    displaced one must be a plain file, else it's swapped back.
  - R12-L6 a version kept between two other saves wasn't said, and a second
    in the same second was left hidden: exit 9, a notification, and the
    temp file's random part in the name.
  - Claims: the comments on the read-back and "another machine's"
    `shell.json`, rule 1 (temp and conflict files; the mark moves with the
    entry), the README's conflict wording and its "What it changes", the
    no-exchange message, the lone-surrogate comment, this plan's record
    text.
  - Tests: a stop before and after the swap, a FIFO, a read-only file, the
    sync before the exchange, a re-pointed link, a file turned into a link,
    two conflicts in one second (scripts); a kept copy said, the retry
    counted in the log, text beyond ASCII saved whole, the old read-back
    check renamed (widget). Twelve mutations.
  - Accepted: a kill (not the polite stop) mid-check; `CappedWrite`'s
    backstop and stale exits untested, as `CappedRead`'s; WebP and a
    FIFO wallpaper checked by reading.
- [x] Live check of `b23716f` with the maintainer (2026-12-15): saves
  through the exchange (the lock flipped twice; the leftover
  `drawerWidgets` key removed by a real save, nothing else changed), a
  hand edit (a key added as an editor saves) kept through two saves, Weather
  ticked into the drawer and marked, unticked and taken out by its mark, an
  unmarked drawer entry (Tailscale, the user's) left in place, Agents gone
  from the page; 0600 kept, no temporary or conflict file left, no errors,
  no crash.
- [x] **The full mutation check** on `b23716f` (272 entries, 2026-12-15
  to 16, in two parts around a charger break): 267 killed. Not killed, and
  what was done:
  - `swap-link-replaced` didn't parse (an empty `then`): re-planted.
  - `swap-stop-leaves-temp` looked equivalent (bash runs its EXIT trap on a
    TERM it doesn't trap, measured idle), so the trap was taken out; under
    load it isn't (below), and the trap is back.
  - `swap-pipe-swapped` was equivalent too (the check after the swap also
    catches a pipe), but the check before the swap stays: it never swaps a
    pipe or folder out even for a moment. The test now proves it (no `mv`
    runs for a pipe).
  - `agent-folder-unwatched` (older, surviving since the agent test began
    making the folder before the file): a fresh install's folder and file
    made together is now checked (the second test Quickshell).
  - `backstop-never-armed` (older, killed only when timing fell one way):
    the test's hang (12 s) ended inside the check's own window (about
    14 s); it's now 30 s.
- [x] Those five, and every `write-swap` entry, run again on `9db7ec4`
  (2026-12-16): 17 of 17 killed. With the 267 above (the rest of the code
  unchanged since), every one of the 271 entries is killed.
- [x] **The 2 s wait could save a click into a replaced file** (found by a
  side agent, 2026-12-17; fixed the same night). While changes waited for
  the quiet moment no save ran, so the watcher's reads were taken: a file
  replaced then (an editor's rename-save, `chezmoi apply`, a re-pointed
  link) became `viewFile`, and the waiting click was saved into it, the
  very thing the reviewer refused on Overherd (#18670); the read also hid
  the waiting click until it was saved. Now `takeUserRead`, while changes
  wait, drops them on a read of another file (`dropPending(movedError)`:
  said, the new file shown and untouched) and shows them on top of a read
  of the same file, present or missing (`withQueued`, shared with
  `saveDone`). Widget checks with the wait on (1.5 s): replaced by a new
  inode (on the old code: written into, nothing said), edited in place
  (shown, then saved on top), missing and read again (shown, then made).
  Mutations `wait-read-other-file-taken`, `wait-edits-hidden-by-read`,
  `wait-edits-hidden-missing`; `r4-failed-save-not-rolled-back` and
  `settingsread-only-on-ok` re-pointed. Seen while writing it: an earlier
  test reset (`rm` + `cp` + a click) is itself refused as another file,
  rightly; the new checks set up their own file.
- [x] Live check of `7a2fb0a` with the maintainer (2026-12-17 evening),
  each part checked against the files and the log: five lock clicks made
  three saves (one per burst), each replaced version kept, renamed (the
  first still had the old file's time), 7 kept copies in all, all 0600,
  no temporary or conflict file; drags of quick launch, a whole widget and
  the tray saved in two bursts, and the drop's frame looked right on all
  four (the taskbar's order lives in memory: by eye only); Weather ticked
  into the drawer and taken out by its mark, the five unmarked entries
  untouched; a ghost on workspace 5 (Kumiko's) left off the bar, matching
  Hyprland's list exactly (Quickshell 21 windows, Hyprland 20, the one
  extra marked, no real window marked). No Transom errors; no shell crash
  (a restart mid-check was another session's, by IPC).
- [ ] **Overnight 2026-12-17/18 (autonomous; the maintainer away; no push,
  no live deploy, his files untouched).** The log, kept current:
  - 19:20 R13 started at `90bd40f`: two fresh reviewers (safety and
    correctness of the save path and the ghost check; fit, cost and honesty
    of 0.3.1 and the whole plugin against the reviewer's newest rules),
    reports `~/Work/transom-review/transom-review13-{safety,fit}.md`.
  - 19:45 safety report in: the writer is Overherd 1.0.5's line for line
    (only the mode line differs); #17761, #18670 rounds 1 and 3, #18687 and
    section 8 hold. One Medium, nine Lows, each confirmed by the author in
    the code (M1, L2-L4 also reproduced by the reviewer in sealed runs).
    Fixed on branch `r13-fixes` (a worktree, so the fit reviewer's files
    stayed still), each check shown failing on `fcec66e` (9 failures, the
    259 other checks passing there):
    - [x] **R13-M1 After a drop, the binding was off**: `dropPending` set
      `viewFile = ""`, which both binding checks took as "anything goes",
      while the bar still showed the old file's last layout; a click in
      that moment (milliseconds; about 5 s after a read past its deadline)
      was saved into whatever file was there, even one put in place after
      the click. The #18670 round-2 shape. Now the binding never leaves:
      a drop with the new file's read in hand shows it at once and binds
      to it, one without keeps the old binding until the read, and `""`
      matches nothing (as Overherd's `diskFile`). Mutations
      `drop-unbinds`, `drop-read-not-shown`.
    - [x] R13-L1 a ghost's address reused by a real window (Quickshell
      revives the object) stayed hidden until a good check: `openwindow`
      now unmarks it and takes it out of a check in flight
      (`windowOpened`). Mutations `ghost-reopened-hidden`,
      `ghost-reopened-judged`; the call site on the event by reading.
    - [x] R13-L2 `saveRetried` survived a save lost to two slow reads, so
      later saves got no retry: reset at every save's end. Mutation
      `save-retry-leaks`.
    - [x] R13-L3 show, hide and changes before the first read acted on the
      defaults (`show` answered "shown" while the file said hidden):
      refused, saying why. Mutations `unread-saves`, `unread-shows`,
      `unread-hides`.
    - [x] R13-L4 a byte that isn't UTF-8 came back as U+FFFD and the next
      save wrote that: `read-capped` refuses such a file (exit 7,
      `notutf8`), a problem like any file that can't be read whole.
      Mutations `utf8-unchecked`, `utf8-state-unnamed`.
    - [x] R13-L8 a change lost to a file caught half-written at the save's
      read went unsaid once the editor finished: the lost change is said
      (`saveError`) whatever the problem, one path with the slow case.
      Mutation `save-problem-unsaid`.
    - [x] Claims: rule 19's drop (the binding), the kept copies' mode, the
      2 s wait also lost on a plugin reload (R13-L6), rule 23's UTF-8, the
      ghost check's reused addresses, the counts; the conflict notice says
      "beside the file it points to" for a link (R13-L9).
    - [x] Tests that proved less than they said: the "stopped after the
      swap" check now sends only the stop (what it proves) and says the
      kill comes a second later; the no-deletion check also fails on a
      `mv` that could rename over a name (mutation `swap-kept-mv-over`).
    - Accepted: R13-L5 (a watcher read started before a save, used after
      it: fails closed, a false "another file" under load; a read
      generation would add state for a rare, safe case); R13-L6 (no
      handoff of waiting changes across a reload: said instead; the
      maintainer chose the batching); R13-L7 (kept copies keep the mode the
      file had: no new exposure, the same text was at the path with that
      mode); R13-L9 (the writer limits the reviewer accepted on Overherd).
    - Weight: `Service.qml` +31/-10 code lines, `read-capped` and
      `CappedRead` +1 each; about seven new branches (three read guards,
      the drop's read, the UTF-8 check, the ghost unmark); no new state
      field or flag (one constant message), and the `viewFile = ""` state
      gone.
    - Also: three DragSettle mutations (`settle-not-held`,
      `settle-offset-zero`, `settle-never-eases`), asked for in Overherd's
      note. Tests: node 157, scripts 78, widget 268; 304 mutations.
    - Before the re-target, still: the README committed (the working
      tree's has the kept copies and the `rm` line; the committed one is
      0.3.0's), after the maintainer's look.
  - 2026-12-17 ~20:00 the night stopped (the laptop powered down); resumed
    2026-12-19 20:30. The fit report was written (its own last mutants
    unfinished: 5 of 12 killed). The maintainer's calls on resuming:
    hosting goes to Omarchy's own widgets only; aim for re-targeting
    #17761 on Monday 2026-12-21, before its 7 days' silence (~22:00 his
    time), with a one-line holding note drafted for him if that's at risk.
  - Fit report (`transom-review13-fit.md`): its M3 is the safety review's
    M1 (fixed). Fixed on `r13-fixes`, each with a check (shown failing by
    its mutation, the shader one by hand):
    - [x] **R13-F-M1 A compiled shader with no build provenance** (the
      reviewer's Medium on #18457 and #18560, both closed after this same
      fix): `dev/shader-check` refuses any qsb but 6.12.1 and fails unless
      a fresh build of `tint.frag` is the shipped file byte for byte (it
      is: the build is the same from any folder); `tests/scripts.test.sh`
      runs it where that qsb is installed, and `.github/workflows/shader.yml`
      on every push, in a pinned Arch image (digest checked) with
      qt6-shadertools 6.12.1-1 from the Arch Linux Archive's 2026-12-15
      snapshot (checked), `actions/checkout` pinned by its commit
      (checked). The repo's first CI.
    - [x] **R13-F-M2 The wallpaper was checked by path, then handed on by
      path** (#18680 almost word for word): opened once, every check on
      that descriptor, and Omarchy's helper handed `/dev/fd/3` (ImageMagick
      and the helper take it: checked against the real helper). A first
      look at the path stays, so a pipe is never opened. Mutations
      `wallpaper-checked-not-handed`, `wallpaper-pipe-opened`; two
      re-pointed.
    - [x] **R13-F-M4 Other plugins' widgets hosted with Transom's scoped
      shell**, and through it Transom's own service (#18513, two Mediums):
      Omarchy's own only (the maintainer, 2026-12-19). `canHost` checks
      `metadata.firstParty`; `menuList`'s own check folded into it
      (`third-party-in-menu` dropped; `hosting-third-party` plants the
      same). With only Omarchy's own code reaching the facade, its writable
      `moduleName` gives nothing that code doesn't have on its own bar.
    - [x] **R13-F-M5 After an update from 0.3.0, every save said it failed**
      until the shell restarts (0.3.0's QML still running asks `read-capped
      --private`, which 0.3.1 refused): the flag is taken again, and means
      nothing. Mutation `private-flag-refused`. The README says to restart
      the shell after updating.
    - [x] R13-F-L1 a hosted widget couldn't remove a key from its settings
      (Elsewhen's home city): its save is its whole settings, as on
      Omarchy's bar, Transom's `enabled` kept. Mutation `hosted-save-merges`.
    - [x] R13-F-L4 a lost save was shown as "changes paused": said apart
      (the menu row, the dropdown). Mutation `lost-save-said-paused`.
    - [x] R13-F-L7 `read-capped` re-checks the type on the descriptor it
      opened (by reading: the swap can't be timed in a test).
    - [x] Survivors of the reviewer's own mutations, each now killed by a
      new check: the identity from the descriptor read
      (`read-identity-by-path`), a real dotfile-manager adoption mid-save
      (`swap-adopted-link-accepted`; the old check linked to another file,
      which the identity check refused anyway), 3-byte text in the cap's
      shortcut band (`overcap-shortcut`), U+0800 (`utf8-boundary`), a
      missing file bound to its folder end to end
      (`missing-folder-identity-dropped`), and `saved-identity-dropped`
      (killed now that `""` matches nothing).
    - README (on disk, for the maintainer's look): the kept copies in "What
      it changes" (F-L5), the 2 s wait lost on a reload (F-L3), restart the
      shell after updating (F-M5), hosted copies of a widget like Weather
      run on their own (F-L2), kept copies in a dotfiles repo (F-L8), the
      shader's build and check (F-M1), Omarchy's widgets only (F-M4).
    - Accepted: F-L6 (0600 on every save: the maintainer's rule), D1 (the
      helper-run logic hand-rolled six times; one `Run.qml` would be the
      redesign, not for 0.3.1), D2 (the save's state spread out: the drop
      now shows its read through the one path that shows reads), D3
      (toggles back to default two ways), D4 (a stream of window events
      postpones the ghost check: a ghost waits longer).
  - 2026-12-19 20:50 `r13-fixes` merged into `v0.3.1`; R14 started at that
    commit: two fresh reviewers, reports
    `~/Work/transom-review/transom-review14-{safety,fit}.md`; the round's
    35 mutants running from a frozen clone meanwhile.
  - 21:20 R14 safety report in: **no critical, high or medium** (the stop
    rule met for this half). The writer still Overherd 1.0.5's line for
    line; the controller drops on "moved" and "kept", retries only
    "changed", once; the ghost check and the wallpaper hold. Eight Lows,
    each checked by the author; fixed on branch `r14-fixes` (the worktree
    again), each check failing by its mutation:
    - [x] R14-L1 (in R13's own new code) glibc's UTF-8 decoder takes bytes
      past U+10FFFF and 5-byte forms, which Qt turns into U+FFFD: the check
      converts to UTF-32, which refuses every malformed form (checked: past
      U+10FFFF, 5 bytes, a surrogate, overlong). Mutation
      `utf8-decoder-lenient`.
    - [x] R14-L3 two slow first reads left the bar on the safe defaults
      until a click: once a watcher's slow or unreadable read has counted,
      the file is read again up to three times, 5 s apart. One new state
      field, `readRecoveries`: `readRetried` is a yes/no for the one retry
      and can't count. Mutation `read-never-recovers`.
    - [x] R14-L6 a drop with no read in hand on a bar that showed no file
      showed an older file's layout until the read: the defaults. Mutation
      `drop-shows-old-file`.
    - [x] R14-L7 the writer was killed a second after its stop; Overherd's
      accepted wrapper gives three: `timeout -k 3 5`. Mutation
      `writer-killed-early`.
    - [x] Claims: rule 19 (the recovery, the drop's display, a first read
      too slow twice), the lone-surrogate comments (Qt drops one; none
      reaches the count).
    - Accepted: R14-L2 (a problem read during the wait, then the file fine
      again: the click is shown again and saved on top, as an in-place
      edit is by design); R14-L4 (a write past its deadline that landed:
      the next click drops as "another file", fails closed); R14-L5 (a
      kept or conflict rename that fails leaves the version under the
      temporary name and the save counts as saved: Overherd 1.0.5's
      accepted writer does the same, and Transom's stays identical to it;
      Tracery reports the location, a change for both writers together
      later if the reviewer asks); R14-L8 (the writer limits accepted on
      Overherd); the nits (`write()`'s return, `--no-copy`).
    - Tests: scripts 82, widget 277; 319 mutations.
  - 22:00 R14 fit report in (`transom-review14-fit.md`): **no critical or
    high**; every marketplace grep clean. Five Lows the reviewer has given
    a Medium elsewhere, each checked by the author against the reviewer's
    own words; fixed on `r14-fixes`, each with a check (failing by its
    mutation):
    - [x] **R14-F1 The drawer's mark was asked for and never checked**
      (#18919, posted that day: a change committed before its recovery
      record): judged from the layout once the command is over, asked once
      more, then said in a notification (unticking couldn't take it out).
      The `omarchy-shell` stand-in has a "markfails" answer now. Mutations
      `drawer-mark-unchecked`, `drawer-mark-not-retried`; one re-pointed.
    - [x] **R14-F2 A file 0.3.0 wrote past 256 KB was refused for good**
      (#18530): read up to 1 MB, saved only up to 256 KB, so it shows and a
      change says it would be too big. Mutation `read-cap-as-save-cap`.
    - [x] **R14-F3 An upgraded file stayed readable by others until a save,
      and that save kept the readable version** (#18692, word for word): a
      read of text Transom didn't write makes the file private then. No
      change to `write-swap` (still Overherd's). Mutation
      `private-on-read-skipped`.
    - [x] **R14-F4 Tray menus uncapped** (#18538): at most 200 entries of a
      level drawn (a "more not shown" row) and 8 levels entered
      (`TrayModel.menuRows`, node-tested). Mutation `tray-menu-uncapped`.
    - [x] **R14-F11 Show desktop released its record on "the command ran"**
      (#18739): only the windows the list shows back a moment later; one
      Hyprland didn't move stays recorded. One new property (`pruneFor`,
      the restore waiting to be judged; the record itself can't say which
      restore it belongs to). Mutation `sd-record-released-unchecked`; one
      re-pointed; three checks given their restored windows.
    - [x] R14-F9 `minimize` read the window list uncapped and took a failed
      read for "no old tags": capped at 4 MB under one deadline, and a list
      it can't read tags and moves nothing. Mutation
      `minimize-failed-list-taken`.
    - [x] R14-F10 a lost save was notified as "the settings file has a
      problem … can't be saved": its own notification; a slow read says it
      will be tried again (the retries are R14-L3's). Mutation
      `lost-save-notified-as-file-problem`.
    - [x] R14-F7 the workflow moved to the 12-01 snapshot (the combination
      that ran green for Bar contrast: no keyring step needed so soon after
      the base image). The re-target waits for its first run, on the
      pushed commit (#18878 asks for the run itself): in "Releasing".
    - [x] Survivors of the reviewer's mutants, now killed: a file removed
      before the exchange and one made before the link both say "another
      file" (`swap-gone-said-noswap`, `swap-made-said-failed`); a hosted
      widget can't save another's entry (`hosted-save-any-entry`); the
      `now` path writes at once (`now-ignored`). `read-capped`'s second
      type check stays by reading (the swap can't be timed); listed as not
      covered.
    - [x] Claims: `tint.frag`'s header gives the pinned qsb; DragSettle's
      comment lost its history. README (on disk, for the maintainer): the
      wallpaper hand-off, the stacking re-test, 4.6's minimize, ghosts,
      privacy.
    - Accepted: F5 (the batching's loss on a reload: said), F8 (the helper
      runs written five ways and the save's state: one `Run.qml` is the
      redesign, not for 0.3.1), the nits (keyboard in the bottom bar's
      menus, the widget's service lookup polling, CaptureCache's growth, a
      clean-up lost on a reload, the harness's theme link, the plan's
      length: trimmed at the release). The commit author's address is the
      one main has always carried (the maintainer's to decide).
    - Weight of R14 (both halves): `Service.qml` about +60 code lines,
      `ShowDesktop.qml` +20, `TrayModel.js` +10, `minimize` +6; new state:
      `readRecoveries`, `pruneFor`, `configReadCap` (a constant); flags
      added: none.
    - Tests: node 158, scripts 85, widget 285; 330 mutations.
  - 22:55 the full mutation run started (two workers), then stopped at
    23:55: R15 needed code changes, so it couldn't be the final commit's.
  - 23:50 R15, one fresh reviewer on R14's delta (`8ca8d98..391a9ad`,
    `transom-review15-delta.md`): **one High and three Mediums, all in R14's
    own new code**, each checked by the author; fixed on `r15-fixes`, each
    with a check (failing by its mutation, the tray's by an offscreen
    measurement):
    - [x] **R15-D1 (High) The chmod on read looped while the file had a
      problem**: `applyUserText` says true for every read of a broken file,
      and a chmod that changes nothing still makes a change event the
      watcher reads again (the reviewer saw 78 alternating runs in the
      mutation run's own widget test). Now `read-capped --private` makes
      the descriptor it read private, and only when group or other bits
      are set: no event for a private file, no loop, and it's the very file
      read (R15-L4 too). The runner's `chmod` and its allowance in "nothing
      else ran" are gone. Mutations `private-always`, `read-private-not-asked`;
      one re-pointed.
    - [x] **R15-D2 The tray cap made a filling menu quadratic**: a JS array
      of capped rows rebuilt every row at each entry the app added (20,100
      rows for 200 entries, about 2 s on the main thread). Back to
      Quickshell's list model, each delegate a Loader that makes a row only
      for the first 200: measured offscreen, 1,000 entries one at a time
      make 200 rows in 86 ms, sized right after layout. `menuRows` is gone
      (`tray-menu-uncapped` with it); the call site stays by reading.
    - [x] **R15-D3 A file over 256 KB whose next save fits was "changing"**:
      the writer checked the version it replaces only up to the 256 KB it
      was given. It gets the read cap; the save cap is kept before any
      write (`overCap`). Mutation `write-cap-as-save-cap`.
    - [x] **R15-D4 The writer's kill never came**: with `bash -c` between,
      the shell died at the stop and `timeout` never sent the kill, so
      R14-L7 did nothing. The writer now runs directly under `timeout -k 3
      5` (Overherd's shape); its one line of output is its own (marked
      `output-capped:` for the static check). A static check and a stand-in
      that ignores the stop (killed by 4 s). Mutations `writer-behind-shell`;
      `writer-killed-early` re-pointed (testable now).
    - [x] R15-L1 `minimize`'s fixture told its guards apart only together:
      three answers now (failed, failed after a whole list, cut with exit
      0), and a mutation per guard.
    - [x] R15-L2 show desktop's pending prune was one slot: one per
      workspace. Mutation `sd-prune-one-slot`; one re-pointed.
    - [x] R15-L5 the slow-read notification says how often it reads again.
    - [x] Claims: rule 19's kill (true now), rule 23's "a change says it
      would be too big" (only one that would leave it over), the tray's "a
      huge menu can't stall"; `drop-unbinds` wasn't quite "equivalent"
      (corrected above).
    - Accepted: R15-L3 (a reload between the drawer's put and its mark
      leaves it unmarked and unsaid: Omarchy has no put-with-a-mark, the
      window is a moment, and the README says how to remove it); a mark
      that lands after its second deadline gets the "isn't marked" notice
      though it is (rare, and the notice says what to do); the depth cap
      refuses the 9th submenu with a log line only.
    - Tests: node 158, scripts 88, widget 288 (about 7 min a run); 336
      mutations.
  - 23:48 the full mutation run started at `10bb9d6` (two workers); stopped
    at 00:40 for R16's fixes (19 verdicts in: 18 killed, `own-widget-hostable`
    survived, below).
  - 00:40 R16, one fresh reviewer on R15's delta (`391a9ad..10bb9d6`,
    `transom-review16-delta.md`): **no critical or high** (the stop rule
    met), one Medium, three Lows, each checked by the author; fixed on
    `r16-fixes`:
    - [x] **R16-M1 The tray still made a delegate per entry**: Quickshell
      adds a menu's entries one at a time and a Repeater's cost per insert
      grows with the list (10,000 entries 7.6 s, measured by the
      reviewer). Now a plain list of at most 200 entries
      (`TrayModel.shownEntries`, node-tested), worked out once a burst has
      landed (`Qt.callLater`): measured offscreen, 50,000 entries added one
      at a time make 200 rows in 95 ms. Mutation `tray-menu-uncapped`.
    - [x] R16-L2 the read could still loop where a chmod is taken and
      ignored (vfat, CIFS, some FUSE): only the first read after a start
      and every save's read make the file private; the watcher's later
      reads don't. The save's read makes it private before the version it
      replaces is kept, so a kept version is private (checked: a save over
      a 644 file leaves both 600); the first read's checked at start.
    - [x] R16-L3 show desktop's "a click since" was global: counted per
      workspace (`clicksOn`). Mutation `sd-clicks-global`; two re-pointed.
    - [x] R16-L4 a save killed mid-write (a disk stalled past the deadline
      and the kill) can leave its temporary file: said (rule 1, the
      README, next to the `rm` line). The trade for a writer that can't
      outlive its deadline.
    - [x] Tests: `--private` on 640, 660, 604 and 700 (`private-group-left`:
      the reviewer's `*0)` survived on 644 alone); the output-cap check
      takes only `head -c` or an `output-capped:` marker (a comment naming
      `read-capped` passed it before); the writer's shape check says it's a
      shape shown with a stand-in; `writer-behind-shell` plants a shell
      that can't hand its place to the writer (`bash -c '"$@"'` does, and
      was equivalent).
    - [x] `own-widget-hostable` was equivalent since R13-F-M4 (Transom's
      own widget isn't Omarchy's, so never hosted): the redundant clause
      and the entry are gone.
    - Claims: rule 20's output caps, rule 24's per-workspace clicks, the
      tray (no "at most that many" for a delegate per entry), the node
      count (158).
    - Tests: node 158, scripts 89, widget 290 (about 7 min a run); 338
      mutations.
  - 2026-12-20 00:28 the full mutation run on `08719c6` (the final code),
    two workers. Worker B (169) ended 11:21: 164 killed, 5 survived; worker
    A's first 164: 162 killed, 1 survived, 1 BROKEN. Each looked at:
    - `r3-minimize-no-deadline`: R14 moved the window-list reads under
      their own deadline (`hq`), and the hang the test made was in that
      read only, so `hc`'s deadline went untested: an "active window" that
      never answers now (given up at that call's deadline, the given window
      still minimized).
    - `sd-record-cleared-early`, `sd-late-answer-undoes-click`: R14 and R16
      made the restore answer's own checks redundant (the prune trusts the
      window list and checks "a click since" itself). The answer's checks
      are gone (its `ok` unused), `sd-record-cleared-early` dropped, the
      other re-pointed to the prune's check.
    - `moved-retried`: two defenses (a retry's own read would see another
      file and drop the click), but the reviewer asked for "never
      retried": the re-pointed-link check now also asserts no retry was
      tried.
    - `agent-folder-unwatched` and `ghost-check-not-again`: each check's
      timing let the code under test off (the file landing after the watch
      was set; the first window check done before the second was asked).
      Made deterministic: the folder moved into place with its file; a
      slow first answer (and the repeat's result is what Quickshell lists
      then, none in the harness).
    - `read-missing-no-folder` BROKEN: its removal left an empty `then`;
      it plants `:` now.
  - 11:43-14:09 the rerun on `3fe3582` of every entry in show desktop, the
    ghost and agent-file entries, and the survivors (29; the charger went
    at 11:56 and the run waited for it, resuming at 12:42): 28 killed;
    `sd-late-answer-undoes-click` survived, its check reading the record
    before the judging it guards had run (300 ms later): it waits now,
    and kills it.
  - [x] **The full mutation check on the final code: all 337 killed**
    (331 in the full run on `08719c6`; every entry the fixes since touched,
    rerun and killed). Tests: node 158, scripts 90, widget 291.
  - [x] **Final live check of `c1ed8eb` with the maintainer** (2026-12-20
    17:33-17:37), each part checked against the log and the files: a tray
    app's menu opened (a submenu and back, an entry chosen); Weather
    ticked into the drawer and taken out by its mark on untick, no "isn't
    marked", the twelve drawer entries untouched; show desktop minimized
    three windows (320 ms) and brought them back; six saves made six kept
    copies, all 0600 as the file, nothing stray; a clear bar on a
    wallpaper switch, then opaque again. No Transom errors, no crash.
  - Known, for a later release: a QML "binding loop" warning on the drawer
    note's `height` (`BarMenu.qml`, `height: visible ? implicitHeight + …`),
    logged when the Omarchy widgets page opens, there since the note came
    in (`1ec8e2f`). Harmless (the note lays out right); not reproduced
    offscreen, in the harness or a plain Qt probe, so a fix can't be shown
    yet (likely: `bottomPadding` instead of the height, the menu's column
    skipping a hidden row anyway). A widget-test check now fails on any
    binding loop in Transom's own files the harness does lay out.
  - 22:50 the round's targeted mutants (R13's, stopped once R14's fixes
    made the full run due): 15 killed, 3 TIMEOUT (the widget suite now
    runs near `mutate.js`'s 6 min limit under load), and `drop-unbinds`
    survived: not caught by any check since R13, as `""` matches nothing,
    so clearing the binding at a drop drops a click made before the new
    file shows, as keeping it does (it differs only when the old file is
    read again: kept, the click is saved there, which is right). The R13-M1
    bug needed both halves, and each holds alone now. Dropped. `mutate.js`: a suite limit of 15 min, and it
    stops at the first suite that fails (a JS or shell mutant no longer
    waits for the widget test).
- [ ] A fresh adversarial review of the whole save path and the ghost
  check against the reviewer's findings word for word (Overherd's process
  note: its last finding was in the fix's own new code), before
  re-targeting #17761.
- [ ] The full mutation check on the final commit (about 290 entries).
- [x] A note for Latch's session on ghost windows (2026-12-16,
  `!scratch/testfixes/4.6 fixes/latch.md`, last section; Latch's Alt+Tab
  list comes from Hyprland's Lua, only its Workspaces view reads
  Quickshell's list), with the live validation added 2026-12-17.
- [ ] The #17761 reply draft (`~/Work/transom-review/reply-17761-0.3.1.md`)
  updated: kept versions, exit 10 never retried, the folder binding,
  batching, output only after a clean exit.
- [x] **The drop's frame (drag jiggle)**: built 2026-12-17,
  `ui/DragSettle.qml` (Trill's fix, a7ccf3f) in the taskbar, quick launch,
  the tray and the bar's widget drag; the component checked in the widget
  test, the frame itself only live. Cody chose it for 0.3.1.
- [x] **The save brought in line with Overherd 1.0.5, as the reviewer
  accepted it** (2026-12-17; Overherd's notes in
  `!scratch/testfixes/4.6 fixes/transom.md`). Overherd's settings writer
  is Transom's `write-swap`; the reviewer took it through three more
  Mediums on #18670 (a "moved" save retried onto the new file; a kept copy
  deleted after a check at one instant; then never delete) before
  approving it. `write-swap` is now that accepted writer (Transom keeps
  0600): exit 10 "another file" apart from 7 "same file, other bytes", a
  missing file bound to its folder, every replaced version kept beside the
  file, never deleted (`.transom.json.kept-*`; the README's `rm` line:
  Cody's choice), exit 9 never retried. The service binds a click to the
  file shown (`viewFile`), drops every pending change on "another file",
  and saves after a 2 s quiet moment (Cody's choice, so a burst of clicks
  leaves one kept version; the drawer and the editor write at once). Also,
  from section 8 of the plugin skill's marketplace digest: output used only
  after a clean exit (the thumbnail privacy check acted on a printed
  "false" before the exit status, and quick launch's lookups), and every
  capped pipeline with `pipefail` (the wallpaper sampler had none). Static
  checks for both, and for no deletion after the swap. Each new check
  shown failing on the old code.
- [x] **Ghost windows** (Cody saw one live, 2026-12-16: a Google Messages
  web app opened and closed within a moment kept its button for good).
  Quickshell's refresh never removes a window, events re-create closed
  ones, and `openwindow` on Kumiko's renamed workspace 5 is dropped (read
  in its source; platform facts). Transom now asks Hyprland's own list
  after a burst of window events and leaves out what it doesn't have
  (option B; option A, Quickshell's Wayland handle, could hide real
  windows: chosen by the author, Cody deferred). Measured: 20 windows,
  21 KB, 20 ms; on the live data it found exactly the ghost. Upstream:
  Cody won't report to Quickshell. Next: a note for Latch's session
  (its Alt+Tab reads the same list).
- [x] **A save could write over a different file holding the same bytes**
  (2026-12-16; the marketplace reviewer's Medium on Overherd 1.0.2,
  #18670, whose writer is Transom's `write-swap` copied; passed on by
  Overherd's session, reproduced here: both cases exited 0). A link
  re-pointed between the read and the write to a file with the same bytes
  had that file written; so did a file replaced by an identical copy. Now
  the read gives the file's identity with its digest
  (`<sha256>@<dev>:<inode>`, from the descriptor it read) and `write-swap`
  refuses another file before the swap and after it (Overherd's fix,
  `304a2e7`, adapted). Seven checks, each failing on the old helper; three
  mutations.
- [x] **The stop trap in write-swap is needed after all** (2026-12-16): a
  mutation run's baseline failed during a shell restart, then the "stopped
  before the swap" check failed under full CPU load. Without `trap 'exit 6'
  TERM INT HUP`, 3 of 3 loaded runs left the temp file; with it, 0 of 6.
  Likely why: GNU `timeout` signals the script, then its process group, and
  under load bash can act on the first and be killed by the second before
  its EXIT trap removes the file. So the "equivalent" mutant above was
  equivalent only on an idle machine: `write-swap` is back as reviewed at
  `b23716f`, and that mutant is dropped (no plain run can kill it; the
  measurement is the reason the trap stays). The stop checks also no longer
  time a real `sync` (seconds on a busy disk) and have 2 s of room.
- [x] **"Transom settings…" opened nothing on Omarchy 4.6** (found by the
  maintainer, 2026-12-16): it ran `omarchy launch config editor`, a
  launcher 4.6 removed, detached, so the error went unseen. Now
  `omarchy-launch-editor <path>` as an argument list (in 4.5 and 4.6). A
  static check fails on any Omarchy command in the code that the installed
  Omarchy lacks (it named this one on the old code); a widget check opens
  the file through a stand-in; one mutation. Every other command checked:
  all still there.
- [ ] Release 0.3.1, the target commit of #17761 updated, the reply (a
  holding reply went out 2026-12-14: requests close after 7 days' silence).

## 0.2.1 (released 2026-12-05, no verification request: see 0.3.0)

R5 met the strict-review stopping rule (no critical or high; the full
mutation check killed 115 of 115, 2026-11-27); after the crash fix, the
sealed harness and the move into `src/`, the full check killed 126 of 126
(2026-12-05, at `f2ec5c7`).

- [x] **Theme icons load on the main thread** (crash, high). The shell
  crashed 10 times on the maintainer's machine (Nov 26 to Dec 2), each
  within a second of a window opening. Transom's asynchronous
  `image://icon` Images (`ui/AppIcon.qml` x2, `ui/MenuItemRow.qml`) ran
  Quickshell's icon provider on Qt's loader thread while another plugin's
  synchronous icons (Kumiko's workspace strip) and every
  `Quickshell.iconPath(name, true)` used Qt's icon cache, which has no
  lock, on the main thread. Reproduced outside the shell: mixed threads
  crashed 3 runs of 9, all on the main thread 0 of 8. The cause was a
  false platform fact written in R3/R4 ("the icon provider draws on the
  main thread; `asynchronous` doesn't apply"): on Wayland it runs where
  the Image loads. Cody decided (2026-12-02): theme icons synchronous,
  `file://` asynchronous; the tray icon's app folder (`?path=`) stays the
  documented known limit, now read synchronously like every theme icon
  (as Omarchy's tray does; menu icons stay theme names only, R4-M2); in
  0.2.1; installed on his machine once the tests pass. Fix: each Image
  binds `asynchronous: !String(source).startsWith("image://")` to its own
  source (rule 22). Found while testing it: an `image://` candidate that
  fails synchronously (a provider other than the icon one) failed inside
  the source change, and AppIcon's step to the next candidate was then a
  binding loop that kept the failed one; the step now runs after the load
  (`AppIcon.skip`, via `Qt.callLater`, only if the failed one still
  shows). Tests: `tests/check-async-icons.py` in `scripts.test.sh`; the
  widget test loads the real AppIcon and MenuItemRow with icons of its own
  (theme icons ready in the call that sets them, files still loading, a
  `?path=` tray icon, both fallbacks, a list changed before the late
  step). Seven mutations (`icon-thread-*`, `icon-fallback-inside-load`,
  `icon-skip-unguarded`), all killed: the static check catches a plain
  `asynchronous: true`, the load checks catch what a marker would hide.
- [x] **The widget test sat on the desktop's session bus** (test
  isolation, medium; an audit of every test rig on the maintainer's
  machine, 2026-12-03). `tests/widget.test.sh` gave its Quickshell a
  scratch HOME but the caller's D-Bus and display: the real
  `Service.qml`'s SystemTray joined the desktop's session as a second tray
  host (seeing the real tray apps' items), Qt connected to the real portals
  and accessibility bus, and a gtk3 platform theme held a connection to the
  real compositor. Nothing checked it. Fixed: a private bus that can start
  nothing (`tests/sealed.sh`, `tests/nested-bus.conf`, from the
  omarchy-plugin skill's template), `WAYLAND_DISPLAY`, `DISPLAY` and
  `QT_QPA_PLATFORMTHEME` unset, `qs ipc --any-display`, and four checks at
  the end read the seals back from the running process (bus, HOME and XDG
  folders, and the four variables gone). Mutations
  `widget-test-off-its-bus` (planted as a dead address: a mutant must
  never put the test back on the real bus, which a first version did) and
  `widget-test-keeps-display`, both killed. Test-only; no check needed
  anything from the real session. A fresh review of this and the icon fix
  (2026-12-05) found no critical or high; fixed from it: the bus mutation,
  the variables check, a failing fixture for `check-async-icons.py`, the
  bus guard's missing `<include>`, the trap set before the bus starts.
  Left for Cody: the tray icon's folder read now on the main thread (a
  pipe there would hang the shell rather than the loader: decision 1's
  known limit), and the static check's blind spots (namespaced types,
  `file://` anywhere in a source), which belong in the shared skill check.
- [x] **A short repo root** (Cody, 2026-12-05; the go-public skill's rule
  from 2026-11-27, which 0.2.0 predates). 32 entries at the root put the
  README under a long scroll on GitHub. The code moved into `src/`
  (`git mv`; the manifest's entry points are `src/Service.qml` and
  `src/BarWidget.qml`); `minimize` stays at the top, since users' Super+M
  lines point at it, so `Service.pluginDir` is the plugin's folder, one up
  from the QML. 14 entries now. A node test checks each entry point exists
  and stays inside the plugin's folder; the widget test checks the
  minimize command names the script where it is (mutation
  `plugin-dir-is-src`, killed); mutation paths moved; checked live in the
  real shell.
- [x] Release: notes with Cody, ff main, tag, GitHub release. The
  `[Verify]` moved to 0.3.0.

### R4. Redesigns, then the fourth strict review

The strict-review skill's rule: an area with findings three rounds running
gets a redesign, not another patch. Two areas qualified after R3.

- [x] **Settings file: decided at the moment of saving** (Cody, 2026-11-25).
  R1-H4, R2-M1 and R3-5 were each a path that left memory out of step with
  the file, and the next click wrote memory out. Now every change goes
  through `saveChange`: the file read afresh (missing, unreadable or
  broken, said at once by a FileView of its own), plus the one change;
  memory only mirrors the file. `refreshFromDisk`, `saveLayout`'s
  flag-gate and `diskText` are gone. Tested: every R1/R2/R3 settings check
  still passes; new checks for a broken file the watcher never saw and for
  no file at all; the unreadable-file check now uses a write-only file
  (with a locked one, a wrong save failed harmlessly and proved nothing).
  Two new mutations, four repointed. Behaviour is the same as before for
  every case we know; what changed is that the rule no longer depends on
  other paths setting a flag.
- [x] **Tray left click: the app through its launcher** (Cody, 2026-11-25).
  Measured first, on the maintainer's tray (Chrome, Claude, Superwhisper,
  omacal): the launcher route picked the same windows as the process route
  for every icon with windows. The measurement also found a bug in 0.2.0:
  the launch fallback used Quickshell's `heuristicLookup`, which matches ids
  only, so Chrome's and Claude's icons found no launcher, and with no
  window open a click showed the menu instead of starting the app (the
  README said otherwise). And `tray-window`'s "menu only" answer was read
  by nothing. Now `TrayModel.findEntry` finds the launcher (id, window
  class, display name, the id's last part), `appClasses` and `appView` take
  the app's windows from Hyprland's window list in the shell; exact classes
  only (a "contains" match would let Steam's icon find a game), never a web
  app's window. `tray-window` and its D-Bus, process-tree, hover, staleness
  and failure handling are gone. Tested in node with the maintainer's real
  launchers and windows as fixtures (five mutations); the click wiring in
  Tray.qml by reading and live. Trade-off, accepted: an app whose launcher
  names no class its windows use is started rather than focused (most apps
  are single-instance; `nativeClick` is the escape hatch).
- [x] **R4 strict review** of everything since R2, on the code we keep
  (2026-11-26): two fresh reviewers, `transom-review4-{safety,fit}.md` in
  the maintainer's review folder. No critical or high. Every finding below
  checked by the author before fixing (Quickshell's source, the installed
  launchers, Tracery's notes); the fit reviewer's own mutants: 3 of 19
  killed in the behaviour changed since R2.

**R4 findings** (S = safety report, F = fit report; Cody chose, 2026-11-26)

- [x] **R4-M1 Two saves in one write lose the first** (S F1, F F2;
  reproduced 3 in 10). Quickshell writes in the background and a newer
  write cancels a queued one; the redesigned save re-reads the file, so a
  second save read the old text. A regression from the settings redesign.
  Fix: blocking writes. Test: two changes in one tick.
- [x] **R4-M2 A tray menu icon can freeze the shell** (S F2). Quickshell's
  `image://icon/<name>?path=<the app's folder>` falls back to reading
  `<folder>/<name>`, on the UI thread for a synchronous Image; a pipe there
  hangs it. (This entry first said a pixmap provider ignores
  `asynchronous`. Wrong on Wayland: 0.2.1's crash fix.) The R3 test pinned
  the bypass. Fix: menu icons by theme name only. The tray icon itself has the same
  exposure (the tray protocol's own icon folder), as Omarchy's tray does:
  kept, documented.
- [x] **R4-M3 An Omarchy web-app launcher wins over the native app** (S F3):
  Omarchy ships `Discord.desktop` (a web app); with native Discord a click
  could open the web app. Fix: web-app launchers only when nothing else
  matches; fixtures with Omarchy's web-app entries.
- [x] **R4-L1 The bar menu can't scroll** (F F3): about 672 px tall; off a
  720 px screen with one extra row. Fix: the menu card scrolls when taller
  than the screen (every menu).
- [x] **R4-L2 Hyprland's 1023-byte read** (S nit, F nit): the restore
  request grows with the window count. Fix: pad by a space (Tracery's rule).
- [x] **R4-L3 The first save freezes every default** (F F6): `defaults.json`
  spelled out each setting. Fix: the layout only. Files already saved keep
  theirs.
- [x] **R4-L4 The tray's "most recent window" leaned on Omarchy** refreshing
  window data on focus changes (F F5). Fix: refresh at the click.
- [x] **R4-T Tests:** the mutation runner counted a mutant that doesn't
  compile as caught (F T1; `settings-choice-unchecked` was one); the
  failed-save rollback untested (F F4); survivors F2, F3, F5, Q1b, Q2, Q3,
  Q4, Q6, SD-137 to cover where a seam allows; dead `failed` path in
  `afterClick` and its test and mutation (F D1).
- [x] **R4-D Docs and comments:** 39 comments citing review IDs or dates
  (F); CLAUDE.md status, counts, suite time; claims: menu icons "never a
  path", saves "never built on memory" (S F5, F F1), rule 9 (S F4), rule 20
  (nested timeouts); the README: each click empties `hyprctl
  configerrors`; the put-back row can't help `--enable` installs (Transom
  isn't running then).

Fixed 2026-11-26, each with a test that fails without it (mutation entries
r4-*, all killed; the R3-6 and R4-L3 ones repointed). Found while testing
the fixes: show desktop took a chain that `timeout` had to kill for a
finished one (timeout then kills itself, so it ends by a signal, not exit
137), and ran the queued click on it; the R4 test for the killed chain
caught it, now fixed. The tray's refresh at the click (R4-L4) and the
menu's scrolling in a real popup are by reading and live.

Weight of the round (code, comments and tests left out): 56 lines added,
14 removed; branches +27, -12. New state: the menu card's limit
(`maxHeight`, set from the popup's room) and two values worked out from it
and the screen; nothing new in the save path or show desktop. The tray
lost its dead "failed view" branch; 32 comments lost their review IDs and
dates.

Accepted as known limits (Cody, 2026-11-26): with minimized windows hidden
from the taskbar (`minimized: "hidden"`), a click on the active window
minimizes it out of sight, as that setting asks (S F4); list settings
(tray pins, hidden and order, quick launch apps) are computed from what the
bar shows, so an editor's change to the same list is lost only if the
watcher missed it, a replaced symlink (S F5, F F1; as in 0.2.0; fixed in
0.3.0, item 11).

### R5. Fifth strict review (2026-11-26, at 0b2a08f): fix list

Two fresh reviewers (`transom-review5-{safety,fit}.md`). No critical or
high from either, so with these fixed and the mutation check clean the
loop stops here. Each finding checked by the author first. Their own
mutants: safety 7 of 23 survived (2 equivalent), fit 13 of 25 killed.

- [x] **R5-M1 A typo can switch on a destructive default** (S M1): an
  invalid `middleClick` falls back to "close", an invalid
  `replaceLeftClick` to stepping in. Fix: an invalid value falls back to
  the safe choice for those two (the values a file broken at start-up
  already uses).
- [x] **R5-M2 Buttons off + show desktop strands windows** (S M2): a click
  after something opened replaced show desktop's record, so the windows it
  minimized first had no way back with the taskbar buttons off. Fix: the
  record keeps every window it minimized that's still minimized. Docs:
  buttons off is a second case with no button (rule 9, README).
- [x] **R5-L1 After a failed save** (S L1, F F1, F F2): retrying the same
  change was never written (Quickshell skips a write identical to the one
  that failed, and signals nothing); "Show the taskbar" said shown while
  it stayed hidden. Fix: the file's state is read again after a failure;
  a save reports only a write that landed. The test hid it (its chmod
  reset Quickshell's cached text).
- [x] **R5-L2 Menus** (F F4, F F5, S L3): a card kept its scroll offset
  across pages and opening; the dropdown's slider took every wheel event
  (a touchpad flick, a sideways swipe, and the panel's own scrolling).
  Fix: back to the top on opening and on a page change; the slider's
  wheel handled by Transom (vertical notches; the panel scrolls when it
  can).
- [x] **R5-L3 Web apps** (F F9, S L4): Omarchy's handler launchers (HEY,
  Zoom) and Chrome-installed apps (`crx_…`, `--app-id=`) weren't seen as
  web apps; the tray's "never a web app's window" check hid a web-app
  launcher's own window. Fix: wider launcher detection, the window check
  removed (exact classes already keep Chrome's web apps out).
- [x] **R5-T Tests:** the survivors that matter (menu icon `../` paths,
  each web-app rule, the order of an icon's names, the launcher id as a
  class, padding that really reaches 1023, scrolling across pages); dead
  code (show desktop's exit-137 branch, the re-attach guard); the mutation
  runner re-runs each kill once (a flaky check isn't a kill) and marks
  kills that are only QML load errors.
- [x] **R5-D Docs:** README "tray menus don't scroll yet", "about 20 s"
  (three places), a review ID in `minimize`, stale header comments in
  Tasks.qml and BarWidget.qml, rule 19's "until a save works", the
  symlink platform fact, Omarchy's bottom bar with auto-hide (not
  documented), the audio panel's media card, and the tray icon's limit
  (an app's icon name can point Quickshell at any readable file).

Fixed 2026-11-26, each with a test that fails without it (mutation entries
r5-*, all killed). The show desktop record now keeps earlier windows; the
re-attach guard and the exit-137 branch were dead (clearing a FileView's
path reports nothing; timeout ends by a signal when it kills) and are gone;
the tray's window-level web-app check went with them (exact classes already
keep Chrome's web apps out, and it hid a web-app launcher's own window).
The scrolling menus' reset on opening (the popup's visibility) is by
reading and live.

Weight of the round (code, comments and tests left out): 51 lines added,
13 removed; branches +22, -12. New state: the slider's wheel remainder
(`wheelNotches`: touchpad deltas adding up to a notch); removed: the
re-attach guard (`reattaching`). The settings' `safe` value is one field
in two specs, used in one place.

Accepted as known limits (Cody, 2026-11-26): a full disk reads as a saved
file (Quickshell's atomic write reports success; F F3, S L6); a hung
network home freezes the shell on a click, the cost of blocking writes (S
L5); Flatpak and native copies of one app both installed can start the
native one (S L4); the thumbnail strip has no width limit (S L2, since
0.1.0); tray icons rebuild on any tooltip change or save (F F7).

## 0.2.0 (released 2026-11-24)

The optional top-bar widget, window icon styles, three review rounds and
the additions below, released through the ship-update skill. Left: the
marketplace's "Plugin verification" request for 0.2.0, on the maintainer's
go after he validated the release (CLAUDE.md, Status).

### Added after the reviews

- [x] **Click the active window to minimize** (Cody, 2026-11-24): the
  `activeClick` setting existed (default "nothing", a choice from the first
  build); now it defaults to "minimize" as on Windows, with a row in the
  bar menu and the dropdown. A window that became active less than a
  second before the pointer reached the bar isn't minimized by that click
  (focus follows the mouse on Omarchy's tiled workspaces, so the pointer
  focuses the window it passes on its way down). Tested
  (`TasksModel.activeClickMinimizes`, the dropdown toggle; two mutations).
  The click itself (Tasks.qml) and the timing on a real desktop: by Cody.

- [x] **The bar's clicks leave the pointer where it is** (Cody, 2026-11-24):
  Hyprland moves the pointer to a window focused by command, so each
  taskbar click threw it into the window. New bar option `pointerToWindow`
  (off, as on Windows; a row in both menus). Every action now goes to
  Hyprland as one Lua chunk that turns the pointer moves off and puts the
  user's values back (CLAUDE.md rule 17, Latch's approach), and `minimize
  --keep-pointer` does it for the bar's minimizes. Verified in a nested
  Hyprland; tested (the chunk, the script, the dispatch path; three
  mutations).

- [x] **Hide with the top bar** (Cody, 2026-11-24): the taskbar always
  hid while Omarchy's top bar was toggled off. New bar option
  `hideWithTopBar` (on, today's behaviour; a row in both menus): off keeps
  the taskbar up then, for using Transom as the only bar. Tested (the
  dropdown switch, the service's hidden state; three mutations).

- [x] **Show desktop double-click** (S nit in R2, Cody asked 2026-11-24):
  each window's `minimize` is a few hyprctl calls, so the first click's
  chain takes a moment per window, and Transom reads the tags back 100 ms
  after. A second click inside that minimized again and cut the record
  down to the windows still open, or found nothing to bring back and
  forgot them. Fix: show desktop runs the chain itself (a Process, from
  `Service.minimizeCommand`); until it ends and the tags are read, a click
  is queued and runs then (dropped if the workspace changed, or the chain
  passed its 10 s deadline); a click that finds nothing keeps the record.
  Tested on fake windows in widget.test.sh (six mutations). The real
  chain's timing: by Cody.

- [x] **Tray: the app's own window first** (Cody asked 2026-11-24 whether
  the process-family guess had a better alternative): a Windows-style
  left click the app ignores brought forward the most recent window of the
  icon's process or any child process, so an app that starts other apps
  could bring one of those forward. Now the process's own windows come
  first, a child's only when it has none (Steam), then the name match and
  recency as before. Matching by desktop entry was weighed and left out:
  tray icon ids are app-chosen and often match none. Tested (scripts.test.sh,
  two mutations).

### R3. Pre-release review (2026-11-24, at 244160a)

The release runbook's review of the delta since the verified commit: a
fresh correctness reviewer on the commits after R2, and a "predict the
marketplace reviewer" agent on everything since `eb20a13` (with the
reviewer's comment history). Each finding checked in the code first;
Cody chose what to fix.

- [x] **R3-1 The active-click guard held back every click** until the
  pointer left the bar, not just the first. Fix: it holds back one
  (`activeClickMinimizes`' spentFor). Tested (node; a mutation).
- [x] **R3-2 Show desktop:** a click on another workspace during a chain
  was swallowed; the deadline stopped only the chain's shell, not a hung
  `minimize` or `hyprctl` under it. Fix: the queued click remembers its
  workspace; the chain runs under `timeout`, with a backstop for a chain
  that never reports back. Tested (harness; mutations).
- [x] **R3-3 The pointer chunk's save and set weren't guarded:** with a
  renamed option every action stopped, or `warp_on_change_workspace` was
  left at 0 (shown in a nested Hyprland). Fix: guarded, steps run either
  way. Tested in Lua against a stand-in API (both chunks; mutations).
- [x] **R3-4 "Top-bar icon" from the bar menu could hide the bar just
  clicked** (a saved "hidden" applying again with the widget back). Fix:
  putting the widget back clears it. Tested (harness; a mutation).
- [x] **R3-5 An unreadable transom.json counted as "no file"**, so the
  next click wrote the defaults over it (predicted reviewer Medium,
  their #15522). Fix: only FileNotFound means no file. Tested (harness:
  chmod 000; a mutation).
- [x] **R3-6 Tray menu icons loaded synchronously from any path an app
  named** (a pipe would stall the shell; their #13977, Medium). Fix:
  `IconSource.appIcon` (theme names and Quickshell's providers, never a
  path) and asynchronous loading. Tested (node; a mutation). (The
  asynchronous loading was reversed in 0.2.1: theme icons off the main
  thread crashed the shell. R4-M2's names-only rule keeps the fix.)
- [x] **R3-7 hyprctl without deadlines** in `minimize`, `tray-window`,
  `Service.dispatch` and the thumbnail check (their repeated Lows on
  teardown and watchdogs). Fix: each call under `timeout`; the thumbnail
  check fails closed if its check never reports back. Tested for the
  scripts (a hung stand-in hyprctl); the QML ones by reading.
- [x] **R3-8 Omarchy's copyright notice** for the code adapted from it
  (their Low on another taskbar's copy of the dock logic, #14047). Fix:
  `NOTICE` (LICENSE stays plain MIT so GitHub still recognises it).
- [x] **R3-9 Docs:** the README's pointer row named one setting of two and
  didn't mention focus following the mouse; CLAUDE.md rule 17 claimed more
  than `minimize` does.
- [x] **R3-10 Two tray icons with the same id** (superseded in R4: the
  tray no longer goes by the icon's id over D-Bus; an icon's tooltip
  and title name its launcher) brought forward the first
  one's app. Fix: `failed` then (Cody, 2026-11-24). Checked live: current
  Chromium-based apps name their ids after the app (`chrome_status_icon_1`,
  `Bitwarden_status_icon_1`, `Claude_status_icon_1`), so this needs a
  very old Electron app next to Chrome. Tested (scripts; a mutation).

Checked and not an issue: the maximized raise workaround run as one chunk
(R3 reviewer's worry): still raises the maximized window over floating ones
in a nested Hyprland, 2026-11-24.

Kept as known limits (Cody, 2026-11-24): with Hyprland 0.56.2's stacking
bug, a click on an active maximized window drawn under floating ones
minimizes it (a second click brings it back on top; README, "Maximized
windows and stacking"); `activeClick` stays "nothing" for upgraders whose
file 0.1.0 wrote it into (the release notes and README say how to turn it
on; no write nobody clicked for).

### R1. First strict review (2026-11-23, at f5c2fbf): fix list

Two fresh reviewers (safety and correctness; fit, cost and honesty), with
the strict-review skill's checklist and the marketplace reviewer's patterns
as the bar. Their reports are kept outside the repo
(`transom-review1-safety.md`, `transom-review1-fit.md` in the maintainer's
review folder). Every item below was checked in the code by the author
before fixing. Ids: S = safety report, F = fit report.

Mutation runs: safety, 8 of 8 pure-JS mutants killed but 14 of 16 in QML
and scripts survived; fit, 9 of 24 killed. The "way back" rule was tested
only by regexes over Service.qml.

**High**
- [x] **R1-H1 A minimized dialog is lost** (S F1). `belongsTo` rejects a
  window with a parent before checking whether it's minimized, and the
  minimize script minimizes dialogs. Fix: a minimized window always
  belongs (parent, hidden or not), as in Omarchy's dock.
- [x] **R1-H2 With "Show on all displays" off, a window minimized on a
  screen without a bar is lost** (S F2). Fix: a bar also shows windows
  minimized from the workspaces of screens that have no bar.
- [x] **R1-H3 Transom's own widget, hosted on its own bar, can hide the
  taskbar for good** (S F3, F M2). The "Omarchy widgets" page offers it.
  Fix: never host Transom's own widget on its bar; list only Omarchy's own
  widgets there (F M5: third-party ones can't reach their services).
- [x] **R1-H4 A broken transom.json is overwritten by the next click,**
  with the defaults if it was broken at start-up (S F5, F M1); unknown
  top-level keys are dropped on every save. Fix: while the file doesn't
  parse, refuse every save and say so (bar menu, dropdown, one
  notification); keep unknown keys.

**Medium**
- [x] **R1-M1 "In the layout" counts as a way back even when the widget
  isn't drawn** (S F4): a broken widget, a replacement bar. Fix: only a
  live copy counts, after a start-up grace; losing it shows the taskbar
  and clears a saved "hidden".
- [x] **R1-M2 Untagged minimized windows never show** (S F6), and the
  test at tests/run.js:244 asserts it. Fix: show them on every bar.
- [x] **R1-M3 `tray-window` has no deadline** (S F10, F L2): one hung app
  delays tray clicks by 25 s per call, then the step-in acts a minute
  late; a failed probe reads as "launch". Fix: `busctl --timeout`, an
  overall `timeout`, a QML watchdog, stale results dropped, a failed probe
  does nothing.
- [x] **R1-M4 Unreleased 0.2.0 shipped from main, labelled 0.1.0**
  (F M4). Released as 0.2.0 on 2026-11-24; unreleased work stays on a
  branch from now on (CLAUDE.md rule 21).
- [x] **R1-M5 Omarchy's bar at the bottom stacks both bars there**
  (F M3). By reading. Documented as a known limit for 0.2.0; following
  Omarchy's bar to the other edge is a later feature (popups would open
  downward).
- [x] **R1-M6 `minimize` always ends by focusing the window's workspace**
  (S F7), which yanks the screen when minimizing a window that isn't the
  active one (a button menu on another workspace; show desktop's chain).
  Fix: only when it minimized the active window.

**Low**
- [x] **R1-L1** Show desktop can restore a different window that reused an
  address (S F8). Fix: only windows still tagged as minimized from here.
- [x] **R1-L2** Group tab switches aren't refresh events (S F9). Fix: add
  the group events and `activewindowv2`.
- [x] **R1-L3** An app-chosen D-Bus name reaches `busctl` as an option
  (S F11). Fix: `--` before it.
- [x] **R1-L4** Dispatch targets aren't checked to be addresses (S F12).
  Fix: `target()` accepts only `0x` + hex.
- [x] **R1-L5** The thumbnail privacy check fails open and can store one
  window's answer under another (S F13, F L4). Fix: fail closed; ask again
  when the window changed mid-check.
- [x] **R1-L6** Failed saves are invisible and leave memory ahead of disk
  (S F14). Fix: roll back and say so.
- [x] **R1-L7** A switched-off Superwhisper entry still hides its tray
  icon (F L1). Fix: the tray reads the shown layout.
- [x] **R1-L8** "Re-adding the widget doesn't hide the taskbar by
  surprise" is false on `--enable` installs (both): removing the widget
  stops Transom before anything runs. Fix the docs.
- [x] **R1-L9** Personal and private details in public files (F L6):
  CLAUDE.md's maintainer setup and preferences, `minimize`, Service.qml.
- [x] **R1-L10** The agent-logo watch is dead on a fresh install (F L8).
- [x] **R1-L11** The widget polls for its service for ever if none
  answers (F L9).
- [x] **R1-L12** Nits from both: stale comments and tests from the "Show
  icon" design; `tray-window`'s old IPC name; tests/run.js's header;
  BarMenu and the dropdown each with their own option lists; dropped
  layout entries not reported; a hosted widget can save into any entry;
  `dragId` left set by a save mid-drag; the slider's key repeat writes per
  step; README claims ("toggles keep the menu open", "only captured while
  shown").
- [x] **R1-T Tests:** tests/widget.test.sh (the real widget and service,
  offscreen, nothing on the desktop), tests/mutate.js with
  tests/mutations.json (every reviewer survivor), behaviour tests in place
  of the regex checks, and the scripts tested with stand-in commands.

Fixed 2026-11-23 (c61acf3). Round 2 found the claim "each with a test that
fails without the fix" false for R1-L1, L4, L5, L6, L7, L10, L11 and the QML
half of M3 (the code was fixed; no test failed without it). Those get
tests in R2 where a seam allows, and are marked "by reading" below where
none does. R1-M4 waits for the release. R1-M5 is documented.

### R2. Second strict review (2026-11-24, at c61acf3): fix list

Two fresh reviewers again (`transom-review2-{safety,fit}.md`). Both found
R1's high fixes holding (H1-H4, M1, M2, M6); no critical or high this
round. Their own mutations: safety 5 of 17 killed, fit 7 of 32; nearly
every survivor was QML or a script that no test loads.

**Medium**
- [x] **R2-M1 A click saves stale settings over a change the watcher
  missed** (S F1, F L6): a symlinked transom.json replaced by a plain
  file, or re-pointed, is never re-read. Fix: re-read the file before
  every save and apply the change on top of what's there.
- [x] **R2-M2 A tray lookup that failed still launches the app** (S F2):
  tray-window's "not found" answer has no failure flag. Fix: it says
  `failed` when the icon isn't found or a call fails.
- [x] **R2-M3 The dropdown's choice rows stop following the settings
  after a pick** (F M1): Omarchy's Dropdown assigns its own value; a
  refused save then shows the picked value. Fix: re-bind after each pick.
- [x] **R2-M4 Media and Indicators are offered for the bottom bar but
  can't work there** (F M2): they need first-party services Omarchy gives
  only to bar plugins. Fix: not offered; the README says which.
- [x] **R2-M5 PLAN's test claim** (F M3): corrected above; tests added.

**Low**
- [x] **R2-L1 A failed save is cleared at once and reported once a
  session** (S F3, F L1). Fix: keep it until a save works; notify again
  after a problem has cleared; a readable message.
- [x] **R2-L2 An editor's in-place save notifies** (F L5): the file is
  read empty for a moment. Fix: pause at once, notify only if the
  problem is still there half a second later.
- [x] **R2-L3 "Show the taskbar" does nothing while saving is paused,
  and says "shown"** (S F4). Fix: showing works in memory then, and
  says it wasn't saved.
- [x] **R2-L4 A file broken at start-up runs on the defaults,** middle-
  click closing included (S F5). Fix: then the defaults minus anything
  that closes or launches.
- [x] **R2-L5 R1-H2 lasts only while the screen without a bar keeps the
  workspace** (S F6). Fix: remember which screen each workspace was on.
  Also (F L8): windows open on a screen without a bar show on the bars
  there are, as on Windows.
- [x] **R2-L6 Tray clicks swallowed** (S F7): during a lookup, or with a
  late answer. Fix: the app always gets its click at once; the step-in
  needs a fresh view from the hover.
- [x] **R2-L7 The widget-gone timer writes transom.json** without a user
  action (S F8). Fix: no write; a saved "hidden" applies again when the
  widget comes back.
- [x] **R2-L8 The slider's wheel writes per event** (F L2). Fix: one
  debounce for keys and wheel.
- [x] **R2-L9 Every focus change refreshes window data** (F L3). Fix:
  `activewindowv2` refreshes only when the window was hidden (a group
  tab).
- [x] **R2-L10 The `tray` diagnostic reads switched-off entries** (F L4).
- [x] **R2-L11 A hidden icon still counts as a panel** for Tab and
  Omarchy's numbered panel keys (F L7). Fix: invisible, zero width.
- [x] **R2-L13 A widget dragged off the top bar had no way back from the
  taskbar** (found by Cody, 2026-11-24): the bar menu's "Top-bar icon" row
  showed only while the widget was on a bar. Fix: the row is always there,
  and ticking it puts the widget back through Omarchy's own `putBarWidget`
  (rule 1's one exception, on a click). Tested (widget.test.sh, a mutation).
- [x] **R2-L12 Nits** (both): an empty id through `set`; a duplicated
  line in WindowPreview; the diagnostics' own entry lookup; a stray
  "the"; README test and file docs, dependencies; CLAUDE.md's "every pure
  .js file"; exits not shorter than entrances in the slide.

Fixed 2026-11-24. With a test that fails without the fix (each is a
mutation in tests/mutations.json): M1, M2, M3, M4, L1, L2, L3, L5's
belongsTo half, L7, L9, L11, and the R1 items round 2 found untested where a
seam allowed (L1's `restorable`, L4's `target()` and `restoreWindow`
through a stand-in hyprctl). By reading only: L4's use of the safe layout
at start-up, L5's workspace memory, L6 (Tray.qml's click flow), L8's wheel
path (the keys are tested), L10, and R1-L5/L7/L10/L11. Round 2 found no
critical or high, so by the strict-review skill's rule the loop stops
here; the mutation check runs every entry with --all before the release.

Documented, not changed: with Omarchy's bar at the bottom and
auto-hide on, they overlap (R1-M5); the public CLAUDE.md keeps its
maintainer section and working-copy path (the accepted template lines);
`dev/` ships. (The show-desktop double-click race, an S nit, is fixed above.)

Kept as known limits: English only (F L5); `dev/` ships with the plugin
(F L7); Hyprland's own `no_screen_share` blanking stays the real privacy
guarantee for thumbnails.
