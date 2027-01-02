# Placeholders in a new app don't look finished

- Date: 2026-12-31
- Status: accepted; that `mix hob.release` accepts `com.example` is superseded by
  `2027-01-01-hob-release-refuses-the-placeholder-id.md`

## Context

A package needs an id that never changes, a publisher and icons. The generator knows none
of them. A value that looks real would be shipped by somebody who never saw it.

## Decision

- **The id is `com.example.my-notes`.** It has to be valid, or nothing runs. `example.com`
  is reserved, so it can't be somebody else's. It has hyphens, since Apple takes no
  underscore. The comment beside it says when to change it.
- **The publisher in `hob.exs` is `nil`,** which `mix hob.release` treats as missing: it
  says so and builds nothing.
- **The picture is there, the icons made from it aren't.** The app has an icon from its first
  start. The packages' icons are named after the id, which changes first, so shipped ones
  would be left over with the wrong name. `mix hob.icon --platforms` makes them, and
  `mix hob.release --check` says so. It also keeps them out of the archive.

## Consequences

- `mix hob.release` doesn't work on an untouched project. It takes one line in `hob.exs` and
  one command, and names both.
- Nothing stops an app from shipping as `com.example`: `mix hob.release` accepts it. Only
  the README and the comment speak of it.
