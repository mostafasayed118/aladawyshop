/// QA-2 T-QTY (2026-10-15): ONE pure clamp/step contract shared by every
/// quantity entry path. Valid = `qty >= minQty && (qtyMultiple <= 1 ||
/// qty % qtyMultiple == 0)` — the exact predicate the submit floor guard
/// enforces (quote_service.dart), mirrored here so stepper math can never
/// propose (let alone hold) a quantity that submit would reject.
/// Pure functions: no Flutter, no I/O. The cubit restore/setQty wiring is a
/// separate adjudication (frozen-diagnostic staging conflict, QA-2 report).
library;

/// Stepper jump for a row whose multiple is degenerate (0/1 = unconstrained):
/// the guard ignores such multiples, so the stepper steps by ONE.
int _stepOf(int qtyMultiple) => qtyMultiple > 1 ? qtyMultiple : 1;

/// Rounds [qty] to the nearest VALID quantity. Below the floor rounds UP to
/// it (7→10 on a 10/5 row); between multiples rounds DOWN (12→10, 17→15);
/// exact values pass through (15→15, 20→20). `qtyMultiple <= 1` unconstrains
/// beyond the floor. qty <= 0 never reaches here (setQty's remove contract).
int clampQty(int qty, {required int minQty, required int qtyMultiple}) {
  if (qtyMultiple <= 1) return qty < minQty ? minQty : qty;
  final floored = (qty ~/ qtyMultiple) * qtyMultiple;
  if (floored >= minQty) return floored;
  // Rounding down would cross below the floor — round UP to the smallest
  // valid multiple at/above it.
  return ((minQty + qtyMultiple - 1) ~/ qtyMultiple) * qtyMultiple;
}

/// The minus affordance's gate: allowed only strictly above the floor
/// (disabled AT minQty — the floor itself is a valid landing, never a step).
bool canDecrementQty(int qty, {required int minQty}) => qty > minQty;

/// The plus stepper's landing: one jump up, rounded to the nearest valid
/// value (pass-through for an already-valid [qty], heal-and-land from a
/// stale one). Uncapped by design.
int steppedUpQty(int qty, {required int minQty, required int qtyMultiple}) =>
    clampQty(
      qty + _stepOf(qtyMultiple),
      minQty: minQty,
      qtyMultiple: qtyMultiple,
    );

/// The minus stepper's landing: one jump down, clamped to the floor — never
/// below it, never off-multiple (the button itself is disabled at the floor).
int steppedDownQty(int qty, {required int minQty, required int qtyMultiple}) =>
    clampQty(
      qty - _stepOf(qtyMultiple),
      minQty: minQty,
      qtyMultiple: qtyMultiple,
    );
