import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'strings_data.dart';
import '../storage/app_preferences.dart';

class AppStrings {
  final String languageCode;
  const AppStrings(this.languageCode);

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return AppStrings(code);
  }

  String get(String key) {
    if (languageCode == 'am') {
      final amVal = kAmStrings[key];
      if (amVal != null && amVal.isNotEmpty) return amVal;
    }
    return kEnStrings[key] ?? key;
  }

  String operator [](String key) => get(key);
}

class LocaleProvider extends ChangeNotifier {
  Locale _locale = const Locale('en');

  Locale get locale => _locale;
  String get languageCode => _locale.languageCode;
  bool get isAmharic => _locale.languageCode == 'am';

  Future<void> loadSavedLocale() async {
    final code = AppPreferences.instance.preferredLanguageCode;
    if (code == 'am') {
      _locale = const Locale('am');
    } else {
      _locale = const Locale('en');
    }
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    final normalized = code == 'am' ? 'am' : 'en';
    _locale = Locale(normalized);
    await AppPreferences.instance.setPreferredLanguageCode(normalized);
    notifyListeners();
  }

  /// Mirrors Fragment_Choose_Language check against platform preferred locales.
  bool isAmharicInSystemLocales() {
    final locales = PlatformDispatcher.instance.locales;
    for (final l in locales) {
      if (l.languageCode.toLowerCase() == 'am') {
        return true;
      }
    }
    return false;
  }
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'am'].contains(locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) async => AppStrings(locale.languageCode);

  @override
  bool shouldReload(AppStringsDelegate old) => false;
}
