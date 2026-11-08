// pack-quote SPEC ALLOW-LISTS (2026-11-07, audit finding "server does not
// enforce product/spec allow-lists").
//
// The bag builder's option ids are the closed vocabulary of the product: the
// wizard can only emit these tokens, so the server accepts exactly these and
// nothing else. Before this file the edge function only length-capped the
// fields, which let any authenticated caller write arbitrary spec text into
// `pack_quotes` (integrity, not injection — the insert is parameterized).
//
// MIRROR CONTRACT: the ids come from `apps/pack_app/lib/shared/data/
// mock_build_options.dart` (and the catalog slugs from
// `mock_products.dart`). A new option in the builder MUST be added here in
// the same task — the same three-places discipline as the push payload
// (builder option set -> this list -> the Deno test's valid sample).
//
// `''` is allowed everywhere a field is nullable: the wizard sends empty
// strings for "not answered yet", and the SQL columns are TEXT NOT NULL with
// an empty-string default.

export const PACK_PRODUCT_SLUGS: readonly string[] = [
  "box-bag-with-pocket-zipper",
  "center-seal-bag",
  "courier-bag",
  "die-cut-bag",
  "flexible-rolls",
  "ice-cream-cone",
  "loop-handle-bag",
  "plastic-and-paper-bags",
  "plastic-t-shirt-bag",
  "slider-zipper-lock-bag",
  "soft-handle-bag",
  "spout-pouch",
  "stand-up-pouch",
  "stand-up-pouch-with-zipper",
  "three-side-bag-with-zipper",
];

export const PACK_LAYERS: readonly string[] = [
  "1",
  "2",
  "3",
  "4",
  "multi",
  "unsure",
];

export const PACK_SHAPES: readonly string[] = [
  "side-gusset",
  "flat-box-bottom",
  "stand-up",
  "flat-drip-coffee",
  "spout",
];

export const PACK_SIZES: readonly string[] = [
  "10g",
  "25g",
  "50g",
  "100g",
  "250g",
  "500g",
  "1kg",
  "2kg",
  "5kg",
  "10kg",
  "20kg",
  "custom",
];

export const PACK_MATERIALS: readonly string[] = [
  "foil-barrier",
  "recyclable-mono",
  "biodegradable",
];

export const PACK_FINISHES: readonly string[] = [
  "gloss",
  "matte",
  "soft-touch-matte",
  "natural-kraft",
  "white-kraft",
  "rice-paper",
  "matte-spot-gloss",
  "metallised",
];

export const PACK_EXTRAS: readonly string[] = [
  "zipper",
  "degassing-valve",
  "tear-notch",
  "hang-hole",
  "laser-scoring",
  "tin-tie",
];

export const PACK_QUANTITIES: readonly string[] = [
  "2500",
  "4500",
  "6500",
  "8500",
  "10000",
  "15000",
  "25000",
  "50000",
  "75000",
  "100000",
  "150000",
  "200000",
  "200000+",
];

/** Empty string (not answered) or a member of `allowed`. */
export function isAllowedOrBlank(value: string, allowed: readonly string[]): boolean {
  return value === "" || allowed.includes(value);
}

/** Ergonomic bundle for the function body + its tests. */
export const PACK_SPEC = {
  products: PACK_PRODUCT_SLUGS,
  layers: PACK_LAYERS,
  shapes: PACK_SHAPES,
  sizes: PACK_SIZES,
  materials: PACK_MATERIALS,
  finishes: PACK_FINISHES,
  extras: PACK_EXTRAS,
  quantities: PACK_QUANTITIES,
} as const;
