output "bastion_id" {
  description = "OCID of the Bastion service"
  value       = oci_bastion_bastion.this.id
}

output "bastion_name" {
  description = "Name of the Bastion"
  value       = oci_bastion_bastion.this.name
}

output "bastion_endpoint" {
  description = "The endpoint hostname for SSH ProxyJump connections (format: <region>.bastion.oci.oraclecloud.com)"
  value       = "host.bastion.${data.oci_bastion_bastion.this.id}.oci.oraclecloud.com"
}

output "session_ssh_commands" {
  description = "Map of session name to SSH connection command (only populated when create_sessions = true)"
  value = {
    for k, v in oci_bastion_session.managed_ssh :
    k => "ssh -i <your-private-key> -o ProxyCommand=\"ssh -i <your-private-key> -W %h:%p -p 22 ${v.id}@host.bastion.${var.compartment_id}.oci.oraclecloud.com\" -p 22 ${var.target_instances[k].os_user}@${var.target_instances[k].private_ip}"
  }
}

output "max_session_ttl_seconds" {
  description = "Maximum session TTL configured for this Bastion"
  value       = var.max_session_ttl_seconds
}

# Data source needed for endpoint output
data "oci_bastion_bastion" "this" {
  bastion_id = oci_bastion_bastion.this.id
}
