# hob_new: agent instructions

hob_new is the project generator for hob, the desktop sibling of
[mob](https://github.com/GenericJam/mob). It will ship as a Mix archive with one
task, `mix hob.new`. That task doesn't exist yet: it needs hob itself. Today the
repo has `HobNew.Name`, which checks an app's name, and `HobNew.Project`, which
makes the files of a project without a window from `priv/templates/hob.new`.

Roadmap and status: https://github.com/GenericJam/hob/issues/1. Status lives
in GitHub issues.

## Which repo to edit

| Repo | What lives there | Edit it for |
|---|---|---|
| `hob` | The library an app runs on: windows, drawing, events, the native code | How an app behaves |
| `hob_dev` | Development tools. An app must start and run without them | Running, reloading, inspecting and packaging apps |
| `hob_new` | This repo: the generator and its templates | What a new project contains |

When in doubt about a design, do what mob does.

## Rules for this repo

- **The archive stays self-contained.** An archive holds only our own modules, so
  a call into a Hex package works from this checkout and crashes for everyone who
  installed it. No runtime dependencies in `mix.exs`; use Elixir and Erlang's own
  libraries. `test/hob_new/archive_self_contained_test.exs` checks this.
- **Files read at compile time go in `priv/`.** Hex leaves dotfiles in the root,
  such as `.tool-versions`, out of the package.
- **A generated project passes its own tests, and opens its window from the app
  itself.** Generate one, run `mix test` in it and start it. A test that only
  compares template text proves neither.
- **hob is pinned to a commit** in `HobNew.Project`. Moving it on is a change of its
  own: run the generated project's test with it.
- **Generate outside this checkout.** Credo also reads the `.credo.exs` of every
  folder above a project, so one made in `tmp/` here is judged by our rules and
  not its own.
- **Templates say module names in full.** An app can be called `note`, `repo` or
  `sandbox`, and an alias with the same last part would then hide the app's own
  modules.
- **Input never becomes an atom.** Names stay strings, in templates too.
- **`HobNew.Name` lists the packages a new project depends on,** hob's own included.
  The generated project's test fails when one is missing, so run it after changing a
  template's dependencies or the hob commit, and add any top-level module that has
  another name than its package.
- **When `mix hob.new` is added**, check which copy runs inside this checkout. An
  installed archive can shadow the checkout's task; mob_new's `mix.exs` works
  around it.

## Tests

- New behaviour comes with a test in the same commit. The test must fail if the
  change is reverted: revert it and look.
- **Property tests from the start.** Anything that parses, validates, encodes,
  orders or keeps history gets at least one `property`, beside the example tests,
  with the rule in its name. Keep a failure it finds as an example test too.
  Generators that several test files share go in `test/support/`.
- Run the properties for longer after changing a rule:

  ```bash
  ELIXIR_ERL_OPTIONS="-stream_data max_runs 5000" mix test
  ```

- Run the generated project's test after changing a template. It isn't part of
  `mix ci`, because it fetches hob and compiles a whole project. CI runs it as well:

  ```bash
  mix test --include generated                            # hob from the pinned commit
  HOB_CHECKOUT=/path/to/hob mix test --include generated  # or from a checkout
  ```

- **Check effects, not exit codes.** Exit 0 says a command ran. Look at the file
  it wrote or the window it opened.
- Say how far you checked: unit tests, a generated project, or a project
  generated from the installed archive. If a step wasn't possible, say so.

## Before a commit

1. `mix ci`: compile without warnings, format, credo, ex_dna, tests. Fix what it
   finds, in tests too.
2. **Decision log, both directions.** Does this change need a record in
   `decisions/`? Would someone ask in six months why it is like this? And does it
   make an existing record wrong? Search `decisions/` for what you changed.
3. **Review by a separate agent**, told to find defects, not to approve. Give it
   the diff, the claim and what you are least sure of. Ask for `file:line` and a
   ranking. Skip it only for mechanical changes.

Before a merge, get a second review of the whole pull request that ends in MERGE
or DO NOT MERGE. Check yourself that CI is green for the last commit and that the
branch isn't behind `main`.

`mix setup` turns on the pre-push hook.

## Decision records

`decisions/YYYY-MM-DD-slug.md`, one decision each: title, `- Date:`,
`- Status:`, then `## Context`, `## Decision`, `## Consequences`. Don't rewrite an
old one. Add a new file, and mark the old one `superseded by <file>`.

## Don't write this

`mix credo --strict` with ExSlop catches much of it.

- `rescue _ -> nil`, or logging an error and carrying on. Rescue the exception you
  expect, or let it crash.
- `try` around functions that don't raise.
- `Repo.all` and then `Enum.filter`, or a `Repo.get` per item. Ask the database.
- A GenServer that only holds a map.
- `map[:key] || map["key"]`. Settle the keys where the data comes in.
- A hand-written version of something in `Enum`, `Map` or `String`.
- `with` ending in `else err -> err`.
- Comments that repeat the code or number the steps, and moduledocs that start
  with "This module provides".
- Options, wrappers and fallbacks nobody asked for.

## Writing

Plain and short. No marketing, no emoji. Never say something works when it
doesn't. The README describes where this is going, so its Status section must
stay true.

## Keep this file current

Change it in the same commit as the convention, command or trap it describes.
