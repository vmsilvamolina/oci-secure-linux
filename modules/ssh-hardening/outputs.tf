output "user_data_base64" {
  description = "Base64-encoded cloud-init script to pass as metadata.user_data to OCI compute instance"
  value       = base64encode(local.cloud_init_script)
}

output "user_data_raw" {
  description = "Raw cloud-init script (for inspection/debugging before applying)"
  value       = local.cloud_init_script
  sensitive   = false
}

output "hardening_summary" {
  description = "Summary of hardening settings applied by this module"
  value = {
    password_auth_enabled  = var.allow_password_auth
    max_auth_tries         = var.max_auth_tries
    login_grace_time_secs  = var.login_grace_time
    idle_timeout_secs      = var.client_alive_interval * (var.client_alive_count_max == 0 ? 1 : var.client_alive_count_max)
    tcp_forwarding_enabled = var.allow_tcp_forwarding
    ssh_in_firewall        = var.allow_ssh_in_firewall
    ipv6_disabled          = var.disable_ipv6
    allowed_ports          = var.allowed_ports
  }
}
