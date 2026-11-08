import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  isAllowedOrBlank,
  PACK_SPEC,
} from "./pack_spec.ts";

// SPEC ALLOW-LIST contract (2026-11-07): the closed vocabulary the pack-quote
// edge function enforces. These ids are mirrored from the Flutter builder
// (apps/pack_app/lib/shared/data/mock_build_options.dart + mock_products.dart)
// — a builder option added without touching this list is a 422 at submit time,
// which is exactly the drift this test is meant to make loud.

Deno.test("isAllowedOrBlank: blank is always allowed (nullable columns)", () => {
  assert(isAllowedOrBlank("", PACK_SPEC.layers));
  assert(isAllowedOrBlank("", PACK_SPEC.products));
});

Deno.test("isAllowedOrBlank: a member passes, a stranger fails", () => {
  assert(isAllowedOrBlank("stand-up-pouch", PACK_SPEC.products));
  assert(isAllowedOrBlank("three-layers", PACK_SPEC.layers) === false);
  assert(isAllowedOrBlank("4", PACK_SPEC.layers));
  assert(isAllowedOrBlank("giga-size", PACK_SPEC.sizes) === false);
});

Deno.test("every family is non-empty and internally unique", () => {
  for (const [name, list] of Object.entries(PACK_SPEC)) {
    assert(list.length > 0, `${name} must not be empty`);
    assertEquals(new Set(list).size, list.length, `${name} has a duplicate id`);
  }
});

Deno.test("the wizard's own tokens are all accepted", () => {
  // One representative from each family, exactly as the builder emits them.
  assert(PACK_SPEC.products.includes("stand-up-pouch-with-zipper"));
  assert(PACK_SPEC.layers.includes("unsure"));
  assert(PACK_SPEC.shapes.includes("flat-drip-coffee"));
  assert(PACK_SPEC.sizes.includes("custom"));
  assert(PACK_SPEC.materials.includes("recyclable-mono"));
  assert(PACK_SPEC.finishes.includes("soft-touch-matte"));
  assert(PACK_SPEC.extras.includes("degassing-valve"));
  assert(PACK_SPEC.quantities.includes("200000+"));
});

Deno.test("the injected-dangerous shapes are NOT members", () => {
  // The allow-list is the guard: free text, SQL-ish payloads, path-ish values
  // and over-long strings can never reach the insert.
  const hostile = [
    "1' OR '1'='1",
    "'; drop table pack_quotes; --",
    "../../etc/passwd",
    "x".repeat(200),
    "Stand-Up Pouch", // display copy, not the id
  ];
  for (const value of hostile) {
    assertEquals(isAllowedOrBlank(value, PACK_SPEC.products), false);
    assertEquals(isAllowedOrBlank(value, PACK_SPEC.finishes), false);
  }
});

Deno.test("extras: only wizard ids (or blank) are accepted", () => {
  const ok = ["zipper", "tin-tie", ""];
  const bad = ["zipper", "free-form note"];
  assert(ok.every((e) => e === "" || PACK_SPEC.extras.includes(e)));
  assert(bad.every((e) => e === "" || PACK_SPEC.extras.includes(e)) === false);
});
