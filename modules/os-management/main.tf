##############################################################################
# Module: os-management
# Description: Configures OCI OS Management Service (OSMS) for automated,
#              controlled patching of Oracle Linux compute instances.
#
# OSMS enables:
#   - Automated security patching on a defined schedule
#   - Patch pre-approval workflows (critical patches can require approval)
#   - Patch compliance reporting across all instances
#   - Patching by group (all "prod" instances vs. "dev" instances)
#
# Requirements:
#   - The "OS Management Service Agent" plugin must be ENABLED on instances
##############################################################################

terraform {
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5"
}

# ---------------------------------------------------------------------------
# Managed Instance Group
# Groups instances for collective patching and reporting
# ---------------------------------------------------------------------------
resource "oci_os_management_managed_instance_group" "this" {
  compartment_id = var.compartment_id
  display_name   = "lz-osms-group-${var.environment}"
  description    = "OS Management group for ${var.environment} environment instances"
  os_family      = var.os_family  # LINUX or WINDOWS

  freeform_tags = merge(var.tags, {
    "lz-managed"  = "true"
    "osms-env"    = var.environment
  })
}

# ---------------------------------------------------------------------------
# Scheduled Job — Security patches on a defined cadence
# ---------------------------------------------------------------------------
resource "oci_os_management_scheduled_job" "security_patches" {
  compartment_id = var.compartment_id
  display_name   = "lz-osms-security-patches-${var.environment}"
  description    = "Automated security patch job for ${var.environment}"

  operation_type = "INSTALL"
  update_type    = "SECURITY"

  schedule_type   = "RECURRING"
  interval_type   = var.patch_interval_type   # HOUR, DAY, WEEK, MONTH
  interval_value  = tostring(var.patch_interval_value)

  managed_instance_group_ids = [oci_os_management_managed_instance_group.this.id]

  freeform_tags = merge(var.tags, {
    "lz-managed"   = "true"
    "job-type"     = "security-patches"
    "osms-env"     = var.environment
  })
}

# ---------------------------------------------------------------------------
# Scheduled Job — Bug fix patches (separate cadence, manual approval in prod)
# ---------------------------------------------------------------------------
resource "oci_os_management_scheduled_job" "bugfix_patches" {
  count = var.enable_bugfix_patching ? 1 : 0

  compartment_id = var.compartment_id
  display_name   = "lz-osms-bugfix-patches-${var.environment}"
  description    = "Bug fix patch job for ${var.environment}"

  operation_type = "INSTALL"
  update_type    = "BUGFIX"

  schedule_type  = "RECURRING"
  interval_type  = var.bugfix_interval_type
  interval_value = tostring(var.bugfix_interval_value)

  managed_instance_group_ids = [oci_os_management_managed_instance_group.this.id]

  freeform_tags = merge(var.tags, {
    "lz-managed" = "true"
    "job-type"   = "bugfix-patches"
    "osms-env"   = var.environment
  })
}
