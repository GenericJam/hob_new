# Property tests from the start

- Date: 2026-12-30
- Status: accepted

## Context

Example tests check the inputs their author thought of. The bugs that matter in
a generator come from the others: a name with a trailing newline, a word Erlang
reserves, bytes that aren't UTF-8. Adding property tests to finished code is
harder, because the code wasn't shaped around rules that can be stated.

## Decision

hob, hob_dev and hob_new use `stream_data` from their first module. Code that
parses, validates, encodes, orders or keeps history gets at least one `property`,
in the same file as its example tests, with the rule it checks in its name.

A failure that a property finds is also kept as an ordinary example test, because
the next random run may not find it again.

Every app that `mix hob.new` makes will have `stream_data` and one property test,
so its author has one to copy.

## Consequences

- A property has to be able to fail. Break the rule it states and see it fail
  before trusting it. A property whose generator never reaches the interesting
  inputs passes for the wrong reason.
- Examples are still needed. A rule about one exact value, such as a Windows
  device name or a length limit, is clearer as an example, and random input
  rarely hits it.
- `mix ci` runs 100 cases per property to stay quick. AGENTS.md has the command
  for a longer run.
- `stream_data` is a development and test dependency only. Code in the archive
  can't call it.
