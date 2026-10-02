import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/auth/data/chat_auth_boundary.dart';
import 'package:group_app/features/chat/presentation/pages/chat_page.dart';

void main() {
  group('chatAvatarInitial (G4c cleanup policy)', () {
    test('display name first character, uppercased', () {
      expect(
        chatAvatarInitial(
          const ChatIdentity(
            userId: 'u1',
            email: 'ahmed@nile.com',
            displayName: 'أحمد',
          ),
        ),
        'أ',
      );
      expect(
        chatAvatarInitial(
          const ChatIdentity(
            userId: 'u2',
            email: 's@delta.com',
            displayName: 'sara',
          ),
        ),
        'S',
      );
    });

    test('empty display name falls back to the email initial', () {
      expect(
        chatAvatarInitial(
          const ChatIdentity(
            userId: 'u3',
            email: 'mona@nile.com',
            displayName: '',
          ),
        ),
        'M',
      );
    });

    test('empty everything keeps the legacy "?" glyph (never crashes)', () {
      expect(
        chatAvatarInitial(
          const ChatIdentity(userId: 'u4', email: '', displayName: ''),
        ),
        '?',
      );
    });
  });
}
