#!/usr/bin/env bash
# Read-only checks: no edits, reloads, restarts, or remote connections.
set -u
conf=${1:-/etc/named.conf}
if ! command -v named-checkconf >/dev/null 2>&1; then echo "ERROR: named-checkconf not installed"; exit 2; fi
if [[ ! -r "$conf" ]]; then echo "ERROR: cannot read config: $conf"; exit 2; fi
echo "Checking named configuration: $conf"
named-checkconf "$conf" || exit $?
if [[ -d /var/named/slaves ]]; then
  stat -c '%A %U:%G %n' /var/named/slaves
  echo "No directory or transferred zone files were changed."
else
  echo "NOTE: /var/named/slaves absent; create it with package-correct owner/context before transfer."
fi
if [[ -r /etc/named/hasan-transfer.key ]]; then
  stat -c '%A %U:%G %n' /etc/named/hasan-transfer.key
  echo "Key contents are hidden; verify restrictive mode (0640 root:named or tested 0600) and named read access."
else
  echo "NOTE: private TSIG key missing; configure it before service use."
fi
