output "website_url" {
  value = aws_s3_bucket_website_configuration.f1_site_website.website_endpoint
}

output "cloudfront_url" {
  value = "https://${aws_cloudfront_distribution.site.domain_name}"
}
