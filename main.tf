terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}

# ------------------------------------------------------------------------------
# 1. VPC & Subnet Module
# ------------------------------------------------------------------------------
module "vpc" {
  source  = "terraform-google-modules/network/google"
  version = "~> 10.0"

  project_id   = var.project_id
  network_name = "${var.deployment_id}-vpc"
  routing_mode = "REGIONAL"

  subnets = [
    {
      subnet_name           = "${var.deployment_id}-subnet"
      subnet_ip             = var.subnet_cidr
      subnet_region         = var.region
      subnet_private_access = "true"
      description           = "Dedicated subnet for OpenVPN deployment"
    }
  ]

  routes = [
    {
      name              = "${var.deployment_id}-egress-internet"
      description       = "Default internet egress route"
      destination_range = "0.0.0.0/0"
      next_hop_internet = true
    }
  ]
}

# ------------------------------------------------------------------------------
# 2. Firewall Rules Module
# ------------------------------------------------------------------------------
module "firewall_rules" {
  source  = "terraform-google-modules/network/google//modules/firewall-rules"
  version = "~> 10.0"

  project_id   = var.project_id
  network_name = module.vpc.network_name

  rules = [
    {
      name                 = "${var.deployment_id}-allow-vpn-traffic"
      description          = "Allow OpenVPN tunnel and admin ports"
      direction            = "INGRESS"
      priority             = 1000
      ranges               = ["0.0.0.0/0"]
      target_tags          = ["vpn-gateway"]
      use_service_accounts = false
      allow = [
        {
          protocol = "tcp"
          ports    = ["22", "443", "943"]
        },
        {
          protocol = "udp"
          ports    = ["1194"]
        }
      ]
      deny = []
      log_config = {
        metadata = "INCLUDE_ALL_METADATA"
      }
    }
  ]
}

# ------------------------------------------------------------------------------
# 3. Static External IP Reservation
# ------------------------------------------------------------------------------
resource "google_compute_address" "vpn_static_ip" {
  name   = "${var.deployment_id}-static-ip"
  region = var.region
}

# ------------------------------------------------------------------------------
# 4. Compute Instance & Template Modules
# ------------------------------------------------------------------------------
module "vpn_template" {
  source  = "terraform-google-modules/vm/google//modules/instance_template"
  version = "~> 13.0"

  project_id     = var.project_id
  region         = var.region
  name_prefix    = "${var.deployment_id}-template"
  machine_type   = var.machine_type
  can_ip_forward = true
  tags           = ["vpn-gateway", var.deployment_id]

  # Network interface configuration
  network            = module.vpc.network_name
  subnetwork         = module.vpc.subnets_names[0]
  subnetwork_project = var.project_id

  # Operating System Boot Disk
  source_image_family  = "ubuntu-2404-lts-amd64"
  source_image_project = "ubuntu-os-cloud"
  disk_size_gb         = 20
  disk_type            = "pd-balanced"
  auto_delete          = true

  # Custom script and runtime metadata
  startup_script = fileexists("${path.module}/scripts/startup.sh") ? file("${path.module}/scripts/startup.sh") : null
  metadata = {
    admin_password   = var.admin_password
    callback_url     = var.callback_url
    deployment_token = var.deployment_token
  }

  service_account = {
    email  = ""
    scopes = ["cloud-platform"]
  }
}

module "vpn_instance" {
  source  = "terraform-google-modules/vm/google//modules/compute_instance"
  version = "~> 13.0"

  num_instances     = 1
  hostname          = "${var.deployment_id}-vm"
  region            = var.region
  zone              = var.zone
  instance_template = module.vpn_template.self_link

  subnetwork         = module.vpc.subnets_names[0]
  subnetwork_project = var.project_id

  # Attach reserved static IP
  access_config = [
    {
      nat_ip       = google_compute_address.vpn_static_ip.address
      network_tier = "PREMIUM"
    }
  ]
}

