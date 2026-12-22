#!/bin/bash
# Local side of the secret handoff: handoff.sh <run id>. For each job, waits for its pubkey
# artifact, encrypts that job's secret (KEYDIR/secret-<name>.txt) to it and commits it as
# e2e/17530/secret-<run>-<name>.b64 through the contents API.
set -euo pipefail
RUN=$1; R=rustdesk/rustdesk; B=e2e/issue17530-capslock-r6
K=${KEYDIR:?set KEYDIR}
left="mac-r155 mac-nightly win"
for _ in $(seq 1080); do
  for name in $left; do
    rm -rf "$K/pk-$name"
    gh run download "$RUN" -R $R -n "pubkey-$name" -D "$K/pk-$name" > /dev/null 2>&1 || continue
    test -s "$K/pk-$name/pub.pem" || continue
    openssl pkeyutl -encrypt -pubin -inkey "$K/pk-$name/pub.pem" -in "$K/secret-$name.txt" -pkeyopt rsa_padding_mode:oaep \
      -pkeyopt rsa_oaep_md:sha256 -pkeyopt rsa_mgf1_md:sha256 | openssl base64 -A > "$K/$name.b64"
    test -s "$K/$name.b64"
    gh api -X PUT "repos/$R/contents/e2e/17530/secret-$RUN-$name.b64" -f message="e2e: secret for run $RUN $name" \
      -f branch=$B -f content="$(openssl base64 -A < "$K/$name.b64")" --jq .commit.sha
    echo "$(date +%T) pushed $name"
    left=$(echo $left | tr ' ' '\n' | grep -vx "$name" | tr '\n' ' ' || true)
  done
  [ -z "${left// /}" ] && break
  sleep 10
done
[ -z "${left// /}" ] || { echo "no pubkey from: $left"; exit 1; }
