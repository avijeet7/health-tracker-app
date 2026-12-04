#!/usr/bin/env bash
# Manual web deploy (CI does the same on every push to main):
#   deploy/deploy-web.sh [ssh-key]   (default key: ../.secrets/app-ci-deploy_ed25519)
# Builds the web app and installs it on the droplet through the restricted `deploy` user.
set -euo pipefail
cd "$(dirname "$0")/.."
HOST=209.38.126.154
URL=https://209-38-126-154.sslip.io
KEY="${1:-../.secrets/app-ci-deploy_ed25519}"

flutter build web --release --no-web-resources-cdn --web-content-hash --csp
tar --force-local -C build/web -czf build/web.tar.gz .
scp -i "$KEY" -o IdentitiesOnly=yes build/web.tar.gz "deploy@$HOST:/home/deploy/web.tar.gz"
ssh -i "$KEY" -o IdentitiesOnly=yes "deploy@$HOST" 'sudo /usr/local/bin/healthtracker-install-web'
curl -fsS "$URL/" | grep -q flutter_bootstrap && echo "deployed to $URL"
