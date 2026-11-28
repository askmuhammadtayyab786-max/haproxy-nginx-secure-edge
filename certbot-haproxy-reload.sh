#!/bin/bash
# /etc/letsencrypt/renewal-hooks/deploy/haproxy-reload.sh
# HAProxy needs one PEM (cert + key). Rebuild it after every renewal, then reload.
set -e
for d in /etc/letsencrypt/live/*/; do
    n=$(basename "$d")
    cat "${d}fullchain.pem" "${d}privkey.pem" > "/etc/haproxy/certs/${n}.pem"
    chmod 600 "/etc/haproxy/certs/${n}.pem"
done
systemctl reload haproxy
