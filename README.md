# hob_new

The project generator for hob, which is for writing desktop apps in Elixir.
hob is the desktop sibling of [mob](https://github.com/GenericJam/mob) and draws
with [GPUI](https://www.gpui.rs). One command gives you a new app that opens a window,
and needs no Rust. Read [Status](#status) first: this version waits for a release of hob.

```bash
mix archive.install github GenericJam/hob_new
mix hob.new my_notes
cd my_notes
mix run --no-halt
```

You need Elixir 1.20 or later. `mix hob.new` offers to fetch the packages the app needs.
The first run compiles them, which takes a minute or two.

## Status

**This version waits for hob's next release.** A new app uses `Hob.Window`, hob's new kind of
window, and no release on Hex has it yet, so an app made now doesn't work with the hob that it
gets from there. It works with a checkout of hob, which is how it is tested
([AGENTS.md](https://github.com/GenericJam/hob_new/blob/main/AGENTS.md#tests) says how), and has
only been tried on Linux (x86-64, X11, on a virtual screen). hob_new isn't on Hex yet, so the
archive comes from GitHub. hob, hob_native, hob_components and hob_dev are on Hex, as release
candidates: names can still change.

A new app has:

- **A window that opens**, started by the app itself: a field to write a note and the
  notes. If the data can't be used, a window says why and what the person can do.
- **A database**: Ecto with SQLite, kept in the system's folder for app data, with
  migrations run when the app starts.
- **Tests that pass** without a screen, for the window too, and a property test to copy
  from. `mix ci` runs them with the formatter and Credo.
- **An icon** to replace, and packaging with `mix hob.release`: a `.deb` and a tarball on
  Linux. It is written for macOS and Windows too, and hasn't run there with a new app.
- **An `AGENTS.md`**, so a coding agent knows how the project works, and `mix hob.server`,
  with which it can start the app, read the window, click, type and look.

`mix help hob.new` says which names work. A name that Elixir, Erlang, hob or Windows can't
use is refused with a reason:

```text
$ mix hob.new con
** (Mix) "con" can't be a file or folder name on Windows; choose another name, such as my_con
```

### What is missing

- **A release of hob with `Hob.Window`,** as said above.
- **Menus, shortcuts and dark mode.** hob is getting them for `Hob.Window`, and they come to the
  new app then.

## The three repos

| Repo | What it is |
|---|---|
| [hob](https://github.com/GenericJam/hob) | The library an app runs on |
| [hob_dev](https://github.com/GenericJam/hob_dev) | Development tools; an app runs without them |
| hob_new | This generator |

## Working on hob_new

You need the Erlang and Elixir versions in `.tool-versions`.

```bash
mix setup   # get dependencies and turn on the git hooks
mix ci      # what CI checks, except the dependency audit and the generated project
```

[AGENTS.md](https://github.com/GenericJam/hob_new/blob/main/AGENTS.md) has the rules, and `decisions/` the reasons behind them.

## Licence

MIT. See [LICENSE](https://github.com/GenericJam/hob_new/blob/main/LICENSE).
