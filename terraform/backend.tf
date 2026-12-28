# State lives in the private bucket created by state-bucket/.
# use_lockfile needs Terraform 1.11 or newer.
terraform {
  backend "s3" {
    bucket       = "f1-homelab-tfstate-49c3df1f"
    key          = "aws-f1-static-site/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
