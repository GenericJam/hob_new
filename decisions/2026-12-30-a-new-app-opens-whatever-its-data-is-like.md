# A new app opens whatever state its data is in

- Date: 2026-12-30
- Status: accepted; that a problem only reaches the log is superseded by
  `2026-12-31-the-window-of-a-new-app.md`

## Context

Every new app updates its database when it starts. The record on that
(`2026-12-30-sqlite-with-ecto-in-every-new-app.md`) said that a failing migration
stops the app. This one replaces that part. An update can fail on a machine we
can't reach: a migration that doesn't work with this person's data, a damaged file,
a full disk, an older version of the app opening a newer database. The generated
app's first version then refused to start and named the backup in an error nobody
would see. To the person at the screen, the app was simply broken.

hob keeps development data in the project and decides how many connections SQLite
gets, so the generated project no longer sets either
([hob#14](https://github.com/GenericJam/hob/issues/14)).

## Decision

The generated `start/2` starts an empty supervisor, updates the database, and then
starts the repo if that went well. If not, the app opens without the repo and has a
`Hob.Storage.Problem`: what happened, and what the person can choose. `solve/2`
does what they chose and goes on. Calls to it wait for each other, and one that
comes when the data can be used again does nothing: a double click would otherwise
open a second problem over a working app.

`prep_stop/1` waits for settings that are still being saved in the background.

A `:prod` build logs from `:info` up, because at `:debug` Ecto logs the values it
writes.

## Consequences

- Until hob has windows, the problem only reaches the log. Its `detail` can hold
  some of what the person wrote, so the log then does too. A generator that makes a
  window has to make this one too.
- Code that runs at start can't assume that the repo is there.
- What a migration of an existing database does outside it happens twice, because
  hob rehearses an update on a copy.
