/// Tests for the shared server validators.
///   deno test supabase/functions/_shared/validate_test.ts
/// No external imports on purpose: runs offline (no JSR/network fetch).

import { isValidEmail, isValidPhone } from "./validate.ts";

function assertEquals<T>(actual: T, expected: T, label: string): void {
  if (actual !== expected) {
    throw new Error(`${label}: expected ${String(expected)}, got ${String(actual)}`);
  }
}

/// Accepted phones: Egyptian local/+20/0020, other countries, and the
/// separator forms users actually paste from WhatsApp / business cards.
const VALID_PHONES: ReadonlyArray<readonly [string, string]> = [
  ["egyptian local", "01012345678"],
  ["egyptian +20", "+201012345678"],
  ["egyptian +20 spaced", "+20 101 234 5678"],
  ["egyptian 0020", "00201012345678"],
  ["egyptian dashed", "010-1234-5678"],
  ["uae international", "+971501234567"],
  ["uk 0044", "0044 20 7946 0958"],
  ["us dashed", "555-234-5678"],
  ["parenthesised", "(020) 7946 0958"],
  ["padded whitespace", "  01012345678  "],
  ["shortest accepted (7)", "1234567"],
  ["longest accepted (15)", "+123456789012345"],
];

for (const [label, value] of VALID_PHONES) {
  Deno.test(`isValidPhone accepts ${label}: ${JSON.stringify(value)}`, () => {
    assertEquals(isValidPhone(value), true, label);
  });
}

/// Rejected phones: junk that the old `trim().length >= 6` rule let through.
const INVALID_PHONES: ReadonlyArray<readonly [string, string]> = [
  ["letters mixed in", "0101234567a"],
  ["all letters", "abcdefgh"],
  ["too short", "123"],
  ["too short without separators", "12-34"],
  ["too long (16 digits)", "1234567890123456"],
  ["too long with + (16 digits)", "+1234567890123456"],
  ["empty", ""],
  ["whitespace only", "   "],
  ["at sign only", "@"],
  ["at sign inside digits", "010@12345678"],
  ["plus only", "+"],
  ["double plus", "++201012345678"],
  ["plus not leading", "20+1012345678"],
  ["dots", "010.12345678"],
  ["emoji", "01012345678🙂"],
];

for (const [label, value] of INVALID_PHONES) {
  Deno.test(`isValidPhone rejects ${label}: ${JSON.stringify(value)}`, () => {
    assertEquals(isValidPhone(value), false, label);
  });
}

/// The strict Egyptian client rule stays a client concern: the server
/// must not fail numbers that the client accepts, and it must stay looser
/// than the client for non-Egyptian leads.
Deno.test("isValidPhone accepts every Egyptian form the client accepts", () => {
  const egyptianClientForms = [
    "01012345678",
    "+201012345678",
    "00201012345678",
    "1012345678",
    "+20 101 234 5678",
    "011-1234-5678",
    "01212345678",
    "01512345678",
  ];
  for (const value of egyptianClientForms) {
    assertEquals(isValidPhone(value), true, `egyptian parity ${value}`);
  }
});

/// isValidEmail is intentionally unchanged in this task; these pins only
/// guard against accidental collateral edits.
Deno.test("isValidEmail accepts ordinary addresses", () => {
  assertEquals(isValidEmail("sales@adawygroup.com"), true, "corporate");
  assertEquals(isValidEmail("a.b+tag@example.co.uk"), true, "plus tag");
});

Deno.test("isValidEmail rejects malformed addresses", () => {
  assertEquals(isValidEmail("a@b"), false, "no dot in domain");
  assertEquals(isValidEmail("no-at.example.com"), false, "missing @");
  assertEquals(isValidEmail("spaced @example.com"), false, "space");
  assertEquals(isValidEmail(""), false, "empty");
});
