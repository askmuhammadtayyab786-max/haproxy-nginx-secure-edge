# haproxy-nginx-secure-edge

Production-grade secure edge stack for a web app: **HAProxy** does TLS termination, rate limiting and WAF-style request filtering at the perimeter, **Nginx** sits behind it as a hardened reverse proxy, and **fail2ban** bans IPs that trip either layer's deny rules.

## What it does

- **TLS termination (HAProxy)** — TLS 1.2+ only, forward-secrecy cipher suites, no session tickets, ALPN for HTTP/2.
- **Perimeter filtering (HAProxy ACLs)** — per-IP rate limiting via `stick-table` (429 after 300 req/10s), Host-header validation (blocks raw-IP/domain-fronting scans), a bad-bot/bad-UA blocklist, blocked sensitive paths (`.env`, `.git`, `wp-admin`, `phpmyadmin`, …) and blocked file extensions, HTTP method whitelisting.
- **Client-IP integrity** — strips any spoofed `X-Forwarded-For` from the client and sets a trustworthy `X-Real-IP` before forwarding.
- **Security response headers** — HSTS, `X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`; server fingerprint headers stripped.
- **Stats dashboard locked down** — HAProxy's `/stats` page is loopback-only and password protected.
- **Hardened Nginx backend** — slowloris-resistant timeouts, dotfile/backup-file blocking, a dedicated health-check endpoint, and `real_ip` configured to trust only HAProxy.
- **Per-route rate limiting (Nginx)** — tight limits on `/api/auth/*` (brute-force protection) and looser limits on the general API, each with its own `limit_req` zone.
- **fail2ban integration** — custom filters match HAProxy's own deny-response log lines (403/405/429) and Nginx login-attempt failures, auto-banning repeat offenders.
- **Host firewall + cert automation** — a UFW script restricting inbound traffic to 80/443 (plus SSH from a single jump host), and a certbot renewal hook that rebuilds HAProxy's combined PEM and reloads the service.
- **Smoke-test script** — `verify.sh` fires real requests at the stack and checks the deny/redirect/rate-limit codes actually show up.

## Project structure

```
haproxy-nginx-secure-edge/
├── haproxy/
│   ├── haproxy.cfg              # TLS, ACLs, rate limiting, security headers
│   └── badbots.lst              # scanner/tool User-Agent blocklist
├── nginx/
│   ├── nginx.conf                # core Nginx hardening
│   ├── conf.d/
│   │   ├── 01-gzip.conf
│   │   ├── 02-rate-limiting.conf
│   │   └── 03-realip.conf        # trust HAProxy as the only real-IP source
│   ├── sites-available/
│   │   └── app.conf              # per-route proxying + rate limits
│   └── snippets/
│       └── proxy-params.conf     # shared reverse-proxy headers/timeouts
├── fail2ban/
│   ├── jail.d/app.local
│   └── filter.d/
│       ├── haproxy-abuse.conf
│       └── nginx-login.conf
├── ufw.sh                        # host firewall: 80/443 public, SSH from jump host only
├── certbot-haproxy-reload.sh     # combine cert+key for HAProxy, reload on renewal
└── verify.sh                     # end-to-end smoke tests for the deny/rate-limit rules
```

## Usage

```bash
# Deploy configs
cp haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg
cp haproxy/badbots.lst /etc/haproxy/lists/badbots.lst
cp nginx/nginx.conf /etc/nginx/nginx.conf
cp nginx/conf.d/*.conf /etc/nginx/conf.d/
cp nginx/sites-available/app.conf /etc/nginx/sites-available/app.conf
ln -s /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/
cp nginx/snippets/proxy-params.conf /etc/nginx/snippets/
cp fail2ban/jail.d/app.local /etc/fail2ban/jail.d/
cp fail2ban/filter.d/*.conf /etc/fail2ban/filter.d/

# Host firewall + fail2ban
sudo bash ufw.sh
sudo systemctl restart fail2ban

# Validate and reload
nginx -t && systemctl reload nginx
haproxy -c -f /etc/haproxy/haproxy.cfg && systemctl reload haproxy

# Certbot renewal hook (combine cert for HAProxy on every renewal)
cp certbot-haproxy-reload.sh /etc/letsencrypt/renewal-hooks/deploy/haproxy-reload.sh
chmod +x /etc/letsencrypt/renewal-hooks/deploy/haproxy-reload.sh

# Smoke test the whole stack
./verify.sh app.example.com
```

## Security notes

- All domain names, IPs and password hashes in these configs are placeholders (`app.example.com`, `<MKPASSWD_HASH>`, `<JUMP_SERVER_IP>`, `<ADMIN_LAN_CIDR>`) — replace with real values before deploying.
- Nginx only listens on `127.0.0.1`; HAProxy is the sole public-facing entry point, so every request is already rate-limited and ACL-filtered before it reaches the app.
- fail2ban reads HAProxy's and Nginx's own log lines rather than requiring a separate WAF — the deny rules double as the detection signal.

## Tech stack

HAProxy · Nginx · fail2ban · UFW · Let's Encrypt / Certbot · Bash

## Related project

Extracted and hardened from a larger end-to-end build: [secure-infra-from-scratch](https://github.com/askmuhammadtayyab786-max/secure-infra-from-scratch), which also covers pfSense HA, network segmentation, DNS, threat modeling and container security.
