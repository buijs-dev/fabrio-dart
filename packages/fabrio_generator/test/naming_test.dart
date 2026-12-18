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

import 'package:fabrio_generator/src/naming.dart';
import 'package:test/test.dart';

void main() {
  test('words splits snake, camel and kebab case, and abbreviations', () {
    expect(Naming.words('create_match'), ['create', 'match']);
    expect(Naming.words('createMatch'), ['create', 'match']);
    expect(Naming.words('If-Match'), ['if', 'match']);
    expect(Naming.words('HIGHER_WINS'), ['higher', 'wins']);
    expect(Naming.words('HTTPStatus2Code'), ['http', 'status2', 'code']);
    expect(Naming.words(r'--$'), isEmpty);
  });

  test('pascal and snake', () {
    expect(Naming.pascal('parcel_line'), 'ParcelLine');
    expect(Naming.snake('ParcelLine'), 'parcel_line');
  });

  test('member is camel case, never reserved, never starts with a digit, and never empty', () {
    expect(Naming.member('sent-at'), 'sentAt');
    expect(Naming.member('switch'), r'switch$');
    expect(Naming.member('hashCode'), r'hashCode$');
    expect(Naming.member('2fa'), 'v2fa');
    expect(Naming.member(r'$'), 'value');
  });

  test('enumValue takes the last segment of a URI, and never the name of a member of an enum', () {
    expect(Naming.enumValue('https://errors.example.invalid/not-found/'), 'notFound');
    expect(Naming.enumValue('https://example.invalid'), 'httpsExampleInvalid');
    expect(Naming.enumValue('IN_TRANSIT'), 'inTransit');
    expect(Naming.enumValue('values'), r'values$');
    expect(Naming.enumValue('new'), r'new$');
    // An extensible enum is a class with isKnown; a closed one has no such member.
    expect(Naming.enumValue('isKnown'), 'isKnown');
    expect(Naming.enumValue('is_known', extensible: true), r'isKnown$');
    expect(Naming.enumValue('values', extensible: true), r'values$');
    expect(Naming.enumValue('known', extensible: true), 'known');
  });

  test('stringLiteral: plain, raw when that keeps it readable, escaped when a raw literal cannot hold it', () {
    expect(Naming.stringLiteral('kind'), "'kind'");
    expect(Naming.stringLiteral(r'^\d+$'), r"r'^\d+$'");
    expect(Naming.stringLiteral("it's \$1\\\n\r"), r"'it\'s \$1\\\n\r'");
  });

  test('docLines: one /// line each, blank lines kept inside, none without text', () {
    expect(Naming.docLines(null), isEmpty);
    expect(Naming.docLines('  \n '), isEmpty);
    expect(Naming.docLines(' A parcel. \n\nIts lines.\n'), ['/// A parcel.', '///', '/// Its lines.']);
  });
}
