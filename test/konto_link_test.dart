import 'package:flutter_test/flutter_test.dart';
import 'package:heftpilot/utilities/verbinden.dart';

String? weiter(String link) => kontoWeiterAusLink(Uri.parse(link));

void main() {
  test('a page of the account from a mail link', () {
    expect(weiter('heftpilot://konto?weiter=entwuerfe/abc-1'),
        'entwuerfe/abc-1');
    expect(weiter('heftpilot://konto?weiter=entwuerfe%2Fabc%201'),
        'entwuerfe/abc 1');
  });

  test('only a page on the account itself', () {
    expect(weiter('heftpilot://konto'), isNull);
    expect(weiter('heftpilot://konto?weiter='), isNull);
    expect(weiter('heftpilot://konto?weiter=/entwuerfe/1'), isNull);
    expect(weiter('heftpilot://konto?weiter=https://boese.example/x'), isNull);
    expect(weiter('heftpilot://konto?weiter=//boese.example/x'), isNull);
    expect(weiter('heftpilot://konto?weiter=../x'), isNull);
    expect(weiter('heftpilot://konto?weiter=a/../../x'), isNull);
    expect(weiter('heftpilot://konto?weiter=a%5Cb'), isNull);
    expect(weiter('heftpilot://konto?weiter=${'a' * 301}'), isNull);
  });

  test('other links are not a page of the account', () {
    expect(weiter('https://www.heftpilot.de/konto?weiter=entwuerfe/1'), isNull);
    expect(weiter('heftpilot://verbinden?weiter=entwuerfe/1'), isNull);
  });
}
