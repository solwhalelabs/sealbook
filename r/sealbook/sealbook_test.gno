package sealbook

import (
	"chain/runtime"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/p/nt/urequire/v0"

	sb "gno.land/p/g16h3jj82mgycwmj4q723gc76asm62emayf0uarq/sealbook"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

const (
	h1 = "5891b5b522d5df086d0ff0b110fbd9d21bb4fc7163af34d08286a2e846f6be03" // sha256("hello\n")
	h2 = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" // sha256("")
)

func reset() { book = sb.NewBook() }

func TestRecord(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(alice))
	h := runtime.ChainHeight()
	id := Record(cross(cur), h1, "hello file")
	uassert.Equal(t, 1, id)
	r, ok := book.Rec(1)
	urequire.True(t, ok)
	uassert.Equal(t, alice, r.By)
	uassert.Equal(t, h, r.Height)
	uassert.Equal(t, 1, RecordCount(h1))

	uassert.AbortsWithMessage(t, cur, sb.ErrDuplicate.Error(), func() { Record(cross(cur), h1, "again") })
	uassert.AbortsWithMessage(t, cur, sb.ErrBadHash.Error(), func() { Record(cross(cur), "abc", "") })
	uassert.AbortsWithMessage(t, cur, sb.ErrBadHash.Error(), func() { Record(cross(cur), strings.ToUpper(h2), "") })
	uassert.AbortsWithMessage(t, cur, sb.ErrNoteTooLong.Error(), func() {
		Record(cross(cur), h2, strings.Repeat("n", sb.MaxNoteLen+1))
	})
	uassert.AbortsWithMessage(t, cur, sb.ErrControlChars.Error(), func() { Record(cross(cur), h2, "a\nb") })

	// a different caller may record the same hash
	testing.SkipHeights(3)
	testing.SetRealm(testing.NewUserRealm(bob))
	id = Record(cross(cur), h1, "")
	uassert.Equal(t, 2, id)
	uassert.Equal(t, 2, RecordCount(h1))
	r, _ = book.Rec(2)
	uassert.Equal(t, h+3, r.Height)
}

func TestAttestRevoke(cur realm, t *testing.T) {
	reset()
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Attest(cross(cur), string(bob), "audited the deploy script")
	uassert.Equal(t, 1, id)
	uassert.Equal(t, "VALID", Status(1))
	id = Attest(cross(cur), h1, "official v1 release")
	uassert.Equal(t, 2, id)

	uassert.AbortsWithMessage(t, cur, sb.ErrBadSubject.Error(), func() { Attest(cross(cur), "bob", "x") })
	uassert.AbortsWithMessage(t, cur, sb.ErrBadSubject.Error(), func() { Attest(cross(cur), h1[:40], "x") })
	uassert.AbortsWithMessage(t, cur, sb.ErrClaimEmpty.Error(), func() { Attest(cross(cur), h1, " ") })
	uassert.AbortsWithMessage(t, cur, sb.ErrClaimTooLong.Error(), func() {
		Attest(cross(cur), h1, strings.Repeat("c", sb.MaxClaimLen+1))
	})
	uassert.AbortsWithMessage(t, cur, sb.ErrDuplicateClaim.Error(), func() { Attest(cross(cur), h1, "official v1 release") })

	// non-issuer cannot revoke
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsWithMessage(t, cur, sb.ErrNotIssuer.Error(), func() { Revoke(cross(cur), 1) })
	uassert.AbortsWithMessage(t, cur, sb.ErrUnknownID.Error(), func() { Revoke(cross(cur), 42) })

	testing.SkipHeights(5)
	testing.SetRealm(testing.NewUserRealm(alice))
	Revoke(cross(cur), 1)
	uassert.Equal(t, "REVOKED", Status(1))
	uassert.Equal(t, "VALID", Status(2))
	uassert.Equal(t, "UNKNOWN", Status(3))
	a, _ := book.Attestation(1)
	uassert.Equal(t, a.Height+5, a.RevokedHeight)
	uassert.AbortsWithMessage(t, cur, sb.ErrAlreadyRevoked.Error(), func() { Revoke(cross(cur), 1) })
	uassert.AbortsWithMessage(t, cur, sb.ErrUnknownID.Error(), func() { Revoke(cross(cur), 0) })
}

func TestRender(cur realm, t *testing.T) {
	reset()
	out := Render("")
	uassert.True(t, strings.Contains(out, "# 🔏 Sealbook"))
	uassert.True(t, strings.Contains(out, "_Nothing recorded yet._"))
	uassert.True(t, strings.Contains(out, "**0** records"))

	testing.SetRealm(testing.NewUserRealm(alice))
	Record(cross(cur), h1, "notes [x](http://evil) *bold*")
	hRec := runtime.ChainHeight()
	Attest(cross(cur), h1, "release build")
	Attest(cross(cur), string(bob), "trusted reviewer")
	testing.SkipHeights(2)
	Revoke(cross(cur), 2)
	testing.SetRealm(testing.NewUserRealm(bob))
	Record(cross(cur), h1, "")

	base := base()

	home := Render("")
	uassert.True(t, strings.Contains(home, "**2** records · **2** attestations · **1** revoked"), home)
	uassert.True(t, strings.Contains(home, "$help&func=Record"))
	uassert.True(t, strings.Contains(home, base+":h/"+h1))
	uassert.True(t, strings.Contains(home, "⛔ REVOKED"))
	uassert.True(t, strings.Contains(home, "✅ VALID"))
	uassert.False(t, strings.Contains(home, "](http://evil"), "user note must not become a link")

	hp := Render("h/" + h1)
	uassert.True(t, strings.Contains(hp, "Recorded by [`"+string(alice)[:8]), hp)
	uassert.True(t, strings.Contains(hp, " at height **"+strconv.FormatInt(hRec, 10)+"**"), hp)
	uassert.True(t, strings.Contains(hp, "first seen"))
	uassert.True(t, strings.Contains(hp, "## Records (2)"))
	uassert.True(t, strings.Contains(hp, "## Attestations (1)"))
	uassert.True(t, strings.Contains(hp, "✅ VALID"))
	uassert.True(t, strings.Contains(hp, base+":i/"+string(alice)))
	uassert.True(t, strings.Contains(hp, "sha256sum"))

	uassert.True(t, strings.Contains(Render("h/"+h2), "Not in Sealbook"))
	uassert.True(t, strings.Contains(Render("h/nothex"), "is not a sha256 fingerprint"))

	ip := Render("i/" + string(alice))
	uassert.True(t, strings.Contains(ip, "## Attestations issued (2)"), ip)
	uassert.True(t, strings.Contains(ip, "## Records made (1)"))
	uassert.True(t, strings.Contains(Render("i/"+string(bob)), "## Attestations about this address (1)"))
	uassert.True(t, strings.Contains(Render("i/nope"), "is not a valid g1 address"))

	ap := Render("a/2")
	uassert.True(t, strings.Contains(ap, "# 🔏 Attestation #2"))
	uassert.True(t, strings.Contains(ap, "## ⛔ REVOKED"))
	uassert.True(t, strings.Contains(ap, "| Revoked at height |"))
	uassert.False(t, strings.Contains(ap, "revoke this attestation"))
	ap1 := Render("a/1")
	uassert.True(t, strings.Contains(ap1, "## ✅ VALID"))
	uassert.True(t, strings.Contains(ap1, "$help&func=Revoke&id=1"))
	uassert.True(t, strings.Contains(Render("a/9"), "There is no attestation #9"))
	uassert.True(t, strings.Contains(Render("a/x"), "Attestation ids are numbers"))
	uassert.True(t, strings.Contains(Render("zzz"), "# Not found"))
}
