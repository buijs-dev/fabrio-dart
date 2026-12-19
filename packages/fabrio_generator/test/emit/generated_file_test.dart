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
import 'package:fabrio_generator/src/emit/generated_file.dart';

void main() {
  test('formats each file at the page width of the generated code, and keeps their paths', () {
    final files = GeneratedFormatter().formatAll([
      const GeneratedFile('a.g.dart', 'final  a=1;'),
      GeneratedFile('b/b.g.dart', 'final b = [${'1,' * 30}];'),
    ]);
    expect(files.map((file) => file.path), ['a.g.dart', 'b/b.g.dart']);
    // A trailing comma is not kept, and a line of up to 120 characters stays one line.
    expect(files.map((file) => file.content), ['final a = 1;\n', 'final b = [${List.filled(30, 1).join(', ')}];\n']);
  });

  test('a file that does not parse fails, named by its own path', () {
    expect(
      () => GeneratedFormatter().formatAll([
        const GeneratedFile('fine.g.dart', 'final a = 1;'),
        const GeneratedFile('models/broken.g.dart', 'final = ;'),
      ]),
      throwsA(
        isA<GeneratedCodeException>().having(
          (e) => '$e',
          'description',
          allOf(startsWith('GeneratedCodeException: '), contains('models/broken.g.dart'), isNot(contains('1.dart'))),
        ),
      ),
    );
  });

  test('runs the dart command it is given', () {
    expect(
      () => GeneratedFormatter(dart: 'no-such-dart-command').formatAll(const [GeneratedFile('a.dart', '')]),
      throwsA(isA<Exception>()),
    );
  });

  test('runs nothing for no files', () {
    expect(GeneratedFormatter(dart: 'no-such-dart-command').formatAll(const []), isEmpty);
  });
}
