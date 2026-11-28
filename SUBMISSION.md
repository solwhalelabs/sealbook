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

**How it works.** A pure package (`gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook`) holds all the rules: strict hash validation (64 lowercase hex), subject parsing, length caps, single-line text, Markdown escaping, and a `Book` indexed by subject and by issuer in avl trees. It takes the caller and height as arguments, so every rule is unit-tested without a chain. The realm (`gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook`) adds the gno v1.8 crossing entry points (`cur realm`), reads the caller with `cur.Previous().Address()` and the height with `runtime.ChainHeight()`, and renders the pages: home, `:h/<hash>` ("Recorded by X at height H", VALID/REVOKED badges, how to verify), `:i/<address>` and `:a/<id>`. Read-only `Status(id)` and `RecordCount(hash)` let other realms or scripts check an entry with one query. Tests cover every happy path and every rejection (bad hash, too-long note, duplicate, non-issuer revoke, double revoke, unknown id) plus the Render output of each page.

**Live links (Onyx testnet, onyx-1).**
- App: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook
- Verification page for the repo's LICENSE, recorded by two addresses: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:h/790afd599db696c805637cd0c1fea9d27da749cfff698ccac638231dd203cac5
- A VALID attestation: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:a/1 · a REVOKED one: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook:a/2
- Package: https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook

Sealbook notarises its own code: the fingerprints of the deployed package and realm sources are recorded and attested in Sealbook itself.

**What's different.** There are no tokens or payments. It's a public good about provenance and accountability. Revocation is explicit and permanent, not deletion. Pages are designed for people, not explorers: one link per file you can hand to anyone, who can re-hash their copy and compare.

**Honest status.** Testnet only (Onyx). Not deployed to mainnet. All demo records and attestations were scripted by the SolWhale Labs team from two throwaway testnet keys, and no outside users are claimed. A notary proves who sealed what and when (block height), not that a claim is true. Built with AI assistance.

## Tech stack

Gno (gno v1.8, `cur realm` crossing functions), Gno.land Onyx testnet (`onyx-1`, v1.8.0-rc.1), gnoweb Markdown rendering, `gno.land/p/nt/avl/v0`, gnokey, `gno test` with `uassert`/`urequire`/`testutils`, and POSIX shell deploy and demo scripts.

## Links

- Live realm: https://onyx.testnets.gno.land/r/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook
- Package: https://onyx.testnets.gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook
- Code repository: _to be added when the public repo is published (planned: github.com/solwhalelabs/sealbook)_
- Demo video: _to be added_
- Team: SolWhale Labs
