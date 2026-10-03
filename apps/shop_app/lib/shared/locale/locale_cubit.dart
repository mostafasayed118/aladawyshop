import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// CATALOG-UX round 4: the language choice persists per device — same
/// fail-closed contract as the sort/tier stores (any storage failure falls
/// back to the Arabic default, never throws).
abstract class LocaleStore {
  Future<String?> read();
  Future<void> write(String languageCode);
}

class SharedPrefsLocaleStore implements LocaleStore {
  const SharedPrefsLocaleStore();

  static const _key = 'adawy_locale';

  @override
  Future<String?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    } on Exception {
      return null;
    }
  }

  @override
  Future<void> write(String languageCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, languageCode);
    } on Exception {
      // Fail-closed: the next session starts in Arabic.
    }
  }
}

/// CATALOG-UX round 4: drives MaterialApp's `locale` — [context.str] reads
/// `Localizations.localeOf`, so a flip rebuilds every screen (and flips RTL).
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit({this.store}) : super(const Locale('ar'));

  final LocaleStore? store;

  /// Boot seed: the persisted choice (fire-and-forget — the shell paints in
  /// Arabic first, same one-frame policy as the sort/tier seeds).
  void seed() {
    unawaited(
      store?.read().then((code) {
        if (code == 'en' && !isClosed) emit(const Locale('en'));
      }),
    );
  }

  void toggle() {
    final next = state.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');
    emit(next);
    unawaited(store?.write(next.languageCode));
  }
}
