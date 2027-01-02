# `mix hob.release` refuses the placeholder id

- Date: 2027-01-01
- Status: accepted

## Context

`2026-12-31-placeholders-that-dont-look-finished.md` left one gap: an app could ship as
`com.example`, and only the README spoke of it. An id can't be changed once people have the app.

## Decision

- **The check is hob_dev's, not the generator's.** Since 0.1.0-rc.2 `mix hob.release` and its
  `--check` refuse an id that begins with `com.example.` or `com.example-`. hob_dev sees the
  app as it is packaged, years after this generator ran.
- **The default picture is only a warning** there. An app with it works, and the picture can
  change at any time.
- **New apps ask for that version,** so the README can say so.

## Consequences

- An untouched project names three things: the id, the publisher and the icons. It takes a
  line in `window.ex`, one in `hob.exs`, and a command.
- hob_dev knows the id by its beginning and the picture by its SHA-256. Who changes either in
  the templates changes it there too, or the check says nothing any more.
- The line in `config.exs` that chose hob's native library is gone with the same version, as
  `2026-12-31-the-window-of-a-new-app.md` said it would be.
