# A new app has a Hob.Window

- Date: 2026-12-31
- Status: accepted; how the app starts, shows a problem with its data, saves and ends is superseded by
  `2027-01-01-hob-starts-and-ends-a-new-app.md`

## Context

`2026-12-31-the-window-of-a-new-app.md` chose `Hob.View`, because hob couldn't show a
`Hob.Window` yet, and said that this would change. hob's `main` shows them now, and hob's README
and guides begin with them ([hob#83](https://github.com/GenericJam/hob/issues/83)). No release on
Hex has them.

What that record says about closing the last window, the log, tests without a screen and unknown
classes still holds.

## Decision

- **Both windows are `Hob.Window`s,** each in its own file, `window.ex` and `problem_window.ex`.
  Nothing of the older kind is left in the templates.
- **The app's id and name are in `identity.ex`,** a `Hob.Application` without windows.
  `mix hob.icon`, `mix hob.release` and `mix hob.doctor` look for the identity in such a module
  and nowhere else. `Hob.Windows` can't be told an id or an icon either, so the app also starts a
  `Hob.Display.Native` without windows, which sets both for the whole app. Without it the windows
  would go by the Erlang VM's name and icon. It starts after `Hob.Windows`, so that a crash of it
  takes no window along. Both go when hob has a place for them.
- **The supervisor is `:rest_for_one`, and what opens the first window is its last child.** If
  `Hob.Windows` crashes, hob starts it again without the windows it had. The app would then run
  with nothing to see. That child starts again after it and opens what fits: the notes, or the
  problem there is now.
- **The repo is under a supervisor that starts first,** so that it ends after the windows, also
  when it was started late, after a problem.
- **A note is saved with `start_async/3`.** The limit of 10 seconds is gone: SQLite gives up
  after 5 by itself, and the window then says so. `save/3` in `window.ex` is for any write, not
  only for adding: the window stays open until the write is done, and an agent that adds a delete
  button copies what is there.
- **"Add" is off while the field is blank,** and Enter does nothing then. The window used to say
  "Write something first.", and said it after each double click on "Add" too: the second click
  found the field empty, because the note was saved.
- **Enter saves what is in the assigns,** not the text that the event brings. The field is
  emptied a moment after the note is saved, and a second Enter in that moment would bring the old
  text and keep the note twice.
- **A choice about a problem runs in a task of the app,** not with `start_async/3`: those end with
  their window. A choice is finished however long it takes, also when the person closes the window
  meanwhile, and then the app ends. The ten seconds of the older record are gone: they cut off a
  long migration.
- **That the person closed the window is recorded** by its `handle_close/1`, and not read from an
  empty list of windows: after a crash of `Hob.Windows` that is empty too, and then the next
  window has to open. The record is never taken back, because the app always ends after it.
- **The main window opens before the problem's closes,** under another name. If it can't open, the
  problem's window is still there and says that it didn't work. A further problem replaces the
  window: one that crashes starts again with the arguments it was opened with.
- **The requirement for hob stays at `~> 0.1.0-rc.1`,** the only version there is, until a release
  has `Hob.Window`. That release fits it. CI and the tests here use a checkout of hob instead,
  `HOB_CHECKOUT`, which is still no option of `mix hob.new`.
- **The generated `AGENTS.md` is for an agent that knows LiveView.** It says what differs and
  names hob's guides, by the path where that project has them.

## Consequences

- **Until hob's next release a project made from this version doesn't work,** unless it is made
  with a checkout. So this must not reach people before.
- After that release: name it in `@hob_version`, and take hob's checkout out of CI.
- A window that crashes more than 5 times in 10 seconds is closed for good by hob, and the app
  isn't told. It then runs with nothing to see
  ([hob#67](https://github.com/GenericJam/hob/issues/67)).
- A choice that takes minutes after its window is closed runs with nothing to see.
- If a window's process dies and the person closes the window before the next one is ready, hob
  closes it without asking `handle_close/1`, and the app runs on with nothing to see. hob#67 would
  solve that too. It takes a click within milliseconds.
- SIGTERM during a save that waits for another copy of the app loses that note. hob ends the
  windows then without asking `handle_close/1`.
- A save that hangs without an error, as on a network drive that is gone, keeps the window open.
- An app still can't be called `identity`: `identity.ex` has that alias.
