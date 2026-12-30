# Development has its own database

- Date: 2026-12-30
- Status: accepted

## Context

A new app keeps its database in the system's folder for app data
(`2026-12-30-sqlite-with-ecto-in-every-new-app.md`). The author of an app often
uses it too, installed on the same machine under the same name. If `iex -S mix`
opened that same database, a migration that is still being written would run on
the author's own data.

Merging `Hob.Storage.repo_config/2` over the app's configuration, as hob's guide
shows, would also overrule a `database:` set for tests.

## Decision

In development and tests `config/config.exs` puts the database in the project's
`tmp/` folder. Only a `:prod` build uses the system's folder. The generated repo
merges the app's configuration over hob's defaults, so what the app says wins.

A `:prod` build logs from `:info` up, because at `:debug` Ecto logs the values it
writes.

## Consequences

- Deleting `tmp/` starts development afresh.
- `mix run` with `MIX_ENV=prod` uses the installed app's data. Set `HOB_DATA_DIR`
  to try a production build without it.
- An app has nothing to show when development starts, even if the installed copy
  is full of data.
