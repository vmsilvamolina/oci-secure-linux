# OCI Secure Linux — Architecture Diagrams

Render with any Mermaid viewer (GitHub, VS Code + Mermaid extension, Notion).

---

## Security Layers Overview

```mermaid
graph TD
    subgraph OS["🖥️ Inside the Instance (OS Layer)"]
        SSH["🔐 sshd_config\nNo root login\nKey-based only\nMax 3 auth tries\nWeak ciphers disabled"]
        FW["🔥 firewalld\nDefault: DROP zone\nOnly app ports open\nNo SSH from internet"]
        IMDS["🔒 iptables IMDS\nBlocks non-root access\nto 169.254.169.254\n(credential theft prevention)"]
        SYSCTL["⚙️ sysctl hardening\nSYN flood protection\nNo IP forwarding\nICMP redirect blocked\nASLR enabled"]
    end

    subgraph OCI["☁️ OCI Platform Layer"]
        NSG["🛡️ Network Security Group\nVNIC-level rules\nLeast-privilege ingress\nNo 0.0.0.0/0 SSH\niSCSI egress allowed"]
        BAS["🚪 OCI Bastion Service\nManaged SSH access\nIAM-controlled sessions\nTTL enforced (max 3h)\nNo public IP needed"]
        VSS["🔍 Vulnerability Scanning\nCVE detection\nCIS Benchmark check\nPort scanning\nOCI Agent plugin"]
        OSMS["📦 OS Management\nAutomated patching\nSecurity patches weekly\nBug fix patches monthly\nCompliance reporting"]
    end

    Admin["👤 Admin / DevOps"] -->|"Bastion Session\n(from allowed CIDR only)"| BAS
    BAS -->|"SSH ProxyJump\n(internal OCI network)"| OS
    Internet["🌐 Internet"] -->|"HTTPS/443 only"| NSG
    NSG --> OS
    VSS -->|"Agent plugin reads\npackage list"| OS
    OSMS -->|"Agent plugin installs\napproved patches"| OS

    style OS fill:#e3f2fd,stroke:#1565C0
    style OCI fill:#e8f5e9,stroke:#2E7D32
```

---

## Access Flow: SSH via OCI Bastion

```mermaid
sequenceDiagram
    participant Admin as 👤 Admin
    participant OCI_IAM as OCI IAM
    participant Bastion as OCI Bastion Service
    participant Instance as 🖥️ Private Instance

    Admin->>OCI_IAM: Authenticate (API key / session token)
    OCI_IAM-->>Admin: Token

    Admin->>Bastion: Create session\n(instance OCID + SSH pub key + TTL)
    Bastion->>OCI_IAM: Verify IAM permissions\n(use bastion-sessions)
    OCI_IAM-->>Bastion: Authorized
    Bastion-->>Admin: Session OCID + SSH ProxyJump command

    Admin->>Bastion: SSH with ProxyJump\n(session-ocid@host.bastion.region.oci.oraclecloud.com)
    Bastion->>Instance: Forward SSH\n(private IP, port 22, opc user)
    Instance-->>Admin: Shell access

    Note over Bastion: Session auto-terminates\nafter configured TTL (≤3h)
    Note over Instance: No public IP\nNo direct internet exposure
```

---

## Module Dependency Graph

```mermaid
graph LR
    SSH[ssh-hardening\nGenerates cloud-init]
    NSG[nsg-compute\nVNIC-level firewall]
    BAS[bastion\nSSH access gateway]
    VSS[vulnerability-scanning\nCVE detection]
    OSMS[os-management\nAuto-patching]
    INST[oci_core_instance\nOracle Linux VM]

    SSH -->|user_data_base64\nmetadata.user_data| INST
    NSG -->|nsg_id\ncreate_vnic_details.nsg_ids| INST
    BAS -->|target_subnet_id\nBAST plugin on instance| INST
    VSS -->|target_compartment_id\nVSS plugin on instance| INST
    OSMS -->|managed_instance_group_id\nOSMS plugin on instance| INST

    style INST fill:#fff9c4,stroke:#F57F17
    style SSH fill:#bbdefb
    style NSG fill:#c8e6c9
    style BAS fill:#f8bbd0
    style VSS fill:#e1bee7
    style OSMS fill:#ffccbc
```

---

## CIS Benchmark Coverage Map

```mermaid
mindmap
  root((CIS Oracle Linux\nBenchmark))
    Section 5 - Access Control
      5.2.1 sshd_config permissions
      5.2.4 SSH Protocol 2
      5.2.5 SSH LogLevel VERBOSE
      5.2.7 MaxAuthTries ≤ 4
      5.2.8 IgnoreRhosts yes
      5.2.9 HostbasedAuth no
      5.2.10 PermitRootLogin no
      5.2.11 PermitEmptyPasswords no
      5.2.14 LoginGraceTime 60
      5.2.15 SSH Banner
    Section 3 - Network Config
      3.1 IP forwarding disabled
      3.2 Source routing disabled
      3.3 ICMP redirects blocked
      3.4 SYN cookies enabled
    Section 6 - Logging
      6.1 syslog configured
      6.2 Auth log monitored
    OCI Platform
      NSG least-privilege
      Bastion IAM sessions
      VSS CVE scanning
      OSMS patch compliance
```
