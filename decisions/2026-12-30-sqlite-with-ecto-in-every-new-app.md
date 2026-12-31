# SQLite through Ecto in every new app

- Date: 2026-12-30
- Status: accepted; what it says about a failing migration is superseded by
  `2026-12-30-a-new-app-opens-whatever-its-data-is-like.md`

## Context

Most desktop apps keep something between runs, and GPUI for Elixir has no
storage at all. Left to each app, the first thing its author does is pick a
database, find the right folder on three systems and work out when migrations
run. mob already gives every new app Ecto with SQLite.

## Decision

Every app that `mix hob.new` makes comes with Ecto and SQLite, with no flag to
ask for it:

- a repo, `MyApp.Repo`, using `ecto_sqlite3`;
- migrations run when the app starts, because an installed desktop app has nobody
  to run `mix ecto.migrate`;
- the database in the system's folder for app data,
  `:filename.basedir(:user_data, app)`, never beside the program, which may be
  read-only and is replaced by an update (hob keeps development and test data in the
  project's `tmp/` instead);
- a copy of the database kept before each migration, since there is no store to
  roll a bad update back from.

hob uses the app's repo for what it needs to keep, such as settings and window
size and position, and works without one, so an app can remove it. mob keeps
settings in a DETS file; a desktop app can be started twice, and two copies can't
safely share one.

The [roadmap](https://github.com/GenericJam/hob/issues/1) has the whole
decision (item 12). This record is about what the generator does.

## Consequences

- Every new app has a compiled dependency, `exqlite`. It has to load on all three
  systems and be packed by `mix hob.release`.
- A migration that fails stops the app from starting, on a machine we can't
  reach. The copy made before it is the way back.
- A user can start an app twice, so two copies may open the same file and migrate
  it at once. The generated project needs a test for that.
- `HobNew.Name` refuses the names of Ecto, SQLite and the packages they bring in:
  an app can't share a name with its own dependency.
