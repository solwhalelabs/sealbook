package sealbook

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/p/nt/urequire/v0"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

// sha256("hello\n") and sha256("") — real digests, just used as fixtures.
const (
	h1 = "5891b5b522d5df086d0ff0b110fbd9d21bb4fc7163af34d08286a2e846f6be03"
	h2 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
)

func TestValidateHash(t *testing.T) {
	uassert.NoError(t, ValidateHash(h1))
	for _, bad := range []string{
		"",
		h1[:63],
		h1 + "0",
		strings.ToUpper(h1),
		"g" + h1[1:],
		" " + h1[1:],
	} {
		uassert.ErrorIs(t, ValidateHash(bad), ErrBadHash, "should reject "+bad)
	}
}

func TestParseSubject(t *testing.T) {
	k, err := ParseSubject(h1)
	uassert.NoError(t, err)
	uassert.Equal(t, "hash", k.String())
	k, err = ParseSubject(string(alice))
	uassert.NoError(t, err)
	uassert.Equal(t, "address", k.String())
	for _, bad := range []string{"", "hello", "g1abc", strings.ToUpper(h1), string(alice) + "x"} {
		_, err := ParseSubject(bad)
		uassert.ErrorIs(t, err, ErrBadSubject, "should reject "+bad)
	}
}

func TestValidateText(t *testing.T) {
	n, err := ValidateNote("  hi  ")
	uassert.NoError(t, err)
	uassert.Equal(t, "hi", n)
	n, err = ValidateNote("")
	uassert.NoError(t, err)
	uassert.Equal(t, "", n)
	_, err = ValidateNote(strings.Repeat("x", MaxNoteLen))
	uassert.NoError(t, err)
	_, err = ValidateNote(strings.Repeat("x", MaxNoteLen+1))
	uassert.ErrorIs(t, err, ErrNoteTooLong)
	_, err = ValidateNote("two\nlines")
	uassert.ErrorIs(t, err, ErrControlChars)

	_, err = ValidateClaim("   ")
	uassert.ErrorIs(t, err, ErrClaimEmpty)
	_, err = ValidateClaim(strings.Repeat("y", MaxClaimLen+1))
	uassert.ErrorIs(t, err, ErrClaimTooLong)
	_, err = ValidateClaim("tab\there")
	uassert.ErrorIs(t, err, ErrControlChars)
	c, err := ValidateClaim(strings.Repeat("y", MaxClaimLen))
	uassert.NoError(t, err)
	uassert.Equal(t, MaxClaimLen, len(c))
}

func TestEscapeMarkdown(t *testing.T) {
	out := EscapeMarkdown("[x](http://evil) *b* ![i](y)")
	uassert.False(t, strings.Contains(out, "]("), "link syntax neutralised")
	uassert.Equal(t, `\[x\]\(http://evil\) \*b\* \!\[i\]\(y\)`, out)
}

func TestRecord(t *testing.T) {
	b := NewBook()
	id, err := b.Record(alice, h1, " the LICENSE ", 10)
	urequire.NoError(t, err)
	uassert.Equal(t, 1, id)
	r, ok := b.Rec(1)
	urequire.True(t, ok)
	uassert.Equal(t, h1, r.Hash)
	uassert.Equal(t, "the LICENSE", r.Note)
	uassert.Equal(t, alice, r.By)
	uassert.Equal(t, int64(10), r.Height)

	// same caller, same hash: rejected
	_, err = b.Record(alice, h1, "again", 11)
	uassert.ErrorIs(t, err, ErrDuplicate)
	// other caller, same hash: fine
	id, err = b.Record(bob, h1, "", 12)
	uassert.NoError(t, err)
	uassert.Equal(t, 2, id)
	// same caller, other hash: fine
	_, err = b.Record(alice, h2, "", 13)
	uassert.NoError(t, err)

	_, err = b.Record(alice, "nothex", "", 14)
	uassert.ErrorIs(t, err, ErrBadHash)
	_, err = b.Record(alice, h2[:10], "", 14)
	uassert.ErrorIs(t, err, ErrBadHash)
	_, err = b.Record(bob, h2, strings.Repeat("n", MaxNoteLen+1), 14)
	uassert.ErrorIs(t, err, ErrNoteTooLong)
	_, err = b.Record(address("nope"), h2, "", 14)
	uassert.ErrorIs(t, err, ErrBadCaller)

	recs := b.RecordsOf(h1)
	urequire.Equal(t, 2, len(recs))
	uassert.Equal(t, alice, recs[0].By)
	uassert.Equal(t, bob, recs[1].By)
	uassert.Equal(t, 2, len(b.RecordsBy(alice)))
	uassert.Equal(t, 0, len(b.RecordsOf("0000")))
	latest := b.LatestRecords(2)
	urequire.Equal(t, 2, len(latest))
	uassert.Equal(t, 3, latest[0].ID)
	r1, a1, rv := b.Counts()
	uassert.Equal(t, 3, r1)
	uassert.Equal(t, 0, a1)
	uassert.Equal(t, 0, rv)
}

func TestAttestAndRevoke(t *testing.T) {
	b := NewBook()
	id, err := b.Attest(alice, string(bob), "  reviewed the code  ", 5)
	urequire.NoError(t, err)
	uassert.Equal(t, 1, id)
	a, ok := b.Attestation(1)
	urequire.True(t, ok)
	uassert.Equal(t, "address", a.Kind.String())
	uassert.Equal(t, "reviewed the code", a.Claim)
	uassert.Equal(t, "VALID", a.Status())

	id2, err := b.Attest(bob, h1, "matches release v1", 6)
	urequire.NoError(t, err)
	uassert.Equal(t, "hash", b.MustAttestation(id2).Kind.String())

	_, err = b.Attest(alice, "hello", "x", 7)
	uassert.ErrorIs(t, err, ErrBadSubject)
	_, err = b.Attest(alice, h1, "", 7)
	uassert.ErrorIs(t, err, ErrClaimEmpty)
	_, err = b.Attest(alice, h1, strings.Repeat("c", MaxClaimLen+1), 7)
	uassert.ErrorIs(t, err, ErrClaimTooLong)
	_, err = b.Attest(alice, string(bob), "reviewed the code", 7)
	uassert.ErrorIs(t, err, ErrDuplicateClaim)

	// revoke rules
	uassert.ErrorIs(t, b.Revoke(alice, 99, 8), ErrUnknownID)
	uassert.ErrorIs(t, b.Revoke(alice, 0, 8), ErrUnknownID)
	uassert.ErrorIs(t, b.Revoke(bob, 1, 8), ErrNotIssuer)
	uassert.NoError(t, b.Revoke(alice, 1, 9))
	a, _ = b.Attestation(1)
	uassert.True(t, a.Revoked)
	uassert.Equal(t, int64(9), a.RevokedHeight)
	uassert.Equal(t, "REVOKED", a.Status())
	uassert.ErrorIs(t, b.Revoke(alice, 1, 10), ErrAlreadyRevoked)

	// once revoked, the same claim may be issued again; the old one stays
	id3, err := b.Attest(alice, string(bob), "reviewed the code", 11)
	uassert.NoError(t, err)
	about := b.AttestationsAbout(string(bob))
	urequire.Equal(t, 2, len(about))
	uassert.Equal(t, "REVOKED", about[0].Status())
	uassert.Equal(t, "VALID", about[1].Status())
	uassert.Equal(t, id3, about[1].ID)

	uassert.Equal(t, 2, len(b.AttestationsBy(alice)))
	uassert.Equal(t, 1, len(b.AttestationsBy(bob)))
	uassert.Equal(t, 0, len(b.AttestationsBy(testutils.TestAddress("nobody"))))
	latest := b.LatestAttestations(10)
	urequire.Equal(t, 3, len(latest))
	uassert.Equal(t, id3, latest[0].ID)
	_, att, rv := b.Counts()
	uassert.Equal(t, 3, att)
	uassert.Equal(t, 1, rv)
}
