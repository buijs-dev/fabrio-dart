// Copyright (c) 2021 - 2026 Buijs Software
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with
// the License. You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
// an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

import 'json_matchers.dart';

void main() {
  group('Email', () {
    test('trims surrounding whitespace and preserves case, tags and subdomains', () {
      const address = 'Ada.Lovelace+work@Mail.Example.org';
      expect(Email.parse(' \t$address\r\n').value, address);
      expect(Email.tryParse(' $address '), const Email.trusted(address));
    });

    test('only checks the basic shape of the address', () {
      for (final address in ['a@b.c', 'a@b.nl', 'josé@éxample.org', 'a..b@example.org']) {
        expect(Email.parse(address).value, address);
      }
    });

    test('rejects missing parts, extra @ signs and internal whitespace', () {
      for (final text in [
        '',
        ' \t\n',
        'a.b',
        '@b.nl',
        'a@',
        'a@b',
        'a.b@c',
        'a@.nl',
        'a@b.',
        'a@.b.nl',
        'a@b.nl.',
        'a@b..nl',
        'a@...',
        'a@@b.nl',
        'a@b@c.nl',
        'a@b.nl@c',
        'a b@c.nl',
        'a@b c.nl',
        'a@b.n l',
        'a\t@b.nl',
        'a@b.\nnl',
        'a\u00a0@b.nl',
        'a\x00@b.nl',
        'a@b.\x7fnl',
        ' a@b ',
      ]) {
        expect(Email.tryParse(text), isNull, reason: text);
        expect(
          () => Email.parse(text),
          throwsA(isA<FormatException>().having((e) => e.source, 'source', text)),
          reason: text,
        );
      }
    });

    test('trusted keeps the input verbatim without validation', () {
      const email = Email.trusted(' invalid ');
      expect(email.value, ' invalid ');
    });

    test('rejects a long dotted domain without catastrophic backtracking', () {
      final invalid = 'a@${'b.' * 5000} x';
      expect(Email.tryParse(invalid), isNull);
    });
  });

  test('Json.emailValue trims the address and reports malformed or non-string values', () {
    expect(Json.emailValue(' a@b.nl '), const Email.trusted('a@b.nl'));
    for (final value in ['a@b', '', null, 1, true, <Object?>[], <String, Object?>{}]) {
      expect(() => Json.emailValue(value), failsAt(r'$', 'email'), reason: '$value');
    }
    expect(() => Json.nested({'contact': 'a@b'}, 'contact', Json.emailValue), failsAt('contact', 'email'));
  });

  test('UiFieldFormat.email and form fields allow whitespace around the address', () {
    const rules = UiFieldValidation(format: UiFieldFormat.email);
    expect(UiFieldFormat.email.matches('a@b.nl'), isTrue);
    expect(UiFieldFormat.email.matches(' a@b.nl '), isTrue);
    expect(UiFieldFormat.email.matches('a@b'), isFalse);
    expect(rules.check(' a@b.nl '), isNull);
    expect(rules.check('a b@c.nl'), const UiFieldError.format(UiFieldFormat.email));
    expect(rules.check('   '), const UiFieldError.format(UiFieldFormat.email));
  });

  test('an empty address fails the format check but may be omitted in an optional field', () {
    const rules = UiFieldValidation(minLength: 3, format: UiFieldFormat.email);
    expect(UiFieldFormat.email.matches(''), isFalse);
    expect(rules.check(null), isNull);
    expect(rules.check(''), isNull);
  });
}
