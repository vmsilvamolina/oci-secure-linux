# Module: bastion

Provisions an OCI Bastion Service for secure, time-limited SSH access to private compute instances — no public IP required on the target instance.

## Why OCI Bastion Service vs. Self-Managed Jump Box

| | OCI Bastion Service | Self-Managed Bastion VM |
|--|---------------------|------------------------|
| Patching | Oracle managed | You manage |
| Session audit | Built-in (OCI Audit Logs) | Requires setup |
| Session TTL | Enforced (max 3h) | Manual |
| Cost | Free | Compute shape cost |
| Max session duration | 3 hours | Unlimited |
| Concurrent sessions | 20 per bastion | Depends on VM |

> **Recommendation**: Use OCI Bastion Service for all ad-hoc administrative access. For pipelines requiring sessions longer than 3 hours, combine with a hardened compute bastion.

## Usage

```hcl
module "bastion" {
  source = "../../modules/bastion"

  compartment_id   = var.compartment_id
  target_subnet_id = oci_core_subnet.private.id
  name             = "lz-bastion-prod"
  environment      = "prod"

  # Restrict to your corporate VPN/office CIDR
  client_cidr_allow_list = ["203.0.113.0/24"]

  max_session_ttl_seconds = 3600  # 1 hour

  tags = { "managed-by" = "terraform" }
}
```

### Connecting to a Private Instance

After deploying, use the Bastion OCID to create a session via OCI CLI:

```bash
# 1. Create a Managed SSH session
oci bastion session create-managed-ssh \
  --bastion-id <bastion-ocid> \
  --target-resource-id <instance-ocid> \
  --target-os-username opc \
  --ssh-public-key-file ~/.ssh/id_rsa.pub \
  --session-ttl 3600

# 2. Get the SSH command from session details
oci bastion session get --session-id <session-ocid> \
  --query 'data."ssh-metadata".command' --raw-output

# 3. Connect (replace <privateKey> with your key path)
ssh -i ~/.ssh/id_rsa \
  -o ProxyCommand="ssh -i ~/.ssh/id_rsa -W %h:%p -p 22 <session-ocid>@host.bastion.<region>.oci.oraclecloud.com" \
  -p 22 opc@<private-ip>
```

### Required: Enable Bastion Plugin on Target Instance

The target instance must have the Bastion plugin enabled:

```hcl
resource "oci_core_instance" "app" {
  # ...
  agent_config {
    plugins_config {
      name          = "Bastion"
      desired_state = "ENABLED"
    }
  }
}
```

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| `compartment_id` | Compartment OCID | `string` | required |
| `target_subnet_id` | Subnet OCID for target instances | `string` | required |
| `name` | Bastion name (immutable after creation) | `string` | `"lz-bastion"` |
| `environment` | Environment label for tags | `string` | `"dev"` |
| `client_cidr_allow_list` | Source CIDRs allowed for sessions | `list(string)` | required |
| `max_session_ttl_seconds` | Max session TTL (1800–10800) | `number` | `3600` |
| `create_sessions` | Pre-create sessions for instances | `bool` | `false` |
| `target_instances` | Map of instances for sessions | `map(object)` | `{}` |
| `tags` | Free-form tags | `map(string)` | `{}` |

## Outputs

| Name | Description |
|------|-------------|
| `bastion_id` | Bastion OCID |
| `bastion_name` | Bastion name |
| `session_ssh_commands` | SSH commands per session (if sessions created) |
| `max_session_ttl_seconds` | Configured TTL |

## Security Notes

- **Never use `0.0.0.0/0` in `client_cidr_allow_list`** — the module enforces this with a validation rule.
- Sessions are logged in OCI Audit Logs automatically — no additional configuration needed.
- The Bastion service itself does not require a public IP on your instance; it routes through OCI's internal network.
