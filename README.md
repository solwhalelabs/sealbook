# 🔏 Sealbook

**A public notary on Gno.land.** Seal the sha256 fingerprint of any file on chain to prove it existed, unchanged, at a given block height. Vouch for an address or a file with a short attestation, and withdraw it later if it stops being true. Every entry gets its own page in gnoweb that anyone can open and check.

Built by **SolWhale Labs** for the DoraHacks *Gnome Tavern* hackathon. Testnet only (Onyx, `onyx-1`).

- **Live app:** https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook
- **Example verification page** (this repo's LICENSE): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/790afd599db696c805637cd0c1fea9d27da749cfff698ccac638231dd203cac5
- **Package source on chain:** https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook

## Why

"Here is the file I signed off on" and "I vouch for this address" are claims people make in chats and forum posts every day, with nothing behind them. A notary needs three things to be useful:

1. **Neutral time-stamping**: who saw which bytes, and when. Sealbook stores the caller and block height with every record, and keeps one record per address per fingerprint, so "first seen" means something.
2. **Accountable claims**: an attestation is always tied to its issuer's address, so you judge it by who said it.
3. **Honest withdrawal**: claims go stale. Only the issuer can revoke, and a revoked attestation is never deleted. It stays on its page, marked **REVOKED** with the height at which it was withdrawn.

Files never leave your machine. Only the 64-character fingerprint goes on chain.

## How to use

### In the browser (gnoweb)

1. Fingerprint the file locally: `sha256sum myfile.pdf` (macOS: `shasum -a 256 myfile.pdf`).
2. Open https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook and use the **Record it** link. It opens gnoweb's call form for `Record(hash, note)`, which you sign with your wallet.
3. Share `https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/<hash>`. Anyone can re-hash their copy of the file and compare it with the page.
4. Use **Attest** to make a claim about a `g1…` address or a fingerprint, and **Revoke** to withdraw one of your own.

### With gnokey

```sh
REALM=gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook
REMOTE=https://rpc.onyx.testnets.gno.land:443
HASH=$(sha256sum LICENSE | cut -d' ' -f1)

# Record a fingerprint with a note (max 140 bytes, one line)
gnokey maketx call -pkgpath $REALM -func Record -args "$HASH" -args "my note" \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Attest a claim (max 80 bytes) about an address or a fingerprint
gnokey maketx call -pkgpath $REALM -func Attest -args g1... -args "reviewed their audit" \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Revoke your attestation #2
gnokey maketx call -pkgpath $REALM -func Revoke -args 2 \
  -gas-fee 1000000ugnot -gas-wanted 30000000 -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Read-only checks (no transaction)
gnokey query vm/qeval -data "$REALM.Status(2)" -remote $REMOTE         # "VALID" | "REVOKED" | "UNKNOWN"
gnokey query vm/qeval -data "$REALM.RecordCount(\"$HASH\")" -remote $REMOTE
gnokey query vm/qrender -data "$REALM:h/$HASH" -remote $REMOTE
```

### Pages

| Path | Shows |
|---|---|
| `/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook` | Intro, how to use, counts, latest 5 records and attestations |
| `…:h/<sha256>` | Everything about one fingerprint: each "Recorded by X at height H" (first one marked *first seen*), attestations with **VALID**/**REVOKED** badges, and how to verify |
| `…:i/<g1 address>` | Attestations the address issued, attestations about it, and its records |
| `…:a/<id>` | One attestation: claim, issuer, subject, issue and revocation heights, badge |

## Rules (enforced on chain)

- **Record(hash, note)**: `hash` must be exactly 64 lowercase hex characters (sha256). Uppercase is rejected so one file always maps to one key. Note: optional, one line, max 140 bytes. The same address cannot record the same hash twice; different addresses can.
- **Attest(subject, claim)**: `subject` is a valid `g1` address or a sha256 hash. Claim: required, one line, max 80 bytes. An issuer can't hold two active attestations with the same claim on the same subject (revoke first, then re-issue).
- **Revoke(id)**: only the original issuer, only once, and only for an existing id. The attestation is kept and stamped with the revocation height.
- All user text is Markdown-escaped before rendering, so notes and claims can't inject links, images or formatting.

## Architecture

```
p/sealbook   gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook   pure logic, no chain access
  validate.gno   hash / subject / note / claim validation, Markdown escaping, error values
  book.gno       Book: records, attestations, indexes by subject and by issuer (avl trees)
r/sealbook   gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook   realm: state + public API + Render
  sealbook.gno   Record / Attest / Revoke (crossing functions, cur realm), Status / RecordCount (read-only)
  render.gno     gnoweb pages: home, h/<hash>, i/<address>, a/<id>
```

The package takes the caller and block height as arguments, so every rule can be unit-tested without a chain. The realm adds only what needs the chain: `cur.Previous().Address()` for the caller and `runtime.ChainHeight()` for the stamp. Written for gno v1.8 (`cur realm` crossing functions) and deployed on Onyx (v1.8.0-rc.1).

## Tests

```sh
export PATH=$HOME/.gno/bin:$PATH GNOROOT=$HOME/.gno/src
gno test -v ./p/sealbook ./r/sealbook
```

- **p/sealbook** (6 tests): hash validation (length, uppercase, non-hex, whitespace), subject parsing, note and claim limits and control characters, Markdown escaping, records (duplicate same caller, same hash by another caller, bad hash, too-long note, bad caller, indexes, ordering, counts), attestations and revocation (bad subject, empty or too-long claim, duplicate active claim, unknown id, non-issuer, double revoke, re-issue after revoke).
- **r/sealbook** (3 tests): the same rejections through the realm's crossing functions with real caller switching (`testing.SetRealm`) and block heights (`testing.SkipHeights`), plus Render output for every page and error page, and a check that a note can't inject a link.

## Live on Onyx

Deployed from `deployer` = `g16h3jj82mgycwmj4q723gc76asm62emayf0uarq`, a throwaway testnet key. A second throwaway key, `issuer2` = `g1x0ahsxng03gr9xegqmm3tl6kauwc4rkgfhpcj6`, was funded with 5 testnet GNOT from deployer and acts as a second, independent issuer.

| Step | Height | Tx hash (base64) | Tx (RPC) |
|---|---:|---|---|
| addpkg `gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook` | 1482061 | `UsJP8sfcTAX8kF1vw7GH6Wme4e7281xN7EdcBd6VxXA=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x52c24ff2c7dc4c05fc905d6fc3b187e9699ee1eef6f35c4dec475c05de95c570) |
| addpkg `gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook` | 1482062 | `ESu3z3rDlFmobnH4P0jYapigiXLcVdeH3RnshrSyjEI=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x112bb7cf7ac39459a86e71f83f48d86a98a08972dc55d787dd19ec86b4b28c42) |
| send 5 GNOT deployer → issuer2 | 1482065 | `hJOaik60OxXWXsQrf6+szin6Ovd5AwdaHtx7HdFWXJc=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x84939a8a4eb43b15d65ec42b7fafacce29fa3af77903075a1edc7b1dd1565c97) |
| Record `LICENSE` (deployer) | 1482080 | `6IVAWmqwb5qoXJuMH8GsuhXyKN1Ql56RLL4D3hjm6po=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xe885405a6ab06f9aa85c9b8c1fc1acba15f228dd50979e912cbe03de18e6ea9a) |
| Record `p/sealbook/book.gno` (deployer) | 1482081 | `inuLUyccMqph86ltmYwoZGZZbjWUOz2HEXqb1FkmJ6M=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x8a7b8b53271c32aa61f3a96d998c286466596e35943b3d87117a9bd4592627a3) |
| Record `r/sealbook/sealbook.gno` (deployer) | 1482082 | `6zNy+ZBHjeZx5lW96Fn3gzH5mLgqI3ZvhLyRFinewoY=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xeb3372f990478de671e655bde859f78331f998b82a23766f84bc911629dec286) |
| Attest #1 on `book.gno` hash (deployer) | 1482083 | `PnmqHvJ0Mz6dhI32cIajwjqCKeMPEDBqmB9YB7zCxRc=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x3e79aa1ef274333e9d848df67086a3c23a8229e30f10306a981f5807bcc2c517) |
| Attest #2 on issuer2's address (deployer) | 1482084 | `8w73rFfsUe33xpyfEy5hLNA0wYV5Onp++s3OgcmQO/I=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xf30ef7ac57ec51edf7c69c9f132e612cd034c185793a7a7efacdce81c9903bf2) |
| Revoke #2 (deployer) | 1482085 | `P2cpkYt1A6Y+lebVZwoDiehBUHj7idUDrNpLfn5acjo=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x3f6729918b7503a63e95e6d5670a0389e8415078fb89d503acda4b7e7e5a723a) |
| Record `LICENSE` again (issuer2) | 1482088 | `BTJSnsVvpBXKgKLhAIrYbq1E0ZCtEuzkwKDE8Mm7LvM=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x0532529ec56fa415ca80a2e1008ad86ead44d190ad12ece4c0a0c4f0c9bb2ef3) |
| Attest #3 on `sealbook.gno` hash (issuer2) | 1482089 | `7DUWk5QrKCrtGuI5RzgTISqp711D31XQ7RaqeaAac24=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xec351693942b282aed1ae239473813212aa9ef5d43df55d0ed16aa79a01a736e) |

Pages with this data:

- LICENSE, recorded by two addresses: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/790afd599db696c805637cd0c1fea9d27da749cfff698ccac638231dd203cac5
- Package source, recorded and attested (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/6fd72144115b8d611bfcf073975e1654abefaa92f91c75f6957c38a7223f0cd9
- Realm source, recorded and attested by issuer2: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/c63bdb512991651f1b41f6004c2e609722ba30c64bfee37812c69396be020baa
- Attestation #1 (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:a/1 · #2 (REVOKED): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:a/2 · #3 (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:a/3
- Issuers: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:i/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq · https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:i/g1x0ahsxng03gr9xegqmm3tl6kauwc4rkgfhpcj6

**Self-check:** the fingerprints of `p/sealbook/book.gno` and `r/sealbook/sealbook.gno` in this repo equal the files deployed on chain (the package's `$source` view), so Sealbook notarises its own code. Run `sha256sum p/sealbook/book.gno r/sealbook/sealbook.gno LICENSE` and compare with the pages above.

## Deploy and demo scripts

Both scripts read everything from the environment and never contain or print secrets. The key password is fed to gnokey on stdin from a file.

```sh
export NS=g1...                       # your address = namespace
export GNOKEY_HOME=/path/to/keybase   # gnokey home holding KEY
export GNOKEY_PW_FILE=/path/to/pw     # password file (keep it out of the repo)
export KEY=deployer
./scripts/deploy.sh                   # addpkg p, then r (SUFFIX=sealbook2 for a fresh path; paths are immutable)
KEY2=issuer2 KEY2_ADDR=g1... ./scripts/demo.sh   # 3 records, 2 attestations, 1 revoke, plus the optional second issuer
```

The scripts default to `onyx-1` and refuse `gnoland-1` (mainnet).

## Honest status

- **Testnet only.** Live on Onyx (`onyx-1`). Not on mainnet, and testnet state may be reset by the Gno team.
- **Demo data is scripted by the team.** Every record and attestation listed above was made by SolWhale Labs' own two throwaway testnet keys to show the flows. No outside users are claimed.
- A notary proves *who* sealed *what* and *when* (block height), not that a claim is true. Judge an attestation by its issuer.
- Block height is the timestamp; Sealbook doesn't convert it to wall-clock time.
- Gas grows slightly as the realm's state grows. Demo calls used about 5 to 10.5 M gas, so the examples use `-gas-wanted 30000000`.
- **AI-assisted build.** The code, tests and docs were written with AI assistance.

## License

MIT, see [LICENSE](LICENSE). © 2026 SolWhale Labs.
