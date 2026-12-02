import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/helpers/cache_helper.dart';

// true = modo oscuro. Se guarda en el celular para recordarlo al abrir la app
class DarkModeNotifier extends StateNotifier<bool> {
  static const _savedKey = 'dark_mode';

  DarkModeNotifier() : super(false) {
    _loadSavedValue();
  }

  Future<void> _loadSavedValue() async {
    final preferences = await SharedPreferences.getInstance();
    state = preferences.getBool(_savedKey) ?? false;
  }

  Future<void> setDarkMode(bool isDarkMode) async {
    state = isDarkMode;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_savedKey, isDarkMode);
  }
}

final darkModeProvider = StateNotifierProvider<DarkModeNotifier, bool>(
  (ref) => DarkModeNotifier(),
);

final cacheSizeProvider = FutureProvider.autoDispose<int>(
  (ref) => CacheHelper.getCacheSizeBytes(),
);
