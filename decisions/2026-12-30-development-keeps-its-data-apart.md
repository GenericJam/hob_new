# Development keeps its data apart from the installed app

- Date: 2026-12-30
- Status: accepted

## Context

A new app keeps its database in the system's folder for app data
(`2026-12-30-sqlite-with-ecto-in-every-new-app.md`). The author of an app often
uses it too, installed on the same machine under the same name. If `iex -S mix`
opened that same database, a migration that is still being written would run on
the author's own data. The same goes for every other file an app keeps in the
folders `Hob.Paths` gives.

## Decision

In development and tests `config/config.exs` sets `HOB_HOME` to a folder in the
project's `tmp/`, unless it is already set. That moves all of `Hob.Paths`, the
database included. Only a `:prod` build uses the system's folders.

The generated repo lets what the app configures or asks for win over
`Hob.Storage`'s defaults. The number of connections is the exception. Ecto fills in
ten before the repo sees its configuration, and nothing there tells its ten from
the app's, so the repo reads that one setting from the app's own configuration and
otherwise uses hob's one. Merging hob's defaults last, as hob's guide shows, breaks
the tests: Ecto's sandbox needs a second connection to migrate.

A `:prod` build logs from `:info` up, because at `:debug` Ecto logs the values it
writes.

## Consequences

- Deleting `tmp/dev` starts development afresh.
- `mix run` with `MIX_ENV=prod` uses the installed app's data. Set `HOB_HOME` to
  try a production build without it.
- An app has nothing to show when development starts, even if the installed copy
  is full of data.
- An environment variable set in a config file is unusual. If hob gets a setting
  for this folder, use that.
