# Changelog

## Unreleased

- `HobNew.Name` checks the name of a new app and works out its module name and
  window title. There is no `mix hob.new` yet.
- `HobNew.Project` makes the files of a new project, apart from its window: the
  project file and checks, an Ecto repo with SQLite that is brought up to date at
  start, and an app that opens even if that fails,
  tests and an `AGENTS.md`. It gets hob from a pinned commit and opens no
  window yet.
- `HobNew.Name` also refuses the names of Credo, ExSlop, hob's own dependencies and
  what they bring in, which every new project now uses.
