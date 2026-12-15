#!/bin/bash
# Run in Azure Cloud Shell (Bash) from inside the cloned deloitte_tad repo.
# Usage:  bash deploy_hyderabad.sh            (uses hyderabad/index.html)
#         bash deploy_hyderabad.sh path/to/file.html
# Publishes to /deloitte-hyderabad/ on the shared VM. Does not touch /rakuten/.
set -e
RG=FID-DAY4-RG
VM=fid-day4-vm
APP=deloitte-hyderabad
SRC=${1:-hyderabad/index.html}
[ -f "$SRC" ] || { echo "Not found: $SRC  (run from the repo folder, after git pull)"; exit 1; }
run(){ az vm run-command invoke -g "$RG" -n "$VM" --command-id RunShellScript --scripts "$1" --query "value[0].message" -o tsv; }

echo "== 1/2 Uploading $SRC in chunks"
base64 -w0 "$SRC" > ~/hyd_local.b64
split -b 45000 -d -a 3 ~/hyd_local.b64 ~/hyd_local.part.
FIRST=1
for P in ~/hyd_local.part.*; do
  if [ $FIRST = 1 ]; then OP=">"; FIRST=0; else OP=">>"; fi
  run "printf '%s' '$(cat "$P")' $OP /tmp/hyd.b64 && wc -c < /tmp/hyd.b64"
done
rm -f ~/hyd_local.part.* ~/hyd_local.b64

echo "== 2/2 Installing into /$APP/"
run "R=\$(find /var/www /usr/share/nginx /srv /opt -maxdepth 4 -type d -name rakuten 2>/dev/null | head -1); \
[ -n \"\$R\" ] || { echo 'rakuten folder not found - web root unknown'; exit 1; }; \
D=\$(dirname \"\$R\")/$APP; mkdir -p \"\$D\"; \
base64 -d /tmp/hyd.b64 > \"\$D/index.html\"; rm -f /tmp/hyd.b64; \
chown -R --reference=\"\$R\" \"\$D\"; chmod 755 \"\$D\"; chmod 644 \"\$D/index.html\"; \
echo \"Installed: \$D/index.html\"; ls -l \"\$D\""

echo
echo "== Check"
curl -s -o /dev/null -w "HTTP %{http_code}\n" "http://devpro-training.centralindia.cloudapp.azure.com/$APP/"
echo "Client link: http://devpro-training.centralindia.cloudapp.azure.com/$APP/"
