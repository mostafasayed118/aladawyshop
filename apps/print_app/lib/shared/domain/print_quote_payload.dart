import 'print_models.dart';

/// PAYLOAD CONTRACT — print-quote, version 1 (PRINT-BACKEND-SEAM).
///
/// Three-places rule (audit 2026-10-04): any change here updates THREE
/// places in ONE task —
///   1. this builder (Dart, snake_case mirror),
///   2. the `print-quote` Edge Function's expected fields (TS twin, Wave C —
///      the NOTE in supabase/functions/print-quote/index.ts cites this v1),
///   3. the golden payload test (apps/print_app/test, TEST session).
/// The `website` honeypot is server-side only — the client must NEVER send
/// it (any submission carrying it is rejected 422).
///
/// Column mapping (print_quotes draft, design §4a): nullable spec fields
/// flatten to '' exactly like pack's payload — the server stores NOT NULL
/// defaults.
class PrintQuotePayload {
  static Map<String, dynamic> of(PrintQuoteSpec s) => {
    'from_product': s.fromProduct,
    'paper': s.paper ?? '',
    'size': s.size ?? '',
    'custom_size': s.customSizeText ?? '',
    'finish': s.finish ?? '',
    'quantity': s.quantity ?? '',
    'first_name': s.firstName,
    'last_name': s.lastName,
    'company': s.company ?? '',
    'email': s.email,
    'phone': s.phone,
    'notes': s.notes,
  };
}
