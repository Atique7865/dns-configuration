#!/usr/bin/env bash
# Read-only checks: no edits, reloads, restarts, or remote connections.
set -u
conf=${1:-/etc/named.conf}
zone=${2:-/var/named/hasan.com.zone}
failed=0
for tool in named-checkconf named-checkzone; do
  if ! command -v "$tool" >/dev/null 2>&1; then echo "ERROR: $tool not installed"; exit 2; fi
done
if [[ ! -r "$conf" ]]; then echo "ERROR: cannot read config: $conf"; exit 2; fi
if [[ ! -r "$zone" ]]; then echo "ERROR: cannot read zone: $zone"; exit 2; fi
echo "Checking named configuration: $conf"
named-checkconf "$conf" || failed=1
echo "Checking hasan.com zone: $zone"
named-checkzone hasan.com "$zone" || failed=1
if [[ -r /etc/named/hasan-transfer.key ]]; then
  stat -c '%A %U:%G %n' /etc/named/hasan-transfer.key
  echo "Key contents are hidden; verify restrictive mode (0640 root:named or tested 0600) and named read access."
else
  echo "NOTE: private TSIG key missing; configure it before service use."
fi
exit "$failed"
