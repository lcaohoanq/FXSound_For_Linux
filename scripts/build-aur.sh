#!/usr/bin/env bash
# Build from a local release asset. Only PKGBUILD, .SRCINFO and LICENSE go to AUR.
set -euo pipefail
if [[ $# != 2 || ! $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: $0 VERSION DIRECTORY_CONTAINING_DEB" >&2
  exit 1
fi
version=$1
deb="fxsound-linux_${version}_amd64.deb"
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$2"
deb_sha=$(sha256sum "$deb" | cut -d' ' -f1)
cp "$root/LICENSE" LICENSE
license_sha=$(sha256sum LICENSE | cut -d' ' -f1)
sed -e "s/@VERSION@/$version/" \
    -e "s/@DEB_SHA256@/$deb_sha/" \
    -e "s/@LICENSE_SHA256@/$license_sha/" \
    "$root/packaging/aur/PKGBUILD.in" > PKGBUILD

if command -v makepkg >/dev/null; then
  makepkg --printsrcinfo > .SRCINFO
  makepkg --force
else
  # Ubuntu CI runners only need the packaging tools, not the desktop stack.
  docker run --rm --network none --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$PWD:/build" -w /build archlinux:base-devel \
    bash -ec 'makepkg --printsrcinfo > .SRCINFO && makepkg --nodeps --force'
fi
