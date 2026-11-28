# 🔏 Sealbook

**A public notary on Gno.land.** Seal the sha256 fingerprint of any file on chain to prove it existed, unchanged, at a given block height. Vouch for an address or a file with a short attestation, and withdraw it later if it stops being true. Every entry gets its own page in gnoweb that anyone can open and check.

Built by **SolWhale Labs** for the DoraHacks *Gnome Tavern* hackathon. Testnet only (Onyx, `onyx-1`).

- **Live app (v2):** https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
- **Example verification page** (the deployed realm source, recorded by two addresses): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/7a62200b421c32a40de4d13e03b6769813786c5818e33e842de0fe8d2213d795
- **Package source on chain:** https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
- **Code:** https://github.com/solwhalelabs/sealbook
- **Demo video:** [Watch the demo](https://github.com/solwhalelabs/sealbook/blob/main/media/sealbook-demo.mp4) ([raw file](https://raw.githubusercontent.com/solwhalelabs/sealbook/main/media/sealbook-demo.mp4))

> The current deployment is **`sealbook2`**. Gno package paths are immutable, so the reviewed v2 code went to a new path. The first deployment, `gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook`, is still on chain as v1 and is no longer updated.

## Why

"Here is the file I signed off on" and "I vouch for this address" are claims people make in chats and forum posts every day, with nothing behind them. A notary needs three things to be useful:

1. **Neutral time-stamping**: who saw which bytes, and when. Sealbook stores the caller and block height with every record, and keeps one record per address per fingerprint, so "first seen" means something.
2. **Accountable claims**: an attestation is always tied to its issuer's address, so you judge it by who said it.
3. **Honest withdrawal**: claims go stale. Only the issuer can revoke, and a revoked attestation is never deleted. It stays on its page, marked **REVOKED** with the height at which it was withdrawn.

Files never leave your machine. Only the 64-character fingerprint goes on chain.

## How to use

### In the browser (gnoweb)

1. Fingerprint the file locally: `sha256sum myfile.pdf` (macOS: `shasum -a 256 myfile.pdf`).
2. Open https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2 and use the **Record it** link. It opens gnoweb's call form for `Record(hash, note)`, which you sign with your wallet.
3. Share `https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/<hash>`. Anyone can re-hash their copy of the file and compare it with the page.
4. Use **Attest** to make a claim about a `g1…` address or a fingerprint, and **Revoke** to withdraw one of your own.

### With gnokey

```sh
REALM=gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
REMOTE=https://rpc.onyx.testnets.gno.land:443
HASH=$(sha256sum LICENSE | cut -d' ' -f1)
FEE="-gas-fee 30000ugnot -gas-wanted 30000000"   # Onyx min gas price: 1ugnot per 1000 gas

# Record a fingerprint with a note (max 140 bytes, one line)
gnokey maketx call -pkgpath $REALM -func Record -args "$HASH" -args "my note" \
  $FEE -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Attest a claim (max 80 bytes) about an address or a fingerprint
gnokey maketx call -pkgpath $REALM -func Attest -args g1... -args "reviewed their audit" \
  $FEE -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Revoke your attestation #2
gnokey maketx call -pkgpath $REALM -func Revoke -args 2 \
  $FEE -broadcast -chainid onyx-1 -remote $REMOTE mykey

# Read-only checks (no transaction)
gnokey query vm/qeval -data "$REALM.Status(2)" -remote $REMOTE         # "VALID" | "REVOKED" | "UNKNOWN"
gnokey query vm/qeval -data "$REALM.RecordCount(\"$HASH\")" -remote $REMOTE
gnokey query vm/qrender -data "$REALM:h/$HASH" -remote $REMOTE
```

Each write also pays Gno's storage deposit, about 0.6 to 1.6 testnet GNOT per entry (see *Cost and storage growth*).

### Pages

| Path | Shows |
|---|---|
| `/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2` | Intro, how to use, counts, latest 5 records and attestations |
| `…:h/<sha256>` | Everything about one fingerprint: each "Recorded by X at height H" (the first is marked *first seen*), attestations with **VALID**/**REVOKED** badges, and how to verify |
| `…:i/<g1 address>` | Attestations the address issued, attestations about it, and its records |
| `…:a/<id>` | One attestation: claim, issuer, subject, issue and revocation heights, badge |
| `…:h/<sha256>?page=2`, `…:i/<g1>?page=2` | Lists show 20 entries per page, oldest first, with previous and next links |

## Rules (enforced on chain)

- **Record(hash, note)**: `hash` must be exactly 64 lowercase hex characters (sha256). Uppercase is rejected so one file always maps to one key. The note is optional, one line, max 140 bytes. The same address cannot record the same hash twice; different addresses can.
- **Attest(subject, claim)**: `subject` is a valid `g1` address or a sha256 hash. The claim is required, one line, max 80 bytes. An issuer can't hold two active attestations with the same claim on the same subject: revoke first, then re-issue.
- **Revoke(id)**: only the original issuer, only once, and only for an existing id. The attestation is kept and stamped with the revocation height.
- **Text must show what it stores.** Notes and claims are rejected if they contain invalid UTF-8, control characters (including NEL U+0085 and the other C1 controls), line or paragraph separators (U+2028/U+2029), or any Unicode format character (category Cf: bidi embeddings, overrides and isolates U+202A–U+202E and U+2066–U+2069, zero-width U+200B–U+200F, BOM U+FEFF, soft hyphen, word joiner and the rest). A claim can't display as one sentence and store another.
- **Rendering is inert.** User text goes through `gno.land/p/nt/markdown/sanitize/v0` `InlineText`, so Markdown links, images, HTML and formatting show up as literal text. Sealbook then defuses gnoweb's mention autolinker: `@name` is backslash-escaped and the space before a bare `g1…` address becomes a no-break space, so neither becomes a `/u/…` link. We checked this by feeding Sealbook's rendered pages to gnoweb's own Markdown renderer from gno v1.8.0, as well as with string tests. The only links on a page are the ones Sealbook builds itself, from validated hashes, addresses and ids.

## Architecture

```
p/sealbook   gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2   pure logic, no chain access
  validate.gno   hash / subject / note / claim validation, Unicode rules, Inline() sanitising, error values
  book.gno       Book: records, attestations, per-subject and per-issuer paged lists (avl trees)
r/sealbook   gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2   realm: state + public API + Render
  sealbook.gno   Record / Attest / Revoke (crossing functions, cur realm), Status / RecordCount (read-only)
  render.gno     gnoweb pages: home, h/<hash>, i/<address>, a/<id>, ?page=N
```

(The directories keep the name `sealbook`; the module paths and package names are `sealbook2`.)

The package takes the caller and block height as arguments, so every rule can be unit-tested without a chain. The realm adds only what needs the chain: `cur.Previous().Address()` for the caller and `runtime.ChainHeight()` for the stamp. If another realm calls Sealbook, the entry belongs to that realm, not to the user who signed the transaction. Written for gno v1.8 (`cur realm` crossing functions) and deployed on Onyx (v1.8.0-rc.1).

### Cost and storage growth

- Every lookup and write is O(log n) in avl trees. The duplicate-claim check is one lookup in an `issuer|subject|claim` tree of active claims, not a scan. Counts are O(1) tree sizes, so `RecordCount` doesn't build a list.
- Every list on a page is capped: 5 on the home page, 20 per page on `h/` and `i/`, and the package never returns more than 50. A page therefore costs about the same however many entries a fingerprint or address has, and spamming one subject can't make its page or `Attest` unusable.
- **Storage grows with every entry, and the caller pays for it.** Gno charges a storage deposit of 100 ugnot per byte on Onyx. In the v2 demo, each record added about 15 KB (about 1.5 testnet GNOT, including a second record of an existing fingerprint). An attestation added 6 to 15 KB: 15 KB when it was the first entry about a subject, about 6 to 8 KB on a subject that already had entries. A revoke freed about 2 KB. Spam therefore costs the spammer, but the state is append-only and never pruned. Records and attestations are permanent by design.
- Gas per call was 6 to 14 M in the demo and rose as the trees filled. A Record took 8.6 M on an empty realm, and simulated Records took 13 to 15.6 M once there were 5 records. This hasn't been load-tested beyond the demo. The cause and the planned cuts are in *Gas / storage roadmap* below.

### Gas / storage roadmap

Gas grows with the number of objects written, not with scans: lookups stay O(log n). Two structural costs in the current code:

- `newIndex()` (`book.gno:98`, used at 146–153) always allocates two trees (Records and Attests). The first entry for a new hash or issuer therefore also persists an empty sibling tree, which matches the ~15 KB first-entry storage seen in the demo.
- Each `Record` is `Set` into three trees (`book.gno:173-176`: the primary records tree, the per-subject list, and the per-issuer list). avl trees are copy-on-write, so a write path-copies nodes. Each node is a realm object, which is why on-chain gas is much higher than `gno test`.

Planned cuts, not implemented in the deployed v2 (Gno package paths are immutable):

1. Create the per-subject and per-issuer lists lazily, on first add.
2. Store only padded ids in the secondary lists and look up the full record in the primary tree.
3. Use one tree per index (or one global tree) with prefixed keys such as `r/`+id and `a/`+id, instead of two trees per subject or issuer. This is the largest expected saving.
4. Keep sanitising off the write path (it only needs to run when a page is rendered).

## Tests

```sh
export PATH=$HOME/.gno/bin:$PATH GNOROOT=$HOME/.gno/src
gno test -v ./p/sealbook ./r/sealbook
```

- **p/sealbook** (9 tests):
  - hash validation (length, uppercase, non-hex, whitespace), subject parsing, note and claim limits and control characters;
  - Unicode rejection: U+202E and the other bidi controls, U+2028/U+2029, zero-width, BOM, soft hyphen, word joiner, NEL and C1 controls, and invalid UTF-8, while ordinary non-ASCII text is accepted;
  - `Inline`: no links or images, and `@` and bare-address mentions defused;
  - records: duplicate by the same caller, same hash by another caller, bad hash, too-long note, bad caller, counts, ordering;
  - attestations and revocation: bad subject, empty or too-long claim, duplicate active claim, unknown id, non-issuer, double revoke, re-issue after revoke;
  - paging: offsets, caps, bounds.
- **r/sealbook** (7 tests):
  - the same rejections through the realm's crossing functions, with real caller switching (`testing.SetRealm`) and block heights (`testing.SkipHeights`);
  - Render output for every page and error page;
  - re-issue after revoke;
  - U+202E, U+2028, U+200B and U+0085 rejected through the realm;
  - mention and link neutralisation in rendered pages;
  - a **wrapping-realm caller** (`testing.NewCodeRealm`): the record and attestation belong to the calling realm, and the signing user can't revoke them;
  - the **render cap**: 25 records give 20 on page 1 and 5 on page 2, the pager links are correct, junk `?page=` values fall back to page 1, and the same holds for issuer pages.

## Live on Onyx (v2, `sealbook2`)

Deployed from `deployer` = `g16h3jj82mgycwmj4q723gc76asm62emayf0uarq`, a throwaway testnet key. A second throwaway key, `issuer2` = `g1x0ahsxng03gr9xegqmm3tl6kauwc4rkgfhpcj6`, is used as a second address (our own second test key) so the pages can show two records of the same file. Both signing keys belong to SolWhale Labs; no outside issuer is claimed. The on-chain note text `independent second record` was written by us and cannot be changed, because chain data is immutable. Fees were 50,000 ugnot per addpkg and 30,000 ugnot per call (0.05 and 0.03 GNOT), plus each call's storage deposit.

| Step | Height | Tx hash (base64) | Tx (RPC) |
|---|---:|---|---|
| addpkg `gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2` | 1482410 | `dHaRpFWVjlVUxrWjxMJ1Y6u48dXakkRRXzlt3gZoaxY=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x747691a455958e5554c6b5a3c4c27563abb8f1d5da9244515f396dde06686b16) |
| addpkg `gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2` | 1482411 | `+ITvxzABFFWeZMB/G7Q5BhIrJ7MVI8LTEBMyw3F2Cz0=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xf884efc7300114559e64c07f1bb43906122b27b31523c2d3101332c371760b3d) |
| Record `p/sealbook/validate.gno` (deployer) | 1482433 | `PV2dGLiMNiHBw5vDsCbmRMv3BJM9xYv7E2qsOliLhQo=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x3d5d9d18b88c3621c1c39bc3b026e644cbf704933dc58bfb136aac3a588b850a) |
| Record `p/sealbook/book.gno` (deployer) | 1482434 | `y/HnNo01uVhyuxzQXEKyhpmA/ZzY0lY8cLYc3dPRwqk=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xcbf1e7368d35b95872bb1cd05c42b2869980fd9cd8d2563c70b61cddd3d1c2a9) |
| Record `r/sealbook/sealbook.gno` (deployer) | 1482435 | `7ezRRpuAJ3D9kLUZyhgYQTOGV5cUW512CfB4zBaOqpY=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xedecd1469b802770fd90b519ca18184133865797145b9d7609f078cc168eaa96) |
| Record `r/sealbook/render.gno` (deployer) | 1482436 | `BHAEtohpAyP5qpKnaXUQakf8LMoRTVGrNhuqs3+Qh4s=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x047004b688690323f9aa92a76975106a47fc2cca114d51ab361baab37f90878b) |
| Attest #1 on `book.gno` hash (deployer) | 1482437 | `/bi4Bp6WDL99ETPAGvYSeQe8cUtRSH/1KimnWu1pJW4=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xfdb8b8069e960cbf7d1133c01af6127907bc714b51487ff52a29a75aed69256e) |
| Attest #2 on issuer2's address (deployer) | 1482438 | `8qPnT1CvGxrj3KuN6DNedhrr/qUarNTratwux8sc+2g=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xf2a3e74f50af1b1ae3dcab8de8335e761aebfea51aacd4eb6adc2ec7cb1cfb68) |
| Revoke #2 (deployer) | 1482439 | `9GvI9sHRc+aY0YqpV3MNgMLz68d5npJubic8dklPkyI=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0xf46bc8f6c1d173e698d18aa957730d80c2f3ebc7799e926e6e273c76494f9322) |
| Record `r/sealbook/sealbook.gno` again (issuer2) | 1482440 | `MxgfN1JHuBH3hjeqfSlx28PUSSZdQU7ziJygIhEfWVA=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x33181f375247b811f78637aa7d2971dbc3d449265d414ef3889ca022111f5950) |
| send 1 GNOT deployer → issuer2 (storage deposit top-up) | 1482469 | `mo9lA/jtfkd3S4S5E2uNF3BuM7ZsXIGVUE1hJlbhBVw=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x9a8f6503f8ed7e47774b84b9136b8d17706e33b66c5c8195504d612656e1055c) |
| Attest #3 on `sealbook.gno` hash (issuer2) | 1482472 | `DyAbM5xRYiiSb55eX1rVtoKiiYvB3TinADhqThmroJI=` | [tx](https://rpc.onyx.testnets.gno.land/tx?hash=0x0f201b339c516228926f9e5e5f5ad5b682a2898bc1dd38a700386a4e19aba092) |

Pages with this data:

- `validate.gno`: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/4a2f1dc6da827f258f13acd5a9b6ca16e8d5b55c60f0113a40c3cabdc385e086
- `book.gno`, recorded and attested (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/64c9d00922c2452be72a48f10dc65779e02be9a444e2f8e8a7e12630076cbca9
- `sealbook.gno`, recorded by two addresses and attested by issuer2: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/7a62200b421c32a40de4d13e03b6769813786c5818e33e842de0fe8d2213d795
- `render.gno`: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/823563408d9a5fef385de8cac97b56846ef4f22acd0dda03942b4e9412eee5e0
- Attestation #1 (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:a/1 · #2 (REVOKED): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:a/2 · #3 (VALID): https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:a/3
- Issuers: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:i/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq · https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:i/g1x0ahsxng03gr9xegqmm3tl6kauwc4rkgfhpcj6

**Self-check:** Sealbook records all four of its deployed source files: `p/sealbook/validate.gno`, `p/sealbook/book.gno`, `r/sealbook/sealbook.gno` and `r/sealbook/render.gno`. `deploy.sh` sends them byte-for-byte, so their sha256 in this repo equals both the on-chain source (the package's `$source` view) and the recorded fingerprints. Run `sha256sum p/sealbook/validate.gno p/sealbook/book.gno r/sealbook/sealbook.gno r/sealbook/render.gno` and compare with the pages above. Tests, `gnomod.toml` and the LICENSE are not recorded in v2.

The earlier v1 deployment (`gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook`: deploy txs at heights 1482061 and 1482062, demo data at 1482065–1482089) is still on chain. Its README table is in git history at commit `3c047f1`.

## Deploy and demo scripts

Both scripts read everything from the environment and never contain or print secrets. The key password is fed to gnokey on stdin from a file.

```sh
export NS=g1...                       # your address = namespace
export GNOKEY_HOME=/path/to/keybase   # gnokey home holding KEY
export GNOKEY_PW_FILE=/path/to/pw     # password file (keep it out of the repo)
export KEY=deployer
./scripts/deploy.sh                   # addpkg p, then r; SUFFIX defaults to the gnomod path (sealbook2)
KEY2=issuer2 KEY2_ADDR=g1... ./scripts/demo.sh   # 4 records, 2 attestations, 1 revoke, plus the optional second test key
```

For a new `NS` or `SUFFIX`, `deploy.sh` rewrites the module paths, package names and the realm's import in a temporary copy. With the defaults it's a no-op, so the deployed bytes equal the repo. Both scripts default to `onyx-1` and refuse `gnoland-1` (mainnet).

## Honest status

- **Testnet only.** Live on Onyx (`onyx-1`). Not on mainnet, and testnet state may be reset by the Gno team.
- **Demo data is scripted by the team.** Every record and attestation listed above was made by SolWhale Labs' own two throwaway testnet keys to show the flows. No outside users are claimed.
- A notary proves *who* sealed *what* and *when* (block height), not that a claim is true. Judge an attestation by its issuer.
- Block height is the timestamp; Sealbook doesn't convert it to wall-clock time.
- Storage is append-only and paid by each caller (see *Cost and storage growth*).
- **AI-assisted build.** The code, tests and docs were written with AI assistance.

## License

MIT, see [LICENSE](LICENSE). © 2026 SolWhale Labs.
