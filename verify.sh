#!/usr/bin/env bash
# Edge security smoke tests. Expected codes in comments.
D=${1:-app.example.com}
curl -sI http://$D | head -1   # 301 -> https
curl -sI https://$D | grep -iE "strict-transport|x-frame|x-content|referrer|permissions"
curl -sI https://$D | grep -iE "^server|x-powered" || echo "fingerprint hidden"
for p in /.env /.git/config /backup.sql /wp-admin; do
    printf '%-16s ' $p; curl -s -o /dev/null -w "%{http_code}\n" https://$D$p  # 403
done
curl -s -o /dev/null -w "sqlmap UA: %{http_code}\n" -A sqlmap https://$D       # 403
curl -s -o /dev/null -w "TRACE: %{http_code}\n" -X TRACE https://$D           # 405
for i in $(seq 1 12); do curl -s -o /dev/null -w "%{http_code} " -X POST https://$D/api/auth/login; done; echo  # 429 after burst
