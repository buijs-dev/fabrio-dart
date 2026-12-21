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

import 'package:test/test.dart';
import 'package:fabrio_generator/src/emit/dart_naming.dart';

void main() {
  test('words splits snake, camel and kebab case, and abbreviations', () {
    expect(DartNaming.words('create_match'), ['create', 'match']);
    expect(DartNaming.words('createMatch'), ['create', 'match']);
    expect(DartNaming.words('If-Match'), ['if', 'match']);
    expect(DartNaming.words('HIGHER_WINS'), ['higher', 'wins']);
    expect(DartNaming.words('HTTPStatus2Code'), ['http', 'status2', 'code']);
    expect(DartNaming.words(r'--$'), isEmpty);
  });

  test('pascal and snake', () {
    expect(DartNaming.pascal('parcel_line'), 'ParcelLine');
    expect(DartNaming.snake('ParcelLine'), 'parcel_line');
  });

  test('typeName is pascal, never starts with a digit, and is empty without letters or digits', () {
    expect(DartNaming.typeName('parcel_line'), 'ParcelLine');
    expect(DartNaming.typeName('2faToken'), 'V2faToken');
    expect(DartNaming.typeName('---'), '');
  });

  test('member is camel case, never reserved, never starts with a digit, and never empty', () {
    expect(DartNaming.member('sent-at'), 'sentAt');
    expect(DartNaming.member('switch'), r'switch$');
    expect(DartNaming.member('hashCode'), r'hashCode$');
    expect(DartNaming.member('2fa'), 'v2fa');
    expect(DartNaming.member(r'$'), 'value');
  });

  test('enumValue takes the last segment of a URI, and never the name of a member of an enum', () {
    expect(DartNaming.enumValue('https://errors.example.invalid/not-found/'), 'notFound');
    expect(DartNaming.enumValue('https://example.invalid'), 'httpsExampleInvalid');
    expect(DartNaming.enumValue('IN_TRANSIT'), 'inTransit');
    expect(DartNaming.enumValue('values'), r'values$');
    expect(DartNaming.enumValue('new'), r'new$');
    // An extensible enum is a class with isKnown; a closed one has no such member.
    expect(DartNaming.enumValue('isKnown'), 'isKnown');
    expect(DartNaming.enumValue('is_known', extensible: true), r'isKnown$');
    expect(DartNaming.enumValue('values', extensible: true), r'values$');
    expect(DartNaming.enumValue('known', extensible: true), 'known');
  });

  test('stringLiteral: plain, raw when that keeps it readable, escaped when a raw literal cannot hold it', () {
    expect(DartNaming.stringLiteral('kind'), "'kind'");
    expect(DartNaming.stringLiteral(r'^\d+$'), r"r'^\d+$'");
    expect(DartNaming.stringLiteral("it's \$1\\\n\r"), r"'it\'s \$1\\\n\r'");
  });

  test('docLines: one /// line each, blank lines kept inside, none without text', () {
    expect(DartNaming.docLines(null), isEmpty);
    expect(DartNaming.docLines('  \n '), isEmpty);
    expect(DartNaming.docLines(' A parcel. \n\nIts lines.\n'), ['/// A parcel.', '///', '/// Its lines.']);
  });
}
