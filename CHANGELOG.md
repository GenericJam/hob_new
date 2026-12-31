# Changelog

## Unreleased

- `mix hob.new NAME` makes a new app: a window that keeps notes in a SQLite database, a
  window for a problem with the data, tests that need no screen, an icon, `mix hob.release`
  and `mix hob.server` through hob_dev, and an `AGENTS.md`. hob and its packages come from
  Hex. It offers to fetch the packages, and has no options.
- `HobNew.Name` checks the name of a new app and works out its module name and window
  title. It refuses the names of all packages that a new app uses.
- The version before Hex installs with `mix archive.install github GenericJam/hob_new`.
