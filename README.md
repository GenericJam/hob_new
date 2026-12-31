# hob_new

The project generator for hob, which is for writing desktop apps in Elixir.
hob is the desktop sibling of [mob](https://github.com/GenericJam/mob) and draws
with [GPUI](https://www.gpui.rs). One command will give you a new app that opens
a window on macOS, Windows and Linux.

## Status

**The generator doesn't exist yet.** There is no `mix hob.new`, nothing is on
Hex, and the rest of this page describes the plan.

The check on the name of a new app, `HobNew.Name`, works today. It
refuses names that Elixir, Erlang, hob or Windows can't use, and works out the
module name and window title:

```elixir
iex> HobNew.Name.parse("my_notes")
{:ok, %HobNew.Name{app: "my_notes", module: "MyNotes", title: "My Notes"}}

iex> HobNew.Name.parse("con")
{:error, ~s("con" can't be a file or folder name on Windows; choose another name, such as my_con)}
```

`HobNew.Project` makes the parts of a new project that need no window: the project
file and checks, a repo with one migration that runs at start, tests, and an
`AGENTS.md`. Nothing calls it for you yet. The project
gets hob from GitHub, pinned to one commit, and **opens no window**: hob can't show a
`Hob.Window` yet ([hob#12](https://github.com/GenericJam/hob/issues/12)).

The generator needs hob itself first. The
[roadmap](https://github.com/GenericJam/hob/issues/1) has the order of work.

## The plan

```bash
mix archive.install hex hob_new
mix hob.new my_app
```

The new project will have:

- **A window that opens**, started by the app itself.
- **Menus**, described in Elixir: the menu bar at the top of the screen on
  macOS, and one in the window on Windows and Linux.
- **Tests that pass**, including a property test to copy from.
- **A database**: Ecto with SQLite, kept in the system's folder for app data,
  with migrations run when the app starts.
- **A theme**, with named colours to use in classes instead of fixed ones.
- **An `AGENTS.md`**, so a coding agent knows how the project works.
- **Packaging** through `mix hob.release`.

### The window

The generated window will look something like this. None of it runs yet.

```elixir
defmodule MyApp.MainWindow do
  use Hob.Window

  def mount(_params, _session, socket) do
    {:ok, assign(socket, :saved, 0)}
  end

  def render(assigns) do
    ~HOB"""
    <div class="flex flex-col gap-4 p-6">
      <text class="text-xl">Saved {@saved} times</text>
      <div on_click={:save}>
        <text>Save</text>
      </div>
    </div>
    """
  end

  def handle_info({:click, :save, _info}, socket) do
    {:noreply, assign(socket, :saved, socket.assigns.saved + 1)}
  end
end
```

Each window is a process. `on_click={:save}` sends it `{:click, :save, info}`,
where `info` is a map such as `%{modifiers: [:shift]}`, and so will a menu item
and its shortcut. Menus come from a `menus/1` function next to `render/1`; how the
items are written isn't settled.

## The three repos

| Repo | What it is |
|---|---|
| [hob](https://github.com/GenericJam/hob) | The library an app runs on; not usable yet |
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
