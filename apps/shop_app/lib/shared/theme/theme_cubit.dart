import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SHOP-D1: the theme mode persists per device — the same fail-closed
/// contract as the locale store (any storage failure falls back to
/// ThemeMode.system, never throws).
abstract class ThemeModeStore {
  Future<String?> read();
  Future<void> write(String mode);
}

class SharedPrefsThemeModeStore implements ThemeModeStore {
  const SharedPrefsThemeModeStore();

  static const _key = 'adawy_themeMode';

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
  Future<void> write(String mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode);
    } on Exception {
      // Fail-closed: the next session starts on the system mode.
    }
  }
}

/// SHOP-D1: drives MaterialApp's `themeMode` — the LocaleCubit pattern
/// (seed() on create, persist on change): system (fail-closed default) /
/// light / dark. A flip rebuilds every screen through the resolved
/// ThemeData; the identity's dark face is ShopTheme.buildDark.
class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit({this.store}) : super(ThemeMode.system);

  final ThemeModeStore? store;

  /// Unknown stored values fail closed to [ThemeMode.system].
  static ThemeMode parse(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Boot seed: the persisted choice (fire-and-forget — the shell paints
  /// in the system mode first, same one-frame policy as the locale seed).
  /// The initial system state needs no emit, only a stored override does.
  void seed() {
    unawaited(
      store?.read().then((mode) {
        final next = parse(mode);
        if (next != ThemeMode.system && !isClosed) emit(next);
      }),
    );
  }

  void set(ThemeMode mode) {
    emit(mode);
    unawaited(store?.write(mode.name));
  }
}
