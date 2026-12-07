import 'package:flutter_test/flutter_test.dart';
import 'package:trato/core/phone.dart';

void main() {
  group('telefon doğrulama (uluslararası)', () {
    test('geçerli biçimler normalleşir', () {
      expect(checkPhone('+58 414 123 4567').normalized, '+584141234567');
      expect(checkPhone('+90 (532) 123-45-67').normalized, '+905321234567');
      expect(checkPhone('0058 414 1234567').normalized, '+584141234567');
      expect(checkPhone('+1.305.555.0100').normalized, '+13055550100');
      expect(checkPhone('  +584121234567  ').ok, isTrue);
    });
    test('boş geçerlidir (isteğe bağlı alan)', () {
      expect(checkPhone('').isEmpty, isTrue);
      expect(checkPhone('   ').isEmpty, isTrue);
      expect(checkPhone(null).isEmpty, isTrue);
    });
    test('ulusal biçim ve ülke kodsuz reddedilir', () {
      expect(checkPhone('0414 123 4567').problem, PhoneProblem.notInternational);
      expect(checkPhone('4141234567').problem, PhoneProblem.notInternational);
      expect(checkPhone('+0123456789').problem, PhoneProblem.notInternational);
      expect(checkPhone('+').problem, PhoneProblem.notInternational);
    });
    test('+ yalnız başta', () {
      expect(checkPhone('+58+4141234567').problem, PhoneProblem.notInternational);
    });
    test('geçersiz karakter', () {
      expect(checkPhone('+58 414 abc 4567').problem, PhoneProblem.badCharacters);
      expect(checkPhone('+58 414 123 4567 ext 2').problem, PhoneProblem.badCharacters);
    });
    test('uzunluk sınırları (E.164: 8–15 hane)', () {
      expect(checkPhone('+1234567').problem, PhoneProblem.tooShort);
      expect(checkPhone('+12345678').ok, isTrue);
      expect(checkPhone('+123456789012345').ok, isTrue);
      expect(checkPhone('+1234567890123456').problem, PhoneProblem.tooLong);
    });
  });
}
