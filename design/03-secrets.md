# Secrets

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/secrets-flow-dark.svg">
  <img alt="Secrets flow: private files, tf_secrets.sh, Terraform with write-only values, SSM; the state file keeps only a version number; the CI plan role is denied" src="images/secrets-flow-light.svg">
</picture>

Supabase, Google service account and CDE's read keys, in SSM under `/production/data-engineering/cdebite/`, in their own stack `infra/aws-secrets`.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Write-only values (`value_wo`) | Never lands in state | Value in code; placeholder + CLI |
| Loaded from private files by `scripts/tf_secrets.sh` | Nothing typed, nothing printed | Typing them |
| One path for all secrets | Clear owner; one permission covers them | `/cdebite/prod/` |
| Supabase login as one secret | Parts change together; read at once | Four secrets |
| Own stack, own state | CI never reads them | CI role reading secrets |

Change a secret: update the file, raise `value_wo_version`, apply.

## Assumptions tested

- Password in state → `grep -c password` = 0.
- CI could plan secrets without reading them → the provider reads with decryption, so secrets moved to their own stack (`import` + `removed`, nothing recreated).

## Not built yet

Snowflake login.
