# Terraform state bucket

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="../docs/terraform-build-dark.svg">
  <img alt="How Terraform built the raw bucket: create the state bucket by hand, write the code, terraform init connects the backend, terraform plan reads the ticket, terraform apply builds the raw bucket in order and writes the new ticket" src="../docs/terraform-build-light.svg">
</picture>

Terraform keeps its state file (its record of what it built) in an S3 bucket: `cdebite-tfstate-a804`, in eu-central-1.

This is the one piece of the platform made by hand and not by Terraform. Terraform needs the bucket to exist before it can save state in it, so it cannot create the bucket that holds its own state.

**Why by hand:** it is a job that only needs to be done once, so a second Terraform folder (a bootstrap config) or HCP Terraform (HashiCorp's hosted service) would be extra work for one bucket.

## How it was made

Made with the AWS CLI on 2026-12-20, so there is a record of every setting.

```bash
export AWS_PROFILE=me
B=cdebite-tfstate-$(openssl rand -hex 2)   # random code: the name reveals nothing about the account

L=LocationConstraint=eu-central-1
aws s3api create-bucket --bucket $B --create-bucket-configuration $L

# Versioning: a deleted or broken state file can be brought back
V=Status=Enabled
aws s3api put-bucket-versioning --bucket $B --versioning-configuration $V

# State can hold secret values, so nothing about it is public
P=BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-public-access-block --bucket $B --public-access-block-configuration $P

# managed_by=hand marks it as the one exception
T='TagSet=[{Key=project,Value=cdebite},{Key=managed_by,Value=hand}]'
aws s3api put-bucket-tagging --bucket $B --tagging "$T"
```

Encryption is S3's default, SSE-S3 (AES256).

## How to check it

```bash
B=cdebite-tfstate-a804
aws s3api get-bucket-versioning --bucket $B          # Status: Enabled
aws s3api get-public-access-block --bucket $B        # all four: true
aws s3api get-bucket-encryption --bucket $B          # AES256
aws s3api get-bucket-tagging --bucket $B             # project, managed_by=hand
```

## Rules

- Never delete this bucket while anything Terraform built still exists. Without the state, Terraform forgets what it owns.
- Never edit the state file by hand.
