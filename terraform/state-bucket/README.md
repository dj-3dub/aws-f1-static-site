# Terraform state bucket

Creates a private, versioned S3 bucket for the website's Terraform state.

## 1. Create the bucket

```bash
cd terraform/state-bucket
terraform init
terraform plan
terraform apply
```

This folder keeps its own small local state file. Git ignores it, so back it up.
If it is lost, the bucket is unaffected and can be brought back with
`terraform import aws_s3_bucket.state <bucket name>` (and the same for the other resources).

## 2. Move the website state

Needs Terraform 1.11 or newer on every machine that manages the site.

```bash
cd ..   # terraform/
mkdir -p ~/terraform-state-backup/before-migration
cp -p terraform.tfstate* ~/terraform-state-backup/before-migration/
cp backend.tf.example backend.tf
terraform init -migrate-state
terraform plan   # expect "No changes"
```

Commit `backend.tf` once the plan is clean. Other machines then need `git pull` and
`terraform init -reconfigure`, which uses the bucket and ignores their old local state.

## Permissions

The IAM user needs to create and configure the bucket for step 1. After that it needs:

- `s3:ListBucket` on the bucket
- `s3:GetObject` and `s3:PutObject` on `aws-f1-static-site/terraform.tfstate`
- `s3:GetObject`, `s3:PutObject` and `s3:DeleteObject` on `aws-f1-static-site/terraform.tfstate.tflock`
