# Module: os-management

Configures OCI OS Management Service (OSMS) for automated, controlled patching of Oracle Linux compute instances across environments.

## What OSMS Provides

- **Automated security patching** on a defined schedule (daily, weekly, monthly)
- **Separate job for bug fixes** — tested in dev/staging before prod
- **Managed instance groups** — patch all "prod" instances as a unit
- **Patch compliance reporting** — see which instances are missing patches in OCI Console
- **Patching history** — full log of what was patched, when, and whether it succeeded

## Usage

```hcl
module "os_mgmt_prod" {
  source = "../../modules/os-management"

  compartment_id = var.compartment_id
  environment    = "prod"

  # Security patches: weekly
  patch_interval_type  = "WEEK"
  patch_interval_value = 1

  # Bug fix patches: monthly (review in dev first)
  enable_bugfix_patching = true
  bugfix_interval_type   = "MONTH"
  bugfix_interval_value  = 1

  tags = { "managed-by" = "terraform" }
}
```

### Add Instances to the Group

After creating an instance, attach it to the OSMS group via OCI CLI or a null_resource:

```hcl
resource "null_resource" "attach_to_osms" {
  triggers = {
    instance_id = oci_core_instance.app.id
    group_id    = module.os_mgmt_prod.managed_instance_group_id
  }

  provisioner "local-exec" {
    command = <<-EOT
      oci os-management managed-instance-group add-managed-instance \
        --managed-instance-group-id ${module.os_mgmt_prod.managed_instance_group_id} \
        --managed-instance-id ${oci_core_instance.app.id}
    EOT
  }
}
```

### Enable Plugin on Target Instances

```hcl
resource "oci_core_instance" "app" {
  # ...
  agent_config {
    plugins_config {
      name          = "OS Management Service Agent"
      desired_state = "ENABLED"
    }
  }
}
```

## Recommended Patching Strategy

| Environment | Security Patches | Bug Fix Patches |
|-------------|-----------------|-----------------|
| dev | Daily | Weekly |
| staging | Weekly | Every 2 weeks |
| prod | Weekly | Monthly (after staging validation) |

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| `compartment_id` | Compartment OCID | `string` | required |
| `environment` | Environment label | `string` | required |
| `os_family` | OS family (LINUX/WINDOWS) | `string` | `"LINUX"` |
| `patch_interval_type` | Security patch interval unit | `string` | `"WEEK"` |
| `patch_interval_value` | Security patch interval count | `number` | `1` |
| `enable_bugfix_patching` | Enable bug fix patch job | `bool` | `true` |
| `bugfix_interval_type` | Bug fix interval unit | `string` | `"MONTH"` |
| `bugfix_interval_value` | Bug fix interval count | `number` | `1` |
| `tags` | Free-form tags | `map(string)` | `{}` |

## Outputs

| Name | Description |
|------|-------------|
| `managed_instance_group_id` | OSMS group OCID |
| `security_patch_job_id` | Security patch job OCID |
| `bugfix_patch_job_id` | Bug fix patch job OCID |
| `patch_schedule_summary` | Human-readable schedule summary |
