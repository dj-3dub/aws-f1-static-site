# Terraform state bucket

A private, versioned S3 bucket that holds the website's Terraform state.
The website config uses it through `terraform/backend.tf`.

## Using the website state on another machine

Needs Terraform 1.11 or newer and AWS credentials for the Terraform user.

```bash
git pull
cd terraform
terraform init -reconfigure
terraform plan   # expect "No changes"
```

Do not use `-migrate-state` here. It can copy an outdated local state over the one in the bucket.

## Changing the bucket itself

```bash
cd terraform/state-bucket
terraform init
terraform plan
terraform apply
```

This folder keeps its own small local state file. Git ignores it, so back it up.
If it is lost, the bucket is unaffected and can be brought back with
`terraform import aws_s3_bucket.state <bucket name>` (and the same for the other resources).

## Recovering an older state

The bucket keeps previous versions of the state for 90 days, and always the 10 most recent.
List them with:

```bash
aws s3api list-object-versions --bucket f1-homelab-tfstate-49c3df1f \
  --prefix aws-f1-static-site/terraform.tfstate
```

## Permissions

Changing the bucket needs permission to create and configure it. Day-to-day use only needs:

- `s3:ListBucket` on the bucket
- `s3:GetObject` and `s3:PutObject` on `aws-f1-static-site/terraform.tfstate`
- `s3:GetObject`, `s3:PutObject` and `s3:DeleteObject` on `aws-f1-static-site/terraform.tfstate.tflock`
