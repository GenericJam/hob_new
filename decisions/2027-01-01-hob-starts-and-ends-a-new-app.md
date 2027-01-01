# hob starts and ends a new app, and a short write stays in the callback

- Date: 2027-01-01
- Status: accepted

## Context

The template had some 230 lines to open the right window for the state of the data, to finish what a
person chose about it, and to end the app. Two reviews found faults in them, and a fix in a template
never reaches an app that exists. hob does all of it now
([hob#141](https://github.com/GenericJam/hob/issues/141),
[hob#67](https://github.com/GenericJam/hob/issues/67)).

Saving a note took a task, and a window that refused to close meanwhile. An agent that added a delete
button beside it lost the delete when the window closed.

## Decision

- **The app has one child,** `{Hob.Storage, repo:, windows:, then:}`. `ProblemWindow`, `solve/2` and
  `prep_stop/1` are gone. What hob does with damaged data is tested in hob; here one test sees that a
  new app gets it.
- **`windows.ex` has `use Hob.Windows`** with the app's name and id. `identity.ex` is gone: the mix
  tasks find the identity there.
- **The app ends with its last window,** and stays on macOS, which is hob's default. The window has no
  `handle_close/1`.
- **A note is written in the callback,** as hob's guide says of a short write. Closing the window can't
  cut it off, and there is no state in between to get wrong. `write/3` is for the window's writes, and
  shows a failure: an exception in a callback is only logged.
- **Only two exceptions are rescued,** those that SQLite and the pool raise. Anything else is a fault in
  the app, and hob logs it and goes on. So the `AGENTS.md` has a delete that doesn't raise when
  somebody else was first.
- **All notes are read again after a write,** so a delete needs no code of its own for the list. That the
  reading failed is told apart from a failed write: the review kept a note twice by trying again.
- **An error stays until a write works.** What is typed while the window stands still arrives after the
  failure, and took the message away.
- **Colours are those with a name,** so the app follows the system's light or dark, as hob's window for
  a problem does.

## Consequences

- **While anything else writes, the window doesn't answer,** for up to 5 seconds for each Enter or click
  that waits. That is another copy of the app, or a slow job of this one with a long transaction.
  A Quit in that time can give up after 5 seconds, and has to be asked again.
- **If the person closes the window in those seconds and the write then fails, the note is lost.** Before,
  the window stayed. To refuse the first close after any failure was turned down: whoever has read the
  message and closes the window would find the button broken.
- An app that writes a lot at once needs `start_async/4` with `on_close: :finish`. Its `AGENTS.md` says so.
