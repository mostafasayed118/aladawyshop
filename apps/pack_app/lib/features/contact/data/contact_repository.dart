import '../../../../shared/domain/contact_models.dart';

/// Result of submitting a contact message.
sealed class ContactResult {
  const ContactResult();
}

class ContactSuccess extends ContactResult {
  final String reference;
  const ContactSuccess(this.reference);
}

class ContactFailure extends ContactResult {
  /// Generic bilingual message (via appErrorMessage) — safe for the UI.
  /// The original cause goes to the log, never here.
  final String? detail;
  const ContactFailure([this.detail]);
}

/// Data source for the contact form. The composition root (injection.dart)
/// picks the implementation: [RemoteContactRepository] by default, this mock
/// via --dart-define=PACK_USE_CONTACT_MOCK=true (tests/demo). Callers never
/// change.
abstract class ContactRepository {
  Future<ContactResult> submitContact(ContactMessage message);
}

/// Demo implementation: simulates the network round-trip and returns a
/// generated reference number (`CT-<year>-<5 digits>`).
class MockContactRepository implements ContactRepository {
  static int _seq = 10000;

  @override
  Future<ContactResult> submitContact(ContactMessage message) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final ref = 'CT-${DateTime.now().year}-${_seq++}';
    return ContactSuccess(ref);
  }
}
