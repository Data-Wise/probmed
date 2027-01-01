# Template: one run without interruption

Fill in the brackets, delete lines that do not apply, and paste it as the first message of a session. For a new feature, settle the open decisions first (`/craft:grill` on the spec).

```text
[Finish line: what is done at the end, for example "0.14.0 is released on GitHub"]
in one run, without asking me between steps.

Spec or plan: [path]. Its decisions are final.

Approved: [commit and push to a feature branch; open the PR into dev and merge it
when green; prepare the release PR, review it, merge it into main when green;
tag vX.Y.Z and release it on GitHub; merge main back into dev when green;
tell the [name] session].

Defaults: fix review findings that don't change a decision of mine, with a test.
Put minor findings that can wait in the release plan. Retry network errors.
[For small choices: take the recommended option and list it in the report.]

Stop and ask only if: a wrong number needs a fix that changes one of my
decisions; the manuscript comparison fails or moves unexpectedly; a check fails
for a reason you can't fix; or a merge needs the admin override.

Not approved: CRAN, the manuscript, other repositories[, anything else].
Report once at the end.
```

- Delete every approval you do not want to give. What is not listed still needs a question.
- Keep the Mac awake and the app open: background commands run on it.
