#!/bin/sh
# Scripted Sealbook demo on Onyx. All data is created by the team for
# demonstration; it is not user activity.
#
#   NS, GNOKEY_HOME, GNOKEY_PW_FILE   as in deploy.sh
#   KEY=deployer                      first issuer
#   KEY2=                             optional second key in the same keybase
#   SUFFIX=sealbook                   realm path suffix
#   KEY2_ADDR=                        g1 address of KEY2 (required when KEY2 is set)
#   REVOKE_ID=2                       attestation id to revoke (#2 on a fresh deployment)
set -eu
NS="${NS:?set NS}"
HOME_DIR="${GNOKEY_HOME:?set GNOKEY_HOME}"
PW_FILE="${GNOKEY_PW_FILE:?set GNOKEY_PW_FILE}"
KEY="${KEY:-deployer}"
KEY2="${KEY2:-}"
KEY2_ADDR="${KEY2_ADDR:-}"
[ -n "$KEY2" ] && [ -z "$KEY2_ADDR" ] && { echo "set KEY2_ADDR for KEY2" >&2; exit 1; }
REVOKE_ID="${REVOKE_ID:-2}"
SUFFIX="${SUFFIX:-sealbook}"
CHAIN="${CHAIN:-onyx-1}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
[ "$CHAIN" = "gnoland-1" ] && { echo "refusing to run on mainnet" >&2; exit 1; }
REALM="gno.land/r/$NS/$SUFFIX"
cd "$(dirname "$0")/.."

tx() { # key func arg1 [arg2]
  k="$1"; fn="$2"; a1="$3"; a2="${4-}"
  echo "== $k $fn $a1 ${a2:+\"$a2\"}"
  if [ -n "$a2" ]; then
    gnokey maketx call -home "$HOME_DIR" -insecure-password-stdin -pkgpath "$REALM" -func "$fn" \
      -args "$a1" -args "$a2" -gas-fee 1000000ugnot -gas-wanted 30000000 \
      -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$k" < "$PW_FILE"
  else
    gnokey maketx call -home "$HOME_DIR" -insecure-password-stdin -pkgpath "$REALM" -func "$fn" \
      -args "$a1" -gas-fee 1000000ugnot -gas-wanted 30000000 \
      -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$k" < "$PW_FILE"
  fi
}

sha() { sha256sum "$1" | cut -d' ' -f1; }

LICENSE_H="$(sha LICENSE)"
PKG_H="$(sha p/sealbook/book.gno)"
REALM_H="$(sha r/sealbook/sealbook.gno)"

# 1-3: records of real files from this repo
tx "$KEY" Record "$LICENSE_H" "Sealbook LICENSE (MIT, SolWhale Labs)"
tx "$KEY" Record "$PKG_H" "p/sealbook/book.gno as deployed"
tx "$KEY" Record "$REALM_H" "r/sealbook/sealbook.gno as deployed"

# 4-5: attestations
tx "$KEY" Attest "$PKG_H" "Deployed source of the Sealbook package"
tx "$KEY" Attest "${KEY2_ADDR:-$NS}" "Demo attestation, to be revoked"

# 6: revoke the demo attestation, so the pages show both VALID and REVOKED
tx "$KEY" Revoke "$REVOKE_ID"

# optional second issuer: records the same LICENSE hash and vouches for the realm source
if [ -n "$KEY2" ]; then
  tx "$KEY2" Record "$LICENSE_H" "independent second record"
  tx "$KEY2" Attest "$REALM_H" "Reviewed: matches the repo"
fi
echo "Open https://onyx.testnets.gno.land/r/$NS/$SUFFIX"
