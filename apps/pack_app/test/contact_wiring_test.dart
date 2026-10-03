import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/features/contact/data/remote_contact_repository.dart';
import 'package:pack_app/injection.dart';

import 'test_supabase_config.dart';

/// PACK-API-DEFAULT: without any dart-define, the composition root wires the
/// LIVE `pack-contact` backend. Tests/demo opt back into the mock with
/// --dart-define=PACK_USE_CONTACT_MOCK=true (compile-time — not assertable
/// here). Registration/construction only — never submit, never network.
/// Config rides the supabaseOverride seam (shop SHOP-PROD 3cdb007 idiom):
/// stock `flutter test` has no defines and resolve() must not be hit.
void main() {
  test('default wiring: initDI registers RemoteContactRepository', () async {
    await initDI(supabaseOverride: testSupabase);
    addTearDown(sl.reset);
    expect(sl<ContactRepository>(), isA<RemoteContactRepository>());
  });
}
