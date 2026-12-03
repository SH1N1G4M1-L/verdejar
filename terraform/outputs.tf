output "project_name" {
  value = cloudflare_pages_project.site.name
}

output "site_url" {
  value = "https://${cloudflare_pages_project.site.subdomain}"
}
