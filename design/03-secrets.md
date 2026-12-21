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

## Verified

- `grep -c password` on the state file: 0.
- The AWS provider reads SSM parameters with decryption during plan, so any role that plans them can read them. Secrets moved to their own stack (`import` + `removed`, nothing recreated).

## When it grows

| Now | Grows to | When |
|---|---|---|
| SSM SecureString | Secrets Manager with automatic rotation | Passwords must rotate on a schedule |

## Not built yet

Snowflake login.
