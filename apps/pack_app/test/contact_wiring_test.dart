import 'package:flutter_test/flutter_test.dart';
import 'package:pack_app/features/contact/data/contact_repository.dart';
import 'package:pack_app/features/contact/data/remote_contact_repository.dart';
import 'package:pack_app/injection.dart';

/// PACK-API-DEFAULT: without any dart-define, the composition root wires the
/// LIVE `pack-contact` backend. Tests/demo opt back into the mock with
/// --dart-define=PACK_USE_CONTACT_MOCK=true (compile-time — not assertable
/// here). Registration/construction only — never submit, never network.
void main() {
  test('default wiring: initDI registers RemoteContactRepository', () async {
    await initDI();
    addTearDown(sl.reset);
    expect(sl<ContactRepository>(), isA<RemoteContactRepository>());
  });
}
