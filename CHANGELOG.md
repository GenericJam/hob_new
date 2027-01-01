# Changelog

## Unreleased

- A new app has a `Hob.Window`, hob's new kind of window, in the place of `Hob.View`: for the notes
  and for a problem with the data. Its `AGENTS.md` says what differs from LiveView. **No release
  of hob on Hex has `Hob.Window` yet, so a new app doesn't work until the next one.**
- A second Enter right after a note is saved no longer adds the note again.
- `mix hob.new NAME` makes a new app: a window that keeps notes in a SQLite database, a
  window for a problem with the data, tests that need no screen, an icon, `mix hob.release`
  and `mix hob.server` through hob_dev, and an `AGENTS.md`. hob and its packages come from
  Hex. It offers to fetch the packages, and has no options.
- `HobNew.Name` checks the name of a new app and works out its module name and window
  title. It refuses the names of all packages that a new app uses.
- The version before Hex installs with `mix archive.install github GenericJam/hob_new`.
