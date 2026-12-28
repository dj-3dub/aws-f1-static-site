# F1 Homelab Site

A small Lewis Hamilton fan page, hosted on S3 and deployed with Terraform. It's a homelab project: I wanted to practice AWS on something I actually like.

**[See the live site](http://f1-homelab-site-49c3df1f.s3-website-us-east-1.amazonaws.com/)**

[![Screenshot of the site, showing Hamilton celebrating a win and an onboard shot from a Ferrari](docs/preview.jpg)](http://f1-homelab-site-49c3df1f.s3-website-us-east-1.amazonaws.com/)

## How it works

The site is plain HTML and CSS in `website/`. Terraform creates the S3 bucket and uploads the files, and keeps its state in a second, private bucket.

It's HTTP only for now. The CloudFront setup for HTTPS is written (`terraform/cloudfront.tf`) but not live yet.

The project started on an Ubuntu VM with an IP address ending in .44, for obvious reasons.

## Run it locally

You only need Docker:

```bash
git clone https://github.com/dj-3dub/aws-f1-static-site.git
cd aws-f1-static-site
docker build -t f1-site .
docker run --rm -p 8080:80 f1-site
```

Then open <http://localhost:8080>. Press Ctrl+C to stop it.

If you're editing the site, `make dev` serves `website/` directly on <http://localhost:8081>, so you can see changes without rebuilding.

## Deploy it

You need Terraform 1.11 or newer and AWS credentials.

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

If you fork this, create your own state bucket first and put its name in `terraform/backend.tf`. The [state bucket notes](terraform/state-bucket/README.md) cover how it's set up.

## What's in the repo

- `website/`: the site
- `terraform/`: the AWS setup
- `local_nginx/` and `caddy/`: for hosting it at home instead, see [README-UPGRADE.md](README-UPGRADE.md)
- `maintenance/`: the login banner and update script from the VM
- `tools/`: sitemap generator

## Still to do

- Turn on CloudFront, then make the website bucket private
- Deploy from GitHub Actions
- Collect access logs
