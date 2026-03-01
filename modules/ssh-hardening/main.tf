##############################################################################
# Module: ssh-hardening
# Description: Generates a cloud-init script (user_data) that hardens
#              sshd_config, sets IMDS iptables protection, configures
#              firewalld, and applies CIS-aligned kernel parameters.
#
# Usage: Pass the output `user_data_base64` to your OCI compute instance's
#        metadata.user_data field.
#
# CIS Oracle Linux Benchmark controls covered:
#   5.2.1  - Ensure permissions on /etc/ssh/sshd_config are configured
#   5.2.4  - Ensure SSH Protocol is set to 2
#   5.2.5  - Ensure SSH LogLevel is appropriate
#   5.2.7  - Ensure SSH MaxAuthTries is set to 4 or less
#   5.2.8  - Ensure SSH IgnoreRhosts is enabled
#   5.2.9  - Ensure SSH HostbasedAuthentication is disabled
#   5.2.10 - Ensure SSH root login is disabled
#   5.2.11 - Ensure SSH PermitEmptyPasswords is disabled
#   5.2.14 - Ensure SSH LoginGraceTime is set to one minute or less
#   5.2.15 - Ensure SSH warning banner is configured
##############################################################################

terraform {
  required_version = ">= 1.5"
}

locals {
  # -------------------------------------------------------------------------
  # sshd_config — CIS-hardened settings
  # -------------------------------------------------------------------------
  sshd_config = <<-SSHD
    # /etc/ssh/sshd_config — managed by Terraform cloud-init
    # DO NOT EDIT MANUALLY

    # Protocol & Logging
    Protocol 2
    LogLevel VERBOSE

    # Authentication
    PermitRootLogin no
    PasswordAuthentication ${var.allow_password_auth ? "yes" : "no"}
    PubkeyAuthentication yes
    PermitEmptyPasswords no
    ChallengeResponseAuthentication no
    UsePAM yes

    # Brute-force mitigation
    MaxAuthTries ${var.max_auth_tries}
    LoginGraceTime ${var.login_grace_time}
    MaxSessions ${var.max_sessions}
    MaxStartups 10:30:60

    # Disable risky features
    IgnoreRhosts yes
    HostbasedAuthentication no
    PermitUserEnvironment no
    X11Forwarding no
    AllowAgentForwarding no
    AllowTcpForwarding ${var.allow_tcp_forwarding ? "yes" : "no"}
    PrintLastLog yes
    TCPKeepAlive yes

    # Session timeout
    ClientAliveInterval ${var.client_alive_interval}
    ClientAliveCountMax ${var.client_alive_count_max}

    # Ciphers & MACs (exclude weak algorithms)
    Ciphers aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr
    MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,hmac-sha2-512,hmac-sha2-256
    KexAlgorithms curve25519-sha256@libssh.org,ecdh-sha2-nistp521,ecdh-sha2-nistp384,diffie-hellman-group-exchange-sha256

    # Banner
    Banner /etc/ssh/banner.txt

    # Subsystem
    Subsystem sftp /usr/lib/openssh/sftp-server
    SSHD

  # -------------------------------------------------------------------------
  # SSH banner
  # -------------------------------------------------------------------------
  ssh_banner = <<-BANNER
    **************************************************************************
    *  AUTHORIZED ACCESS ONLY                                                *
    *  This system is monitored. Unauthorized access is strictly prohibited  *
    *  and will be prosecuted to the full extent of the law.                 *
    **************************************************************************
    BANNER

  # -------------------------------------------------------------------------
  # cloud-init script
  # -------------------------------------------------------------------------
  cloud_init_script = <<-CLOUDINIT
    #!/bin/bash
    set -euo pipefail
    exec > >(tee /var/log/oci-secure-init.log) 2>&1

    echo "=== OCI Secure Linux: Starting hardening at $(date) ==="

    # -----------------------------------------------------------------------
    # 1. SSH Configuration Hardening
    # -----------------------------------------------------------------------
    echo "[1/6] Hardening SSH..."

    # Backup original config
    cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak.$(date +%Y%m%d)

    # Write hardened config
    cat > /etc/ssh/sshd_config << 'ENDSSH'
    ${indent(4, local.sshd_config)}
    ENDSSH

    # Restrict permissions (CIS 5.2.1)
    chmod 600 /etc/ssh/sshd_config
    chown root:root /etc/ssh/sshd_config

    # Write banner
    cat > /etc/ssh/banner.txt << 'ENDBANNER'
    ${indent(4, local.ssh_banner)}
    ENDBANNER

    # Validate config before restarting
    sshd -t && systemctl restart sshd
    echo "[1/6] SSH hardening complete."

    # -----------------------------------------------------------------------
    # 2. Protect Instance Metadata Service (IMDS)
    #    Only root should access 169.254.169.254 (credentials, metadata)
    # -----------------------------------------------------------------------
    echo "[2/6] Configuring IMDS protection..."

    # Block non-root access to IMDS
    iptables -A OUTPUT -m owner ! --uid-owner root -d 169.254.169.254 -j DROP

    # Protect iSCSI boot volume access
    iptables -A OUTPUT -m owner ! --uid-owner root -d 169.254.0.2 -j DROP
    iptables -A OUTPUT -m owner ! --uid-owner root -d 169.254.2.0/24 -j DROP

    # Persist iptables rules across reboots
    if command -v iptables-save &>/dev/null; then
      iptables-save > /etc/iptables/rules.v4 2>/dev/null || \
      iptables-save > /etc/sysconfig/iptables 2>/dev/null || true
    fi

    # For Oracle Linux 8+ with firewalld: ensure iptables rules are loaded on boot
    if systemctl is-active --quiet firewalld; then
      firewall-cmd --permanent --direct --add-rule ipv4 filter OUTPUT 0 \
        -m owner ! --uid-owner root -d 169.254.169.254 -j DROP 2>/dev/null || true
      firewall-cmd --reload 2>/dev/null || true
    fi
    echo "[2/6] IMDS protection configured."

    # -----------------------------------------------------------------------
    # 3. firewalld Configuration
    # -----------------------------------------------------------------------
    echo "[3/6] Configuring firewalld..."

    if systemctl is-available firewalld; then
      systemctl enable --now firewalld

      # Drop everything, then allow only what's needed
      firewall-cmd --set-default-zone=drop

      # Allow specific services/ports
      %{~ for port in var.allowed_ports ~}
      firewall-cmd --permanent --zone=drop --add-port=${port}/tcp
      %{~ endfor ~}

      # Allow SSH only if explicitly enabled (prefer Bastion instead)
      %{~ if var.allow_ssh_in_firewall ~}
      firewall-cmd --permanent --zone=drop --add-service=ssh
      %{~ endif ~}

      # Allow established connections
      firewall-cmd --permanent --direct --add-rule ipv4 filter INPUT 0 \
        -m state --state ESTABLISHED,RELATED -j ACCEPT

      # Apply all changes
      firewall-cmd --reload
      echo "[3/6] firewalld configured."
    else
      echo "[3/6] firewalld not available, skipping."
    fi

    # -----------------------------------------------------------------------
    # 4. CIS Kernel Parameters (sysctl)
    # -----------------------------------------------------------------------
    echo "[4/6] Applying CIS sysctl settings..."

    cat > /etc/sysctl.d/99-oci-cis-hardening.conf << 'ENDSYSCTL'
    # OCI CIS Hardening - Network Parameters
    # Disable IP forwarding (unless this is a router)
    net.ipv4.ip_forward = 0
    net.ipv6.conf.all.forwarding = 0

    # Disable source routing
    net.ipv4.conf.all.accept_source_route = 0
    net.ipv4.conf.default.accept_source_route = 0
    net.ipv6.conf.all.accept_source_route = 0

    # Enable SYN cookies (SYN flood protection)
    net.ipv4.tcp_syncookies = 1

    # Disable ICMP redirects
    net.ipv4.conf.all.send_redirects = 0
    net.ipv4.conf.default.send_redirects = 0
    net.ipv4.conf.all.accept_redirects = 0
    net.ipv4.conf.default.accept_redirects = 0
    net.ipv6.conf.all.accept_redirects = 0

    # Enable RFC 1337 (TIME-WAIT assassination protection)
    net.ipv4.tcp_rfc1337 = 1

    # Log martian packets
    net.ipv4.conf.all.log_martians = 1
    net.ipv4.conf.default.log_martians = 1

    # Ignore broadcast pings
    net.ipv4.icmp_echo_ignore_broadcasts = 1

    # Disable IPv6 if not needed
    ${var.disable_ipv6 ? "net.ipv6.conf.all.disable_ipv6 = 1\nnet.ipv6.conf.default.disable_ipv6 = 1" : "# IPv6 enabled"}

    # Kernel hardening
    kernel.randomize_va_space = 2
    kernel.dmesg_restrict = 1
    fs.suid_dumpable = 0
    ENDSYSCTL

    sysctl --system
    echo "[4/6] sysctl hardening applied."

    # -----------------------------------------------------------------------
    # 5. Disable unnecessary services
    # -----------------------------------------------------------------------
    echo "[5/6] Disabling unnecessary services..."

    SERVICES_TO_DISABLE="avahi-daemon cups rpcbind nfs-server rsyncd"
    for svc in $SERVICES_TO_DISABLE; do
      if systemctl list-unit-files "$svc.service" &>/dev/null; then
        systemctl disable --now "$svc" 2>/dev/null || true
        echo "  Disabled: $svc"
      fi
    done
    echo "[5/6] Services disabled."

    # -----------------------------------------------------------------------
    # 6. Password policy (PAM + /etc/login.defs)
    # -----------------------------------------------------------------------
    echo "[6/6] Applying password policies..."

    # /etc/login.defs
    sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS   90/' /etc/login.defs
    sed -i 's/^PASS_MIN_DAYS.*/PASS_MIN_DAYS   7/'  /etc/login.defs
    sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE   14/' /etc/login.defs

    echo "[6/6] Password policies applied."

    echo "=== OCI Secure Linux: Hardening complete at $(date) ==="
    CLOUDINIT
}

# Render and base64-encode the cloud-init script for use in OCI compute metadata
resource "local_file" "cloud_init" {
  content  = local.cloud_init_script
  filename = "${path.module}/rendered/cloud-init.sh"
}
