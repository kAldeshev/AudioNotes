import 'ru.dart';

/// Languages of the interface.
enum AppLocale {
  en,
  ru;

  /// The interface language for a device language code.
  static AppLocale fromCode(String? code) => code == 'ru' ? ru : en;
}

/// The language the interface is shown in. Set by the app when the language
/// setting changes; the whole app is rebuilt then.
abstract final class L10n {
  static AppLocale current = AppLocale.en;

  static bool get isRussian => current == AppLocale.ru;
}

/// [en] in the current language. The English text is the key; a missing
/// translation shows the English text. `{name}` takes a value from [args].
String tr(String en, [Map<String, Object?> args = const {}]) {
  var text = L10n.isRussian ? (ruStrings[en] ?? en) : en;
  for (final e in args.entries) {
    text = text.replaceAll('{${e.key}}', '${e.value}');
  }
  return text;
}

/// A count with its word: "1 task", "3 tasks"; in Russian "1 задача",
/// "3 задачи", "5 задач".
String trCount(
  int n, {
  required String one,
  required String other,
  required String ruOne,
  required String ruFew,
  required String ruMany,
}) {
  if (!L10n.isRussian) return '$n ${n == 1 ? one : other}';
  final mod10 = n % 10;
  final mod100 = n % 100;
  final word = mod10 == 1 && mod100 != 11
      ? ruOne
      : mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)
          ? ruFew
          : ruMany;
  return '$n $word';
}
