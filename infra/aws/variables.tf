variable "alert_email" {
  description = "Where pipeline alerts are sent. Kept out of the public repo."
  type        = string
  sensitive   = true
}
