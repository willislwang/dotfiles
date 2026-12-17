#!/usr/bin/env bash
# Usage: test/docker.sh <image>
# Installs this checkout twice in a fresh container of <image>, then runs test/smoke.sh there.
# On a network that intercepts TLS, set EXTRA_CA_CERT to the interception CA's certificate.
set -euo pipefail

image="$1"
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tag="dotfiles-test:$(printf '%s' "$image" | tr -c 'a-zA-Z0-9_.-' '-')"
context="$(mktemp -d)"
trap 'rm -rf "$context"' EXIT

mkdir "$context/extra-ca"
if [[ -n "${EXTRA_CA_CERT:-}" ]]; then
  cp "$EXTRA_CA_CERT" "$context/extra-ca/extra.crt"
fi
docker build --quiet --build-arg IMAGE="$image" --tag "$tag" --file "$repo/test/linux.Dockerfile" "$context" >/dev/null

docker run --rm --volume "$repo:/src:ro" "$tag" bash -c '
  set -eu
  mkdir ~/dotfiles
  (cd /src && tar --exclude=./.git -cf - .) | tar -C ~/dotfiles -xf -
  echo "##### bash $BASH_VERSION, first install"
  bash ~/dotfiles/install.sh
  echo "##### second install"
  bash ~/dotfiles/install.sh
  backups="$(find ~ -maxdepth 3 -name "*.backup-*")"
  [ -z "$backups" ] || { echo "install.sh replaced files on a fresh machine: $backups"; exit 1; }
  echo "##### smoke test"
  bash ~/dotfiles/test/smoke.sh
'
