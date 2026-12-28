provider "aws" {
  region = "us-east-1"
}

resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "f1_site" {
  bucket        = "f1-homelab-site-${random_id.suffix.hex}"
  force_destroy = true

  tags = {
    Name        = "F1 Homelab Site"
    Environment = "Homelab"
  }
}

resource "aws_s3_bucket_website_configuration" "f1_site_website" {
  bucket = aws_s3_bucket.f1_site.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "404.html"
  }
}

resource "aws_s3_bucket_public_access_block" "allow_public" {
  bucket = aws_s3_bucket.f1_site.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false

  depends_on = [aws_s3_bucket.f1_site]
}

resource "aws_s3_bucket_policy" "public_read" {
  bucket = aws_s3_bucket.f1_site.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = ["s3:GetObject"]
        Resource  = "${aws_s3_bucket.f1_site.arn}/*"
      },
      {
        Sid       = "CloudFrontReadGetObject"
        Effect    = "Allow"
        Principal = { Service = "cloudfront.amazonaws.com" }
        Action    = ["s3:GetObject"]
        Resource  = "${aws_s3_bucket.f1_site.arn}/*"
        Condition = {
          StringEquals = { "AWS:SourceArn" = aws_cloudfront_distribution.site.arn }
        }
      }
    ]
  })
}

locals {
  website_dir = "${path.module}/../website"

  # robots.txt and sitemap.xml are left out: they point at the homelab domain.
  website_files = setunion(
    fileset(local.website_dir, "*.{html,css}"),
    fileset(local.website_dir, "assets/**"),
    fileset(local.website_dir, "favicon.{ico,svg}"),
    fileset(local.website_dir, "favicons/**"),
    fileset(local.website_dir, "*.webmanifest"),
  )

  content_types = {
    html = "text/html"
    css  = "text/css"
    gif  = "image/gif"
    png  = "image/png"
    jpg  = "image/jpeg"
    jpeg = "image/jpeg"
    webp = "image/webp"
    svg  = "image/svg+xml"
    mp4  = "video/mp4"
    webm = "video/webm"
    ico  = "image/x-icon"

    webmanifest = "application/manifest+json"
  }
}

resource "aws_s3_object" "site" {
  for_each = local.website_files

  bucket       = aws_s3_bucket.f1_site.id
  key          = each.value
  source       = "${local.website_dir}/${each.value}"
  content_type = lookup(local.content_types, lower(reverse(split(".", each.value))[0]), "application/octet-stream")
  source_hash  = filemd5("${local.website_dir}/${each.value}")

  # Filenames are not versioned, so pages and styles are rechecked on each visit.
  cache_control = can(regex("\\.(html|css|webmanifest)$", each.value)) ? "no-cache" : "public, max-age=86400"
}

# index.html was previously managed as a single resource.
moved {
  from = aws_s3_object.index
  to   = aws_s3_object.site["index.html"]
}
