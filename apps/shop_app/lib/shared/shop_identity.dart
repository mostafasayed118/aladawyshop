/// The canonical SHOP_IDENTITY gate (S-FIX-6): ONE definition for the whole
/// app  app.dart, the sync banner and every identity widget read the SAME
/// compile-time const. Previously duplicated per-file with "must mirror its
/// defaultValue" comments; one source cannot drift.
const bool shopIdentity = bool.fromEnvironment(
  'SHOP_IDENTITY',
  defaultValue: true,
);
