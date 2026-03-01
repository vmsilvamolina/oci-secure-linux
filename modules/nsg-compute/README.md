# Module: nsg-compute

Creates a least-privilege OCI Network Security Group (NSG) for compute instances. NSGs are preferred over Security Lists because they operate at the VNIC level, enabling microsegmentation within a subnet.

## Default Rules Created

| Direction | Protocol | Port/Type | Source/Destination | Reason |
|-----------|----------|-----------|-------------------|--------|
| INGRESS | TCP | 22 | Bastion subnet CIDR | SSH via Bastion only |
| INGRESS | ICMP | Type 3 | 0.0.0.0/0 | MTU path discovery |
| EGRESS | TCP | 443 | 0.0.0.0/0 | OS updates, OCI APIs |
| EGRESS | TCP | 3260 | 169.254.2.0/24 | iSCSI boot volume (OCI platform) |
| Custom ingress | TCP | configurable | configurable | Application ports |
| Custom egress | TCP | configurable | configurable | Application dependencies |

## Usage

```hcl
module "nsg_app" {
  source = "../../modules/nsg-compute"

  compartment_id = var.compartment_id
  vcn_id         = var.vcn_id
  display_name   = "lz-nsg-app-tier"

  allow_bastion_ssh = true
  bastion_cidr      = "10.0.0.0/28"  # Your bastion subnet CIDR

  ingress_rules = [
    {
      port        = 443
      source_cidr = "0.0.0.0/0"
      description = "HTTPS from internet"
    },
    {
      port        = 8080
      source_cidr = "10.0.0.0/16"
      description = "App port from internal VCN only"
    }
  ]

  egress_rules = [
    {
      port             = 1521
      destination_cidr = "10.0.2.0/24"
      description      = "Oracle DB port to DB subnet"
    }
  ]

  tags = { "managed-by" = "terraform" }
}

# Attach NSG to compute instance
resource "oci_core_instance" "app" {
  # ...
  create_vnic_details {
    subnet_id  = var.subnet_id
    nsg_ids    = [module.nsg_app.nsg_id]
  }
}
```

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| `compartment_id` | Compartment OCID | `string` | required |
| `vcn_id` | VCN OCID | `string` | required |
| `display_name` | NSG display name | `string` | required |
| `allow_bastion_ssh` | Create SSH rule from Bastion CIDR | `bool` | `true` |
| `bastion_cidr` | Bastion subnet CIDR for SSH ingress | `string` | `"10.0.0.0/28"` |
| `ingress_rules` | Custom ingress rules list | `list(object)` | `[]` |
| `egress_rules` | Custom egress rules list | `list(object)` | `[]` |
| `tags` | Free-form tags | `map(string)` | `{}` |

## Outputs

| Name | Description |
|------|-------------|
| `nsg_id` | NSG OCID (pass to `create_vnic_details.nsg_ids`) |
| `nsg_name` | NSG display name |

## Why NSGs over Security Lists?

Security Lists apply to all VNICs in a subnet — any rule you add affects every instance in that subnet. NSGs give you per-instance (VNIC-level) control, which is the foundation of microsegmentation: your web instances can have different rules than your app instances, even if they share a subnet.
