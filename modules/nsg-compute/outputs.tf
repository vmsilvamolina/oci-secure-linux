output "nsg_id" {
  description = "OCID of the created NSG. Pass this to oci_core_instance.create_vnic_details.nsg_ids"
  value       = oci_core_network_security_group.this.id
}

output "nsg_name" {
  description = "Display name of the NSG"
  value       = oci_core_network_security_group.this.display_name
}
