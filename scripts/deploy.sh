#!/bin/sh
# Deploy Sealbook (package, then realm) to the Gno.land Onyx testnet.
#
#   NS=g1...              your address; it is the namespace of the package paths
#   GNOKEY_HOME=...       gnokey keybase directory holding $KEY
#   GNOKEY_PW_FILE=...    file with the key password (read via stdin, never echoed)
#   KEY=deployer          key name (default: deployer)
#   SUFFIX=               package name / path suffix; default: the one in p/sealbook/gnomod.toml
#                         (currently sealbook2). Paths are immutable: use a new one to redeploy.
#   GAS_FEE=50000ugnot    fee per addpkg (Onyx min gas price is 1ugnot per 1000 gas)
#
# With the default NS and SUFFIX the files sent on chain are byte-identical to
# the repo, so their sha256 can be checked against the copies in this repo.
#
# Testnet only: CHAIN defaults to onyx-1 and the script refuses gnoland-1.
set -eu
NS="${NS:?set NS to the g1... address of KEY}"
HOME_DIR="${GNOKEY_HOME:?set GNOKEY_HOME}"
PW_FILE="${GNOKEY_PW_FILE:?set GNOKEY_PW_FILE}"
KEY="${KEY:-deployer}"
SUFFIX="${SUFFIX:-$(sed -n 's#^module = "gno.land/p/[^/]*/\([a-z0-9_]*\)"#\1#p' "$(dirname "$0")/../p/sealbook/gnomod.toml")}"
GAS_FEE="${GAS_FEE:-50000ugnot}"
CHAIN="${CHAIN:-onyx-1}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
[ "$CHAIN" = "gnoland-1" ] && { echo "refusing to deploy to mainnet" >&2; exit 1; }

cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Copy each package (without tests), point module path, package name and the
# realm's import at NS/SUFFIX (a no-op for the defaults), then addpkg it.
for kind in p r; do
  dst="$work/$kind"
  cp -r "$kind/sealbook" "$dst"
  rm -f "$dst"/*_test.gno
  for f in "$dst"/*.gno "$dst"/gnomod.toml; do
    sed -i -E "s#gno\.land/(p|r)/g1[0-9a-z]+/sealbook[0-9a-z_]*#gno.land/\1/$NS/$SUFFIX#g; s#^package sealbook[0-9a-z_]*\$#package $SUFFIX#" "$f"
  done
  echo "== addpkg gno.land/$kind/$NS/$SUFFIX"
  gnokey maketx addpkg -home "$HOME_DIR" -insecure-password-stdin \
    -pkgpath "gno.land/$kind/$NS/$SUFFIX" -pkgdir "$dst" \
    -gas-fee "$GAS_FEE" -gas-wanted 40000000 -max-deposit 20000000ugnot \
    -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$KEY" < "$PW_FILE"
done
echo "Deployed: https://onyx.testnets.gno.land/r/$NS/$SUFFIX"
