# MFA runbook — the admin go-live gate

> Status: **client surface SHIPPED, project + policy PENDING.**
> The 2026-11-06 audit's only go-live blocker. The app's 4-layer gate
> (password → OTP → pattern → biometric) is device privacy; the server
> authenticates the **password grant only**. A stolen password plus a direct
> GoTrue call reads every admin quote at `aal1`.

## What exists in the repo today

| Piece | Where | State |
|---|---|---|
| TOTP client API (list / enroll / challenge / verify / unenroll) | `packages/adawy_core/lib/src/net/supabase_auth_mfa.dart` (`SupabaseMfaApi`) | **shipped**, 9 tests (`test/supabase_mfa_client_test.dart`) |
| `aal2` RLS gate (pack + print admin reads, `auth.jwt()->>'aal'`) | `supabase/migrations/20261107000001_admin_mfa_aal2_gate.sql` | **drafted, PENDING** — safe to apply early (no-op until a factor is verified) |
| Enrollment UI | not built | **next wave** — needs a live project to prove the ceremony |

The migration is deliberately lockout-proof: it enforces `aal2` **only for a
user who already has a verified factor** (`public.has_verified_mfa()`), so an
account that has not enrolled keeps its current access. That is what makes
"apply before everyone enrolled" safe.

## Steps (owner + PM window)

1. **Enable TOTP MFA** in the Supabase project:
   dashboard → Authentication → Providers/Settings → Multi-Factor Auth →
   enable TOTP. (No repo change; `supabase/config.toml` `[auth.mfa]` can record
   it once the CLI supports the key — verify against the installed CLI version
   before adding it, do not guess the key name.)
2. **Enroll every privileged account** (pack admin, print admin, group staff
   admins) using the shipped client surface, from a device:
   ```dart
   final enroll = await auth.mfaEnroll(accessToken: jwt);   // scan the QR
   final ch = await auth.mfaChallenge(accessToken: jwt, factorId: enroll.id);
   final aal2 = await auth.mfaVerify(
     accessToken: jwt,
     factorId: enroll.id,
     challengeId: ch.id,
     code: typed6Digits,
   );  // persist exactly like a password-grant session
   ```
   Until the enrollment UI lands, this runs from a one-off debug screen or a
   script against the project.
3. **Apply the migration** in a PM-approved live window (`db push`, then the
   tombstone in the file flips to APPLIED with the window date).
4. **Probe behaviourally** (status codes only, no PII):
   - admin with a verified factor, `aal2` JWT → 1+ rows
   - same admin, `aal1` JWT (fresh password grant, no challenge) → **0 rows**
   - anon → 0 rows · non-admin authed → 0 rows
   - `pack-quote` guest submit → still 200 (the guest path is untouched)
5. **Record** the window in `E:\adawy_work\docs\remediation-plan.md`.

## Revert

Copy the previous policy bodies from the comment block at the end of the
migration (`20261006000002` pack shape / `20261006000012` print shape) and
recreate them; then drop `public.jwt_aal2()` and `public.has_verified_mfa()`.

## Do NOT

- Do NOT apply the policy and then leave admins unenrolled *and* delete their
  factors — the `has_verified_mfa()` guard means a **zero-factor** account is
  still allowed; that is the bootstrap allowance, not a bug. Removing it
  (`and public.jwt_aal2()`) hard-locks every unenrolled admin.
- Do NOT log the enrollment secret or the TOTP code anywhere.
- Do NOT treat enrollment alone as protection: the factor is `unverified`
  until the first successful `mfaVerify`.
