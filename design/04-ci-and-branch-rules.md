# CI and branch rules

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/ci-flow-dark.svg">
  <img alt="CI flow: pull request, OIDC token, sub check, read-only plan role, terraform plan, read and merge, apply locally" src="images/ci-flow-light.svg">
</picture>

Every PR: `fmt`, `init`, `validate`, `plan`. CI never applies. Main is protected.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| OIDC role, no keys | Credentials expire | Access keys in GitHub |
| Trust PR runs from this repo only (`sub`) | CI only plans on PRs; without it anyone on GitHub could assume it | Pushes to main; any run |
| Own read list | Least privilege: `ReadOnlyAccess` reads every secret and file | `ReadOnlyAccess` |
| CI writes the lock file only | A plan read mid-apply shows the wrong changes | `-lock=false` |
| Actions pinned to commit IDs | A tag can move, a commit can't | Tags |
| Runs on every PR, skips Terraform if `infra/` unchanged | Required check never blocks a non-infra PR | Infra PRs only |
| Ruleset: PR, `plan` passes, no force push, no deletion, no bypass | Everything goes through CI | Direct pushes |
| No required approval | Solo repo | Required reviewer |
| Ruleset as code (`.github/rulesets/`) | Readable | UI only |
| PR template | Every PR says what was and wasn't verified | Title only |

## Verified

- Repositories created after 15 July 2026 send an immutable `sub` with owner and repo IDs; the trust policy matches that format.
- `ReadOnlyAccess` includes `ssm:Get*` and `s3:Get*`, so it isn't used.
- Simulator on the CI role: secrets, raw files, secrets state, state writes denied; main state read allowed.

## When it grows

| Now | Grows to | When |
|---|---|---|
| CI plans; applied locally after merge | CI applies after merge, with an approval step | More contributors |

## Not built yet

Image CD.
