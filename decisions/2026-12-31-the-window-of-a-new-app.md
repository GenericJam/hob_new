# The window of a new app

- Date: 2026-12-31
- Status: superseded by `2026-12-31-a-new-app-has-a-hob-window.md`, which says what of this
  still holds

## Context

hob 0.1.0-rc.1 is on Hex with a ready-made native library, so a new app can open a window
without Rust. It shows `Hob.View` in a `Hob.Runtime`. `Hob.Window`, which hob is moving to,
can't be shown yet ([hob#61](https://github.com/GenericJam/hob/pull/61)). Waiting for it
would have left hob without a way to start.

## Decision

- **The window uses `Hob.View`, in one file,** `window.ex`, with the app's identity. That
  file and its test are replaced when `Hob.Window` can be shown.
- **A problem with the data opens a window of its own,** with a button for each choice and
  one that copies the details. The choice runs in a task, and the window that comes next
  takes the problem's place under the supervisor. It isn't opened beside it in the same
  runtime: a runtime that crashes starts again with its first arguments, and those would
  be a problem that is solved.
- **A note is saved in a task,** which sends the window what came of it. While a callback of
  a view runs, its window doesn't answer, and SQLite waits up to 5 seconds for another copy
  of the app. The text stays until the note is saved. Closing the window waits for that; if it
  fails, the window stays and says so. After 10 seconds a save counts as failed.
- **A choice about a problem is finished, when its window is closed meanwhile,** for up to 10
  seconds. Then the app ends, and no other window opens. It can't be finished while the app is
  already stopping, in `prep_stop/1`: hob starts applications for it, and Erlang refuses that.
- **The log has the problem's title only,** and the details at `:debug`, which an installed
  app doesn't log. They can hold some of what the person wrote.
- **Closing the window ends the app.** hob goes on without windows, and an app that can't
  be seen would run until the computer is restarted.
- **Tests open the windows in memory,** with `Hob.Test.Display`, the app's own start
  included. `build_native: false` keeps the native library out, so tests run anywhere. A
  class that hob doesn't know is an error there; in development it is only a warning.
- **`config :hob_native, Hob.Native, host: :gpui_component`** is in every new app, because
  rc.1 crashes with "argument error" at the first button without it
  ([hob#71](https://github.com/GenericJam/hob/issues/71)). It goes when the templates
  require the next release.

## Consequences

- Closing the only window ends the app on macOS too, where many apps stay open.
- Every note is sent to the window at each key. With 3,000 notes that took about 0.2
  seconds a key. The generated `AGENTS.md` names the way out.
- An app can't be called `identity`: the window file has that alias.
