# DoraHacks BUIDL submission: Sealbook

Hackathon: Gnome Tavern (https://dorahacks.io/hackathon/gnome-tavern)

## Name

Sealbook

## Tagline

A public notary on Gno.land: seal a file's fingerprint, vouch for it, and revoke honestly.

## Short description (under 280 characters)

Sealbook is a notary realm on Gno.land. Record a file's sha256 fingerprint with your address and the block height, attest short claims about addresses or files, and revoke them. Revoked claims stay visible. Every entry has its own gnoweb page. By SolWhale Labs.

## Long description

**Problem.** "This is the file I approved" and "I vouch for this address" are claims people make every day in chats and forums, with nothing behind them. There's no neutral record of who saw which bytes and when, and when a claim goes stale it is usually just deleted, so nobody can see it was ever made or withdrawn.

**Solution.** Sealbook is a small, public notary that runs entirely on chain and renders in gnoweb:

- **Record(hash, note)** stores a sha256 fingerprint with the caller's address and the block height. The file never leaves your machine. One record per address per fingerprint; different addresses can record the same file, and the first one is marked *first seen*.
- **Attest(subject, claim)** lets an issuer make a short claim about a `g1` address or a fingerprint.
- **Revoke(id)**: only the issuer can withdraw their attestation, once. It is never deleted. It stays on its page as **REVOKED**, with the height it was withdrawn at.

**How it works.** A pure package (`gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2`) holds all the rules:
- Strict hash validation (64 lowercase hex), subject parsing and length caps.
- Invisible and bidi Unicode is rejected (format characters, U+2028/U+2029, control characters), so a claim can't display as one sentence and store another.
- A `Book` keeps per-subject and per-issuer lists in avl trees. Lookups are O(log n), counts are O(1), and the duplicate-claim check is a single tree lookup.
- Every page is capped at 20 entries per list, with `?page=N` navigation, so no subject can be spammed into an unusable page.
- The package takes the caller and height as arguments, so every rule is unit-tested without a chain.

The realm (`gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2`) adds the gno v1.8 crossing entry points (`cur realm`). It reads the caller with `cur.Previous().Address()` and the height with `runtime.ChainHeight()`, and renders four pages: home, `:h/<hash>` ("Recorded by X at height H", VALID/REVOKED badges, how to verify), `:i/<address>` and `:a/<id>`. User text goes through `p/nt/markdown/sanitize`, and gnoweb's @-mention and bare-address autolinks are defused, so the only links on a page are Sealbook's own. Read-only `Status(id)` and `RecordCount(hash)` let other realms or scripts check an entry with one query.

16 tests cover every happy path and every rejection: bad hash, too-long note, duplicate, non-issuer revoke, double revoke, unknown id, bidi and line-separator characters. They also cover re-issue after revoke, a wrapping-realm caller, the page cap and the Render output of each page.

**Live links (Onyx testnet, onyx-1).**
- App: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
- Verification page for Sealbook's own realm source, recorded by two addresses: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:h/7a62200b421c32a40de4d13e03b6769813786c5818e33e842de0fe8d2213d795
- A VALID attestation: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:a/1 · a REVOKED one: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2:a/2
- Package: https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2

Sealbook notarises its own code. All four deployed source files (validate.gno, book.gno, sealbook.gno and render.gno) are recorded in Sealbook itself, and the repo's copies hash to the same fingerprints. Tests, gnomod.toml and the LICENSE are not recorded. The current deployment is `sealbook2`; an earlier v1 at `…/sealbook` stays on chain because Gno package paths are immutable.

**What's different.** There are no tokens or payments. It's a public good about provenance and accountability. Revocation is explicit and permanent, not deletion. Pages are designed for people, not explorers: one link per file you can hand to anyone, who can re-hash their copy and compare.

**Honest status.** Testnet only (Onyx). Not deployed to mainnet. All demo records and attestations were scripted by the SolWhale Labs team from two throwaway testnet keys, and no outside users are claimed. A notary proves who sealed what and when (block height), not that a claim is true. Storage is append-only and each caller pays for it through Gno's storage deposit, about 1.5 testnet GNOT per record in the demo. Built with AI assistance.

## Tech stack

Gno (gno v1.8, `cur realm` crossing functions), Gno.land Onyx testnet (`onyx-1`, v1.8.0-rc.1), gnoweb Markdown rendering, `gno.land/p/nt/avl/v0`, `gno.land/p/nt/markdown/sanitize/v0`, gnokey, `gno test` with `uassert`/`urequire`/`testutils`, and POSIX shell deploy and demo scripts.

## Links

- Live realm: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
- Package: https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook2
- Code repository: https://github.com/solwhalelabs/sealbook
- Demo video: https://github.com/solwhalelabs/sealbook/blob/main/media/sealbook-demo.mp4
- Demo video (raw): https://raw.githubusercontent.com/solwhalelabs/sealbook/main/media/sealbook-demo.mp4
- Team: SolWhale Labs
