variable "project_id" {
  description = "The target GCP project ID"
  type        = string
}

variable "region" {
  description = "Target GCP Region for the VPN node and subnet"
  type        = string
  default     = "asia-southeast1"
}

variable "zone" {
  description = "Target GCP Zone for the VM instance"
  type        = string
  default     = "asia-southeast1-c"
}

variable "deployment_id" {
  description = "Unique deployment identifier (e.g. user1024-node1)"
  type        = string
  default     = "vpn-appliance"
}

variable "subnet_cidr" {
  description = "CIDR block for the VPN subnet"
  type        = string
  default     = "10.10.0.0/24"
}

variable "machine_type" {
  description = "GCP Compute Instance Type"
  type        = string
  default     = "e2-small"
}

variable "admin_password" {
  description = "Initial OpenVPN admin password"
  type        = string
  sensitive   = true
}

variable "callback_url" {
  description = "Webhook URL on your TanStack Start dashboard backend"
  type        = string
  default     = ""
}

variable "deployment_token" {
  description = "Single-use validation token for the startup script webhook"
  type        = string
  default     = ""
}
