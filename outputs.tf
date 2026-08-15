output "network_name" {
  description = "The name of the VPC network"
  value       = module.vpc.network_name
}

output "subnet_name" {
  description = "The name of the created subnet"
  value       = module.vpc.subnets_names[0]
}

output "vpn_public_ip" {
  description = "Public IP address of the VPN node"
  value       = google_compute_address.vpn_static_ip.address
}

output "openvpn_admin_url" {
  description = "OpenVPN Access Server Admin Portal"
  value       = "https://${google_compute_address.vpn_static_ip.address}:943/admin"
}

output "openvpn_client_url" {
  description = "OpenVPN Access Server User Download Portal"
  value       = "https://${google_compute_address.vpn_static_ip.address}:943/"
}

output "instance_self_links" {
  description = "List of self-links for the created compute instances"
  value       = module.vpn_instance.instances_self_links
}
