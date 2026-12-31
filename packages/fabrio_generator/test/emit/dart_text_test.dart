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
import 'package:fabrio_generator/src/emit/dart_text.dart';

void main() {
  test('stringLiteral: plain, raw when that keeps it readable, escaped when a raw literal cannot hold it', () {
    expect(DartText.stringLiteral('kind'), "'kind'");
    expect(DartText.stringLiteral(r'^\d+$'), r"r'^\d+$'");
    expect(DartText.stringLiteral("it's \$1\\\n\r"), r"'it\'s \$1\\\n\r'");
  });

  test('docLines: one /// line each, blank lines kept inside, none without text', () {
    expect(DartText.docLines(null), isEmpty);
    expect(DartText.docLines('  \n '), isEmpty);
    expect(DartText.docLines(' A parcel. \n\nIts lines.\n'), ['/// A parcel.', '///', '/// Its lines.']);
  });
}
