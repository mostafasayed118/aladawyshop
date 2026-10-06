import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/shared/utils/share_product.dart';

/// R1: richer share text — name + price + availability + the adawy:// link
/// (KEEP ruling). The share_plus platform channel is mocked so the exact
/// composed text is assertable without a platform share sheet.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  final captured = <MethodCall>[];

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          captured.add(call);
          return 'dev.fluttercommunity.plus/share/dismiss';
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    captured.clear();
  });

  test(
    'shop item: name + price + availability + deep link, in order',
    () async {
      await shareProduct(
        'supplies',
        'seromicron-750',
        'Seromicron 750ml',
        price: '45 EGP',
        availability: 'Available at aladawygroup.com',
      );
      expect(captured, hasLength(1));
      final text = captured.single.arguments['text'] as String;
      expect(
        text,
        'Seromicron 750ml\n'
        '45 EGP\n'
        'Available at aladawygroup.com\n'
        'adawy://app/product/supplies/seromicron-750',
      );
    },
  );

  test('pack format (no price): price line omitted, link stays', () async {
    await shareProduct(
      'pack',
      'roll-70',
      'شريط بوب ٧٠ سم',
      availability: 'متوفر في aladawygroup.com',
    );
    final text = captured.single.arguments['text'] as String;
    expect(text.split('\n'), hasLength(3));
    expect(text, contains('متوفر في aladawygroup.com'));
    expect(text, endsWith('adawy://app/product/pack/roll-70'));
  });

  test('bare call (both lines omitted) keeps the adawy:// link', () async {
    await shareProduct('supplies', 'x-code', 'Item');
    final text = captured.single.arguments['text'] as String;
    expect(text, 'Item\nadawy://app/product/supplies/x-code');
  });
}
