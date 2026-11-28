#!/bin/sh
# Deploy Sealbook (package, then realm) to the Gno.land Onyx testnet.
#
#   NS=g1...              your address; it is the namespace of the package paths
#   GNOKEY_HOME=...       gnokey keybase directory holding $KEY
#   GNOKEY_PW_FILE=...    file with the key password (read via stdin, never echoed)
#   KEY=deployer          key name (default: deployer)
#   SUFFIX=sealbook       package name / path suffix (paths are immutable: use a new one to redeploy)
#
# Testnet only: CHAIN defaults to onyx-1 and the script refuses gnoland-1.
set -eu
NS="${NS:?set NS to the g1... address of KEY}"
HOME_DIR="${GNOKEY_HOME:?set GNOKEY_HOME}"
PW_FILE="${GNOKEY_PW_FILE:?set GNOKEY_PW_FILE}"
KEY="${KEY:-deployer}"
SUFFIX="${SUFFIX:-sealbook}"
CHAIN="${CHAIN:-onyx-1}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
[ "$CHAIN" = "gnoland-1" ] && { echo "refusing to deploy to mainnet" >&2; exit 1; }

cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Copy each package, rewriting the module path (and the realm's import of the
# package) to the target namespace/suffix, then addpkg it.
for kind in p r; do
  dst="$work/$kind"
  cp -r "$kind/sealbook" "$dst"
  rm -f "$dst"/*_test.gno
  for f in "$dst"/*.gno "$dst"/gnomod.toml; do
    sed -i -E "s#gno\.land/p/g1[0-9a-z]+/sealbook#gno.land/p/$NS/$SUFFIX#g; s#gno\.land/r/g1[0-9a-z]+/sealbook#gno.land/r/$NS/$SUFFIX#g" "$f"
  done
  echo "== addpkg gno.land/$kind/$NS/$SUFFIX"
  gnokey maketx addpkg -home "$HOME_DIR" -insecure-password-stdin \
    -pkgpath "gno.land/$kind/$NS/$SUFFIX" -pkgdir "$dst" \
    -gas-fee 1000000ugnot -gas-wanted 40000000 -max-deposit 20000000ugnot \
    -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$KEY" < "$PW_FILE"
done
echo "Deployed: https://onyx.testnets.gno.land/r/$NS/$SUFFIX"
