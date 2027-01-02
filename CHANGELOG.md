# Changelog

## Unreleased

- `mix hob.new NAME` makes a new app: a window that keeps notes in a SQLite database, a
  window for a problem with the data, tests that need no screen, an icon, `mix hob.release`
  and `mix hob.server` through hob_dev, and an `AGENTS.md`. hob and its packages come from
  Hex. It offers to fetch the packages, and has no options.
- `HobNew.Name` checks the name of a new app and works out its module name and window
  title. It refuses the names of all packages that a new app uses.
- A new app asks for hob 0.1.0-rc.2, which needs no line in `config.exs` to choose its native library.
- The README of a new app says that `mix hob.release --check` refuses the id `com.example`.
- The version before Hex installs with `mix archive.install github GenericJam/hob_new`.
