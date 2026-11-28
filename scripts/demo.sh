#!/bin/sh
# Scripted Sealbook demo on Onyx. All data is created by the team for
# demonstration; it is not user activity.
#
#   NS, GNOKEY_HOME, GNOKEY_PW_FILE   as in deploy.sh
#   KEY=deployer                      first issuer
#   KEY2=                             optional second key in the same keybase
#   SUFFIX=sealbook2                  realm path suffix
#   GAS_FEE=30000ugnot                fee per call (30M gas wanted x 1ugnot/1000 gas)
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
SUFFIX="${SUFFIX:-sealbook2}"
GAS_FEE="${GAS_FEE:-30000ugnot}"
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
      -args "$a1" -args "$a2" -gas-fee "$GAS_FEE" -gas-wanted 30000000 \
      -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$k" < "$PW_FILE"
  else
    gnokey maketx call -home "$HOME_DIR" -insecure-password-stdin -pkgpath "$REALM" -func "$fn" \
      -args "$a1" -gas-fee "$GAS_FEE" -gas-wanted 30000000 \
      -broadcast -chainid "$CHAIN" -remote "$REMOTE" "$k" < "$PW_FILE"
  fi
}

sha() { sha256sum "$1" | cut -d' ' -f1; }

VALIDATE_H="$(sha p/sealbook/validate.gno)"
BOOK_H="$(sha p/sealbook/book.gno)"
REALM_H="$(sha r/sealbook/sealbook.gno)"
RENDER_H="$(sha r/sealbook/render.gno)"

# 1-4: seal all four deployed source files (deploy.sh sends them byte-for-byte)
tx "$KEY" Record "$VALIDATE_H" "p/sealbook2 validate.gno as deployed"
tx "$KEY" Record "$BOOK_H" "p/sealbook2 book.gno as deployed"
tx "$KEY" Record "$REALM_H" "r/sealbook2 sealbook.gno as deployed"
tx "$KEY" Record "$RENDER_H" "r/sealbook2 render.gno as deployed"

# 5-6: attestations
tx "$KEY" Attest "$BOOK_H" "Deployed source of the Sealbook package"
tx "$KEY" Attest "${KEY2_ADDR:-$NS}" "Demo attestation, to be revoked"

# 7: revoke the demo attestation, so the pages show both VALID and REVOKED
tx "$KEY" Revoke "$REVOKE_ID"

# optional second issuer: independently records the realm source and vouches for it
# (it needs about 2 testnet GNOT for storage deposits)
if [ -n "$KEY2" ]; then
  tx "$KEY2" Record "$REALM_H" "independent second record"
  tx "$KEY2" Attest "$REALM_H" "Reviewed: matches the repo"
fi
echo "Open https://onyx.testnets.gno.land/r/$NS/$SUFFIX"
