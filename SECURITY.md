# Security policy

## Reporting a vulnerability

Report it privately on GitHub with
[**Report a vulnerability**](https://github.com/GenericJam/hob_new/security/advisories/new)
(the repository's Security tab), or email **genericjam@gmail.com** with
`[hob_new security]` in the subject. Please don't open a public issue, pull
request or discussion for a vulnerability.

Include what you can of:

- the hob_new version or commit, and what you ran;
- steps or a proof of concept that reproduce it;
- what it lets an attacker do.

The same address covers `hob` and `hob_dev`. If a problem spans several of them,
send one report.

## What happens next

- I acknowledge reports within 7 days.
- I confirm or rule out the issue, then fix it on `main` and in the next release.
- Once the fix is out, I publish a GitHub security advisory that credits you,
  unless you'd rather not be named.
- Please keep the details private until then, or for 90 days after your report,
  whichever comes first. If a fix needs longer, I'll tell you why and we'll agree
  on a date.

## Supported versions

Nothing has been released yet. Until 1.0, fixes go into the next release only.

## Scope

Today hob_new only checks app names, so what matters is a name that
`HobNew.Name` accepts and that could escape its folder or inject code once it is
written into files.

When the generator exists, its templates will be in scope as well: a mistake in
one ends up in every app made from it. A fix to a template doesn't reach apps
that already exist, so the advisory will say how to fix those by hand.

Bugs in Erlang, Elixir or a third-party library belong upstream.
