/// Uluslararası telefon numarası doğrulaması (E.164 biçimi).
///
/// Kabul: `+58 414 123 4567`, `+90 (532) 123-45-67`, `0058 414 1234567`.
/// Boşluk, tire, nokta ve parantez atılır; `00` öneki `+` sayılır. Ulusal
/// biçim (`0414…`) ülke kodu bilinmediği için reddedilir. Boş girdi geçerlidir
/// (alan isteğe bağlı): [PhoneCheck.empty].
enum PhoneProblem { notInternational, badCharacters, tooShort, tooLong }

class PhoneCheck {
  const PhoneCheck._(this.normalized, this.problem);

  /// `+584141234567`; boşsa null.
  final String? normalized;
  final PhoneProblem? problem;

  bool get ok => problem == null;
  bool get isEmpty => ok && normalized == null;

  static const empty = PhoneCheck._(null, null);
}

PhoneCheck checkPhone(String? input) {
  var s = (input ?? '').trim();
  if (s.isEmpty) return PhoneCheck.empty;
  if (!RegExp(r'^[+\d\s().\-]+$').hasMatch(s)) return const PhoneCheck._(null, PhoneProblem.badCharacters);
  s = s.replaceAll(RegExp(r'[\s().\-]'), '');
  if (s.startsWith('00')) s = '+${s.substring(2)}';
  if (!s.startsWith('+') || s.indexOf('+', 1) != -1) {
    return const PhoneCheck._(null, PhoneProblem.notInternational);
  }
  final digits = s.substring(1);
  if (digits.isEmpty || digits.startsWith('0')) return const PhoneCheck._(null, PhoneProblem.notInternational);
  if (digits.length < 8) return const PhoneCheck._(null, PhoneProblem.tooShort);
  if (digits.length > 15) return const PhoneCheck._(null, PhoneProblem.tooLong);
  return PhoneCheck._(s, null);
}
