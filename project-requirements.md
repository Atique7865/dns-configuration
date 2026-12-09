# Task: Create a Complete Production-Oriented DNS Server Configuration Guide for hasan.com

Act as a Senior Linux System Administrator, DNS Engineer, and Red Hat Enterprise Linux expert.

I want you to create a professional, detailed, step-by-step `README.md` file for configuring my own authoritative DNS infrastructure using two Red Hat Enterprise Linux 9 servers.

The domain name is **hasan.com** (not hasa.com).

The domain is purchased from GoDaddy. I want to host and manage my DNS infrastructure on my own two public-facing RHEL servers using BIND DNS.

Your job is to document the entire implementation, from initial server preparation to final public DNS verification.

## 1. Infrastructure Details

Use the following assumed infrastructure throughout the README.

| Component | Configuration |
|---|---|
| Domain | hasan.com |
| Domain Registrar | GoDaddy |
| Operating System | RHEL 9 |
| DNS Software | BIND |
| Primary DNS Hostname | ns1.hasan.com |
| Primary Public IP | 203.0.113.10 |
| Secondary DNS Hostname | ns2.hasan.com |
| Secondary Public IP | 198.51.100.20 |
| DNS Port | TCP/UDP 53 |
| Zone Transfer | AXFR / IXFR |
| Authentication | TSIG HMAC-SHA256 |

IMPORTANT: These IP addresses are documentation-only TEST-NET addresses, not usable public IPs. Clearly explain that I must replace them with my actual static public IP addresses obtained from my ISP before production deployment.

Assume both servers are independently reachable from the Internet and have appropriate firewall and routing configurations.

## 2. README Structure

Create the README with the following sections.

### Section 1: Introduction and Architecture

- Explain what we are building.
- Explain Authoritative DNS.
- Explain Primary DNS and Secondary DNS.
- Explain why two DNS servers are required.
- Explain the difference between DNS Server, Name Server, Domain Registrar, DNS Zone, and Zone File.
- Include a professional Mermaid architecture diagram.
- Explain the complete DNS resolution process from a client to the authoritative DNS servers.

### Section 2: Server Preparation

Provide commands for BOTH RHEL servers:

- Set hostname.
- Configure static IP addresses or explain the appropriate network configuration.
- Verify public IP connectivity.
- Update the operating system.
- Install required packages.
- Verify BIND installation.
- Check SELinux status.
- Check firewall status.
- Explain required network ports.

Use actual commands with separate Primary and Secondary Server labels.

### Section 3: Primary DNS Server Configuration

Configure the first RHEL server as the Primary DNS Server.

Explain every command and configuration file.

Include:

- Installing BIND.
- Understanding `/etc/named.conf`.
- Configuring BIND listening interfaces.
- Configuring authoritative-only DNS.
- Disabling public recursion.
- Configuring query permissions.
- Creating the DNS Zone.
- Configuring the Primary DNS Server.

Explain every important BIND directive.

### Section 4: TSIG Authentication

Configure secure Zone Transfer authentication.

Use:

`tsig-keygen -a hmac-sha256 hasan-transfer`

Explain:

- What TSIG is.
- Why TSIG is needed.
- How to generate a key.
- How to securely distribute the key to the Secondary DNS Server.
- How to protect the key file.
- Why the key must never be committed to GitHub.
- How to configure the key in both servers.

Never place a real secret in the README. Use placeholders and instruct the administrator to generate their own key.

### Section 5: Primary DNS Zone File

Create:

`/var/named/hasan.com.zone`

Include:

- SOA record.
- NS records.
- A records.
- MX record as an optional example.
- TTL.
- Serial number.
- Refresh.
- Retry.
- Expire.
- Negative caching TTL.

Use the following nameservers:

- ns1.hasan.com
- ns2.hasan.com

Explain every record in Bangla.

Explain why the serial number must be incremented whenever the zone is changed.

### Section 6: Primary DNS Zone Configuration

Configure the Primary Zone in `/etc/named.conf`.

Include:

- `type master` or the currently appropriate BIND terminology.
- Zone file location.
- `allow-query`.
- `allow-transfer`.
- TSIG key authentication.
- `also-notify`.
- Secure transfer restrictions.

Only the authorized Secondary DNS server should be able to transfer the zone.

Do not allow unrestricted AXFR.

### Section 7: Secondary DNS Server Configuration

Configure the second RHEL server as a Secondary DNS Server.

Include:

- Installing BIND.
- Configuring `/etc/named.conf`.
- Configuring the same TSIG key.
- Configuring `type slave` or the currently appropriate BIND terminology.
- Configuring `masters` or the currently appropriate BIND syntax.
- Configuring the Primary DNS IP.
- Configuring the transferred zone file location.
- Configuring `/var/named/slaves/`.
- Correct ownership and permissions.
- SELinux considerations.

Explain why the Secondary DNS server does not require a manually created authoritative zone file.

### Section 8: Automatic Zone Transfer

Explain the complete Primary-to-Secondary synchronization process.

Demonstrate:

1. How the Primary DNS server updates a DNS record.
2. How to increment the SOA serial number.
3. How NOTIFY works.
4. How the Secondary checks the SOA serial number.
5. How AXFR and IXFR work.
6. How the Secondary receives and stores updated zone data.

Include commands such as:

- `rndc reload`
- `rndc retransfer`
- `dig SOA`
- `dig AXFR`
- `journalctl -u named`

Explain how to verify automatic synchronization.

### Section 9: GoDaddy Domain Configuration

This is a very important section.

Explain the difference between:

1. Registering custom child nameservers / hostnames.
2. Creating Glue Records.
3. Changing the domain's authoritative nameserver delegation.

Give step-by-step GoDaddy instructions.

Register these custom hostnames:

- ns1.hasan.com → 203.0.113.10
- ns2.hasan.com → 198.51.100.20

Then explain how to configure `hasan.com` to use:

- ns1.hasan.com
- ns2.hasan.com

Use GoDaddy's Hostnames and Nameservers settings where applicable.

Clearly distinguish registrar-side Glue Records from DNS A and NS records in the BIND Zone File.

Include a warning that changing nameservers can affect existing website and email DNS records.

Do not assume GoDaddy automatically creates the BIND zone file.

### Section 10: Firewall Configuration

Configure firewalld on both servers.

Explain:

- UDP port 53.
- TCP port 53.
- Why TCP 53 is required for zone transfers.
- How to allow the required traffic.
- How to restrict management access.
- How to verify firewall rules.

Include commands such as:

`firewall-cmd --permanent --add-service=dns`

`firewall-cmd --reload`

Also explain that cloud firewalls, upstream routers, and ISP filtering must be checked.

### Section 11: SELinux Configuration

Keep SELinux in enforcing mode.

Explain:

- How BIND works with SELinux.
- Correct zone file ownership.
- Correct file permissions.
- SELinux file contexts.
- How to investigate AVC denials.

Do not recommend disabling SELinux as a troubleshooting shortcut.

### Section 12: DNS Testing and Verification

Provide complete testing procedures.

Test Primary DNS:

`dig @203.0.113.10 hasan.com SOA`

`dig @203.0.113.10 hasan.com NS`

Test Secondary DNS:

`dig @198.51.100.20 hasan.com SOA`

`dig @198.51.100.20 hasan.com NS`

Test delegation:

`dig NS hasan.com`

`dig +trace hasan.com`

Test TCP:

`dig +tcp @203.0.113.10 hasan.com SOA`

Test Zone Transfer using the authorized TSIG key.

Explain expected outputs and what each test proves.

Include external verification commands that can be run from another Linux machine.

### Section 13: DNS Failure and High Availability Testing

Create realistic failure scenarios.

Scenario A:
- Primary DNS server is stopped.
- Test whether Secondary DNS continues answering authoritative queries.

Scenario B:
- Primary DNS server is restarted.
- Verify that the Secondary receives updates.

Scenario C:
- Change a DNS A record on Primary.
- Verify automatic synchronization.

Scenario D:
- Try unauthorized Zone Transfer.
- Verify that it is rejected.

Explain the difference between Secondary DNS availability and automatic Primary-to-Secondary failover.

### Section 14: Troubleshooting

Create a troubleshooting table covering:

- named service not starting.
- Zone file syntax errors.
- Incorrect SOA serial number.
- Zone transfer failures.
- TSIG authentication failures.
- Firewall blocking DNS.
- SELinux permission issues.
- DNS delegation problems.
- Incorrect Glue Records.
- DNS resolution returning SERVFAIL.
- Secondary serving expired zone data.

Include useful commands:

`named-checkconf`

`named-checkzone`

`rndc status`

`rndc reload`

`journalctl -xeu named`

`ss -tulnp`

`dig`

`nslookup`

### Section 15: Production Security Best Practices

Explain:

- Disable public DNS recursion.
- Restrict zone transfers.
- Use TSIG.
- Keep SELinux enforcing.
- Keep BIND updated.
- Use strong SSH authentication.
- Restrict SSH management access.
- Back up zone files.
- Monitor DNS logs.
- Consider DNSSEC after basic DNS delegation works.
- Keep Primary and Secondary DNS servers in separate physical locations or networks where possible.
- Configure accurate system time synchronization.

Explain that PTR records for public IPs are normally controlled by the ISP or IP address owner.

### Section 16: Final Architecture and Checklist

Include:

- Final infrastructure table.
- Final Mermaid architecture diagram.
- Primary DNS checklist.
- Secondary DNS checklist.
- GoDaddy checklist.
- Security checklist.
- Production readiness checklist.

## 3. Documentation Requirements

Follow these rules:

1. Write the README in clear, professional Bangla.
2. Keep all Linux commands and configuration directives in English.
3. Explain every command and configuration block.
4. Separate Primary DNS and Secondary DNS commands clearly.
5. Include expected outputs after important commands.
6. Include Mermaid diagrams for architecture and Zone Transfer.
7. Use proper Markdown headings, tables, code blocks, and warnings.
8. Do not skip any important configuration steps.
9. Do not invent IP addresses as real production addresses.
10. Use consistent domain naming everywhere: `hasan.com`.
11. Do not use `hasa.com`.
12. Clearly distinguish documentation placeholders from production values.
13. Use official Red Hat RHEL 9 documentation and official GoDaddy documentation as references.
14. Mention any version-dependent BIND syntax differences and verify configuration against the installed RHEL 9 BIND version.

## 4. Quality and Validation Requirements

Before completing README.md:

- Review all configuration examples for consistency.
- Verify that the Primary and Secondary configurations use matching TSIG keys.
- Verify that the Secondary references the correct Primary IP.
- Verify that NS records match the GoDaddy delegation.
- Verify that Glue Record IPs match the actual nameserver IPs.
- Verify that Zone File paths match named.conf.
- Verify that all DNS records use the correct domain.
- Check that firewall and SELinux instructions are appropriate for RHEL 9.
- Avoid contradictory commands or duplicate configuration blocks.
- Explain any command that must be executed on a specific server.

Do not claim to have tested commands against real servers unless you actually have access to those servers.

## 5. GitHub Repository Requirements

Create the following project structure:

```text
hasan-com-dns-infrastructure/
│
├── README.md
│
├── diagrams/
│   ├── dns-architecture.mmd
│   └── zone-transfer.mmd
│
├── configs/
│   ├── primary-named.conf.example
│   ├── secondary-named.conf.example
│   └── hasan.com.zone.example
│
├── scripts/
│   ├── validate-primary.sh
│   └── validate-secondary.sh
│
└── .gitignore
```

Keep all configuration examples free of real credentials and private TSIG secrets.

The validation scripts must be safe: they should perform checks only and must not overwrite existing configuration files or restart production services.

The `.gitignore` must exclude secret files, private keys, generated reports, and backup files.

## 6. Final Deliverables

I expect you to:

1. Create a complete professional `README.md`.
2. Create the example configuration files.
3. Create the Mermaid architecture diagrams.
4. Create safe validation scripts.
5. Create a `.gitignore`.
6. Review all generated files for consistency.
7. Provide a summary of the files created.
8. Provide Git commands to commit and push the project to my GitHub repository.

Do not attempt to log in to GoDaddy, modify live DNS, connect to public servers, or deploy anything automatically. This task is to create documentation and example configuration files only.

The final result should look like a professional real-world DNS infrastructure implementation project suitable for a Linux System Administrator or DevOps Engineer portfolio.