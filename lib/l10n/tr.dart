/// Words on screen are written in English in the code and looked up here.
library;

/// The language in use: `en` or `ta`.
String language = 'en';

/// Filled by `tamil.dart`.
Map<String, String> translations = const {};

String tr(String english) =>
    language == 'en' ? english : translations[english] ?? english;

/// [tr] with `{name}` places filled from [args].
String trf(String english, Map<String, Object> args) {
  var out = tr(english);
  for (final MapEntry(:key, :value) in args.entries) {
    out = out.replaceAll('{$key}', '$value');
  }
  return out;
}
