variable "account_id" {
  description = "ID da conta Cloudflare"
  type        = string
  sensitive   = true
}

variable "project_name" {
  description = "Nome do projeto no Cloudflare Pages"
  type        = string
}
