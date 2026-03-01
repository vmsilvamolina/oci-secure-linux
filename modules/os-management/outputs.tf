output "managed_instance_group_id" {
  description = "OCID of the OSMS managed instance group. Add instances to this group to include them in patching."
  value       = oci_os_management_managed_instance_group.this.id
}

output "security_patch_job_id" {
  description = "OCID of the recurring security patch scheduled job"
  value       = oci_os_management_scheduled_job.security_patches.id
}

output "bugfix_patch_job_id" {
  description = "OCID of the recurring bug fix patch scheduled job (null if not enabled)"
  value       = var.enable_bugfix_patching ? oci_os_management_scheduled_job.bugfix_patches[0].id : null
}

output "patch_schedule_summary" {
  description = "Summary of patching schedules configured"
  value = {
    security_patches = "Every ${var.patch_interval_value} ${var.patch_interval_type}(s)"
    bugfix_patches   = var.enable_bugfix_patching ? "Every ${var.bugfix_interval_value} ${var.bugfix_interval_type}(s)" : "Disabled"
    environment      = var.environment
  }
}
