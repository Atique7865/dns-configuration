# hasan.com Authoritative DNS অবকাঠামো

এই প্রকল্পে দুইটি RHEL 9/BIND server-এর জন্য implementation guide, configuration examples ও safe read-only validation scripts আছে। কোনো live system-এ প্রয়োগ করা হয়নি।

> **গুরুত্বপূর্ণ:** 203.0.113.10, 198.51.100.20, 192.0.2.80 ও 192.0.2.25 documentation-only TEST-NET address; production-এ routable নয়। ISP-প্রদত্ত প্রকৃত static public IP প্রতিটি config, zone, firewall ও GoDaddy glue-তে বসাতে হবে।

## ১. পরিচিতি ও architecture

GoDaddy-তে নিবন্ধিত hasan.com-এর authoritative zone নিজস্ব দুইটি public-facing RHEL 9/BIND server-এ রাখা হবে। Primary-তে zone সম্পাদনা হয়, Secondary TSIG-সুরক্ষিত AXFR/IXFR দিয়ে copy নিয়ে নিজেও authoritative answer দেয়। দুই NS একটি server/network ব্যর্থ হলে অন্যটির answer পাওয়ার সুযোগ দেয়; এটি স্বয়ংক্রিয় Primary promotion নয়।

| পরিভাষা | অর্থ |
|---|---|
| DNS Server | DNS query ও transfer সেবা দেওয়া host/software |
| Name Server | domain delegation-এ ঘোষিত authoritative server hostname |
| Domain Registrar | registration, glue ও delegation পরিচালনা করে; এখানে GoDaddy |
| DNS Zone | DNS namespace-এর প্রশাসিত record set |
| Zone File | BIND zone data-র text source |

~~~mermaid
flowchart LR
 C[Client] --> R[Recursive resolver]
 R --> G[Root .com ও GoDaddy delegation]
 G --> A[ns1.hasan.com Primary<br/>203.0.113.10 TEST-NET]
 G --> B[ns2.hasan.com Secondary<br/>198.51.100.20 TEST-NET]
 A -. TSIG NOTIFY AXFR IXFR .-> B
~~~

Client recursive resolver-কে জিজ্ঞেস করে। Cache miss হলে resolver root, .com এবং hasan.com delegation অনুসরণ করে। ns1/ns2 hasan.com-এর ভেতরের hostname হওয়ায় .com parent-এ glue তাদের IP জানায়। Resolver authoritative server-কে query করে; recursive resolver TTL মেনে উত্তর cache করে client-কে দেয়। Registrar DNS query serve করে না।

চিত্র: [Architecture](diagrams/dns-architecture.mmd), [Zone transfer](diagrams/zone-transfer.mmd)।

## ২. Server preparation

Static address, interface ও gateway ISP/provider-এর তথ্য অনুযায়ী NetworkManager দিয়ে ঠিক করুন; অনুমান করে address দেবেন না। Cloud firewall, router/NAT ও ISP port filtering-ও যাচাই করুন।

### Primary — ns1.hasan.com

~~~bash
sudo hostnamectl set-hostname ns1.hasan.com
hostnamectl
ip -br address
ip route
curl -4 https://ifconfig.me
sudo dnf update -y
sudo dnf install -y bind bind-utils
named -V
rpm -q bind bind-utils
getenforce
systemctl is-active firewalld
~~~

### Secondary — ns2.hasan.com

~~~bash
sudo hostnamectl set-hostname ns2.hasan.com
hostnamectl
ip -br address
ip route
curl -4 https://ifconfig.me
sudo dnf update -y
sudo dnf install -y bind bind-utils
named -V
rpm -q bind bind-utils
getenforce
systemctl is-active firewalld
~~~

hostnamectl hostname বসায়; ip address/route দেখায়; curl public egress IP দেখায়—ISP-র static IP-র সঙ্গে মিলিয়ে নিন। dnf update/install করে; named -V version দেখায়। getenforce-এ Enforcing এবং firewalld-এ active প্রত্যাশিত। DNS-এ TCP ও UDP 53 inbound/outbound লাগে; SSH শুধু admin network-এ সীমিত রাখুন।

## ৩. Primary BIND setup

RHEL 9 package হলো bind, daemon named, config /etc/named.conf। configs/primary-named.conf.example vendor config-এ merge করার fragment; পুরো ফাইল overwrite করবেন না। options-এ listen interface, authoritative-only recursion no, public allow-query, allow-recursion none এবং default transfer deny রয়েছে। any listener সব interface-এ bind করে; প্রয়োজন হলে actual service IP নির্দিষ্ট করুন।

~~~bash
sudo dnf install -y bind bind-utils
named -V
sudo systemctl enable --now named
sudo systemctl status named --no-pager
~~~

এগুলো বাস্তব host-এ service বদলায়; এখানে চালানো হয়নি। active (running) প্রত্যাশিত। RHEL 9 docs-এ type master/slave ব্যবহৃত; বর্তমান BIND-এ primary/secondary alias থাকতে পারে। installed version named -V, man named.conf দিয়ে যাচাই করুন।

## ৪. TSIG authentication

TSIG shared secret DNS transfer message authenticate ও integrity-check করে; encryption নয়। Secret GitHub, chat, log বা README-তে দেবেন না। Primary-তে key তৈরি করুন:

~~~bash
sudo install -d -o root -g named -m 0750 /etc/named
sudo sh -c 'umask 077; tsig-keygen -a hmac-sha256 hasan-transfer > /etc/named/hasan-transfer.key'
sudo chown root:named /etc/named/hasan-transfer.key
sudo chmod 0640 /etc/named/hasan-transfer.key
~~~

Requested command হলো tsig-keygen -a hmac-sha256 hasan-transfer। Generated block terminal-এ না ছাপিয়ে নিরাপদে file-এ রাখুন; root:named 0640 named group-কে read দেয়। Service access যাচাই করুন। একই key block নিরাপদ channel-এ Secondary-তে পাঠিয়ে একই path/permissions দিন। Config-এর include ওই private file পড়ে; key name hasan-transfer। Shell history-তে secret দেবেন না।

## ৫. Primary zone file

[Zone example](configs/hasan.com.zone.example) কপি করে /var/named/hasan.com.zone করুন। SOA MNAME হলো Primary; hostmaster.hasan.com. email hostmaster@hasan.com বোঝায়। Serial প্রতিটি পরিবর্তনে আগের চেয়ে বড় করুন; Secondary serial দেখে update নেয়। Refresh হলো serial check interval, retry failed check interval, expire Primary অনুপস্থিতিতে stale zone-এর সর্বোচ্চ মেয়াদ, শেষ SOA মান negative cache TTL। $TTL সাধারণ cache duration। NS authoritative server, A IPv4 address, MX mail exchanger ও priority নির্দেশ করে।

~~~dns
$TTL 3600
@ IN SOA ns1.hasan.com. hostmaster.hasan.com. (
  2026120901 ; serial
  3600       ; refresh
  900        ; retry
  1209600    ; expire
  300        ; negative caching TTL
)
  IN NS ns1.hasan.com.
  IN NS ns2.hasan.com.
ns1 IN A 203.0.113.10
ns2 IN A 198.51.100.20
@ IN A 192.0.2.80
@ IN MX 10 mail.hasan.com.
mail IN A 192.0.2.25
~~~

MX/mail উদাহরণ ঐচ্ছিক। TEST-NET values replace বা বাদ দিন।

~~~bash
sudo chown root:named /var/named/hasan.com.zone
sudo chmod 0640 /var/named/hasan.com.zone
sudo restorecon -v /var/named/hasan.com.zone
sudo named-checkzone hasan.com /var/named/hasan.com.zone
~~~

শেষ command-এ zone serial ও OK প্রত্যাশিত।

## ৬. Primary zone configuration

Primary example-এর zone block-এ type master (RHEL 9 documented syntax), file hasan.com.zone (সম্পূর্ণ path /var/named/hasan.com.zone), public allow-query, TSIG-সীমিত allow-transfer এবং also-notify আছে। options-level allow-transfer none default-deny করে। NOTIFY Secondary-কে serial দেখতে বলে, data বহন করে না। only authorized Secondary-র key transfer-এ গ্রহণযোগ্য।

~~~bash
sudo named-checkconf /etc/named.conf
sudo named-checkzone hasan.com /var/named/hasan.com.zone
sudo rndc reload hasan.com
sudo rndc status
~~~

named-checkconf সফল হলে নীরব, checkzone-এ OK। rndc reload পরিবর্তন প্রয়োগ করে; checks সফল হওয়ার পর ব্যবহার করুন।

## ৭. Secondary setup

configs/secondary-named.conf.example merge করুন এবং একই private key দিন। type slave (RHEL 9 syntax; secondary alias version-নির্ভর), masters-এ Primary real IP ও TSIG key থাকে। file slaves/hasan.com.zone মানে /var/named/slaves/hasan.com.zone। Secondary manually zone file পায় না; named transfer-এ file তৈরি/আপডেট করে।

~~~bash
sudo dnf install -y bind bind-utils
sudo install -d -o named -g named -m 0750 /var/named/slaves
sudo restorecon -Rv /var/named/slaves
sudo named-checkconf /etc/named.conf
sudo systemctl enable --now named
sudo systemctl status named --no-pager
~~~

Directory owner/context named-কে লিখতে দিতে হবে। Secondary config transfer থেকে অন্যদের deny করে।

## ৮. Automatic zone transfer

Primary-তে record পরিবর্তন, serial increment, syntax check, rndc reload করুন। Primary NOTIFY পাঠায়; Secondary SOA serial জিজ্ঞেস করে; serial বেশি হলে IXFR delta, নইলে AXFR full zone TCP 53-এ নেয়। TSIG authenticate করে; Secondary slaves directory-তে রাখে।

~~~bash
# Primary
sudo rndc reload hasan.com
dig @127.0.0.1 hasan.com SOA +noall +answer
journalctl -u named --since "10 minutes ago" --no-pager
# Secondary
dig @127.0.0.1 hasan.com SOA +noall +answer
sudo rndc retransfer hasan.com
sudo journalctl -u named --since "10 minutes ago" --no-pager
~~~

দুই SOA serial সমান হলে sync হয়েছে। rndc retransfer manual troubleshooting action। TSIG key-file সহ AXFR:

~~~bash
dig -k /etc/named/hasan-transfer.key @203.0.113.10 hasan.com AXFR
~~~

dig -k support installed bind-utils version-এ যাচাই করুন; -y secret shell history-তে ফাঁস করতে পারে।

## ৯. GoDaddy domain configuration

Child hostname registration, glue, এবং authoritative delegation পৃথক কাজ। Child host হলো ns1/ns2 ও IP registrar-এ register; glue হলো .com parent-এ in-bailiwick hostname-এর IP; delegation হলো hasan.com-এর NS নির্বাচন। Glue registrar-side, BIND zone A record নয়, যদিও address মেলাতে হবে।

[GoDaddy nameserver পরিবর্তন](https://www.godaddy.com/help/change-my-domain-nameservers-664) এবং [DNS records](https://www.godaddy.com/help/manage-dns-records-680) নির্দেশনা:

1. GoDaddy domain DNS/Hostnames বা Register nameserver/Child nameservers-এ ns1.hasan.com → 203.0.113.10 এবং ns2.hasan.com → 198.51.100.20 register করুন। এগুলো TEST-NET; বাস্তব IP বসান।
2. Nameservers/Change Nameservers-এ custom nameserver বেছে ns1.hasan.com এবং ns2.hasan.com দিন।
3. Propagation-এর পরে dig NS hasan.com ও dig +trace hasan.com দিয়ে যাচাই করুন।

GoDaddy BIND zone file বানায় না। Zone-এর NS ও A record-এও একই বাস্তব IP দিন। Nameserver বদলালে existing website/email records প্রভাবিত হতে পারে; পুরনো A/AAAA, MX, TXT (SPF/DKIM/DMARC), CNAME ও verification records স্থানান্তর করুন। UI নাম পরিবর্তিত হলে বর্তমান GoDaddy documentation অনুসরণ করুন।

## ১০. Firewall

UDP 53 সাধারণ query-তে; TCP 53 বড়/truncated response ও AXFR/IXFR-এ লাগে। দুই server-এ চালান:

~~~bash
sudo firewall-cmd --permanent --add-service=dns
sudo firewall-cmd --reload
sudo firewall-cmd --list-services
sudo firewall-cmd --get-active-zones
~~~

dns service TCP/UDP 53 অনুমোদন করে। SSH admin IP/VPN-এ সীমিত রাখুন। Cloud firewall/security group, upstream router/NAT ও ISP filtering যাচাই করুন।

## ১১. SELinux

SELinux enforcing রাখুন, disable করবেন না। Master file root:named mode 0640; Secondary slaves directory named-writable ও standard SELinux context-এ রাখুন। restorecon default label ফিরিয়ে দেয়।

~~~bash
getenforce
ls -lZ /var/named/hasan.com.zone /var/named/slaves
sudo ausearch -m AVC -ts recent
sudo journalctl -t setroubleshoot --since today
~~~

AVC denial-এ path, owner, label ও named logs দেখুন; অন্ধভাবে policy generate করবেন না।

## ১২. DNS testing

TEST-NET-গুলো production IP দিয়ে বদলান। External Linux host থেকে পরীক্ষা করুন:

~~~bash
dig @203.0.113.10 hasan.com SOA
dig @203.0.113.10 hasan.com NS
dig @198.51.100.20 hasan.com SOA
dig @198.51.100.20 hasan.com NS
dig NS hasan.com
dig +trace hasan.com
dig +tcp @203.0.113.10 hasan.com SOA
dig @203.0.113.10 hasan.com A +norecurse
dig @198.51.100.20 hasan.com A +norecurse
nslookup -type=NS hasan.com
~~~

Authoritative answer-এ aa flag, সঠিক SOA serial, দুই NS প্রত্যাশিত। +trace delegation, +tcp TCP path, +norecurse authoritative-only response পরীক্ষা করে। dig NS recursive cache view হতে পারে। TSIG-authorized AXFR key-file option version support থাকলে dig -k দিয়ে পরীক্ষা করুন; unauthorized AXFR refused/failed হওয়া উচিত এবং zone data ফেরত নয়। বাস্তব server-এ কোনো command চালানো হয়নি।

## ১৩. Failure ও HA পরীক্ষা

শুধু lab/maintenance window-তে:

- **A Primary বন্ধ:** Primary-তে systemctl stop named; বাহ্যিক host থেকে Secondary-র SOA জিজ্ঞেস করুন; Secondary answer করবে। পরে Primary start করুন।
- **B restart:** Primary-তে systemctl restart named; serial ও Secondary journal যাচাই।
- **C record change:** Primary A record বদল, serial বৃদ্ধি, check ও reload; দুই server-এ নতুন A ও একই serial দেখুন।
- **D unauthorized AXFR:** key ছাড়া transfer চেষ্টা; refusal এবং log denial প্রত্যাশিত।

Secondary availability শেষ valid zone serve করা; এটি Primary promotion, write failover বা update ability নয়।

## ১৪. Troubleshooting

| সমস্যা | পরীক্ষা ও সমাধান |
|---|---|
| named start ব্যর্থ | named-checkconf; journalctl -xeu named |
| zone syntax | named-checkzone hasan.com /var/named/hasan.com.zone |
| serial ভুল | দুই host-এ dig @IP hasan.com SOA; increment/reload |
| transfer failure | TCP 53, allow-transfer, masters, IP ও logs |
| TSIG failure | key name, algorithm, secret bytes, clock মেলান |
| firewall | firewall-cmd --list-all, ss -tulnp, provider rules |
| SELinux | getenforce, ls -lZ, ausearch -m AVC -ts recent |
| delegation/glue | dig +trace; GoDaddy host/delegation বনাম zone A |
| SERVFAIL | SOA/NS, DNSSEC DS, delegation, time ও logs |
| expired Secondary | Primary reachability, transfer ও SOA expire |

~~~bash
sudo named-checkconf
sudo named-checkzone hasan.com /var/named/hasan.com.zone
sudo rndc status
sudo rndc reload hasan.com
sudo journalctl -xeu named
sudo ss -tulnp
dig @127.0.0.1 hasan.com SOA
nslookup -type=NS hasan.com
~~~

rndc reload config/zone প্রয়োগ করে; checks সফল হওয়ার পর চালান।

## ১৫. Production security

- Public recursion বন্ধ, transfer কেবল অনুমোদিত Secondary + TSIG।
- Secret private/controlled; rotate ও encrypted backup করুন।
- SELinux enforcing; BIND/RHEL update; SSH key auth এবং management source restriction।
- Zone/config backup, centralized logs, service alert ও SOA freshness monitoring।
- Basic delegation স্থিতিশীল হলে DNSSEC পরিকল্পনা; servers আলাদা network/physical site-এ রাখুন।
- System clock sync রাখুন।
- Public IP PTR সাধারণত ISP/IP block owner দেয়; forward zone PTR reverse delegation নয়।

## ১৬. Final architecture ও checklist

| ভূমিকা | Hostname | নথির TEST-NET IP |
|---|---|---|
| Registrar | GoDaddy | — |
| Primary | ns1.hasan.com | 203.0.113.10 |
| Secondary | ns2.hasan.com | 198.51.100.20 |
| Zone | hasan.com | TSIG HMAC-SHA256 |

~~~mermaid
flowchart TB
 G[GoDaddy glue ও delegation] --> N1[ns1.hasan.com Primary]
 G --> N2[ns2.hasan.com Secondary]
 N1 -->|NOTIFY + TSIG AXFR/IXFR TCP 53| N2
 C[Resolvers] --> N1
 C --> N2
~~~

- [ ] **Primary:** real IP, named checks OK, recursion off, TSIG transfer restriction, SELinux enforcing।
- [ ] **Secondary:** real IP, same private key, correct Primary, writable slaves dir, serial sync।
- [ ] **GoDaddy:** child hosts/glue ও delegation সঠিক; glue/A/server IP মেলে; web/mail/TXT records স্থানান্তর।
- [ ] **Security:** কোনো secret Git-এ নেই; SSH সীমিত; TCP/UDP 53, updates, backup, logs ও clock ঠিক।
- [ ] **Production:** TEST-NET প্রতিস্থাপিত; external delegation/TCP/AXFR-deny test ও recovery যাচাই।

### GitHub commit/push

~~~bash
cd hasan-com-dns-infrastructure
git init
git add README.md diagrams configs scripts .gitignore
git status --short
git commit -m "Add hasan.com authoritative DNS guide"
git branch -M main
git remote add origin <YOUR_GITHUB_REPOSITORY_URL>
git push -u origin main
~~~

git status-এ key/backup staged নয় নিশ্চিত করুন। Placeholder-এ নিজের GitHub URL বসান; remote থাকলে git remote -v যাচাই করে duplicate add বাদ দিন। এখানে remote push করা হয়নি।

## Official references

- [Red Hat RHEL 9 — Managing networking infrastructure services](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/)
- [Red Hat RHEL 9 — BIND zone transfer](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/proc_configuring-zone-transfers-among-bind-dns-servers_assembly_setting-up-and-configuring-a-bind-dns-server)
- [GoDaddy — Change nameservers](https://www.godaddy.com/help/change-my-domain-nameservers-664)
- [GoDaddy — Manage DNS records](https://www.godaddy.com/help/manage-dns-records-680)

RHEL package/BIND versionে alias/option বদলাতে পারে; প্রয়োগের আগে installed named -V, man named.conf ও named-checkconf দিয়ে যাচাই করুন। Scripts Bash shell-এর জন্য; Windows PowerShell-এ সরাসরি চালানো যাবে না। Commands কোনো real server-এ চালানো বা integration-tested নয়।
