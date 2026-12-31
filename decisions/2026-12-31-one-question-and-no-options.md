# mix hob.new asks one question and has no options

- Date: 2026-12-31
- Status: accepted

## Context

mob_new has nine options. Each one doubles the projects that would have to be tried. hob's
goal is that somebody types two commands and sees a window.

## Decision

`mix hob.new NAME` makes the folder NAME in the current one, and has no options.

It asks whether to fetch the packages, as `mix phx.new` does. Enter means yes. Where nobody
can answer, as in a script or for an agent without a terminal, it doesn't fetch and says
`mix deps.get` as the next command. So there is no need for a `--no-install`. If Hex is
missing it is installed with the packages, because the `mix deps.get` that runs then has
nobody to ask.

hob from a checkout is for hob_new's own tests, and an argument of `HobNew.Project.files/2`.

## Consequences

- To make a project elsewhere, go there first.
- A new option needs somebody who can't do without it.
