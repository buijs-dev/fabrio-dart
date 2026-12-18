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

import 'package:fabrio_generator/src/render/formatter_paths.dart';
import 'package:test/test.dart';

void main() {
  test('the dart of the running SDK, on every platform; else the one on the PATH', () {
    expect(sdkDart('/usr/lib/dart/bin/dart'), '/usr/lib/dart/bin/dart');
    expect(sdkDart(r'C:\tools\dart-sdk\bin\dart.exe'), r'C:\tools\dart-sdk\bin\dart.exe');
    expect(sdkDart('C:/tools/dart-sdk/bin/dart.exe'), 'C:/tools/dart-sdk/bin/dart.exe');
    expect(sdkDart('/opt/app/bin/fabrio'), 'dart');
    expect(sdkDart(r'C:\app\fabrio.exe'), 'dart');
    expect(sdkDart('/opt/app/bin/dartish'), 'dart');
  });

  group('an error of dart format names the generated file', () {
    const paths = ['a.g.dart', 'models/b.g.dart'];

    test('with / on Linux and macOS, also when it spells the directory otherwise', () {
      expect(
        namedAfterGenerated('/tmp/fabrio_formatX1/1.dart:1:7: Expected an identifier.', '/tmp/fabrio_formatX1', paths),
        'models/b.g.dart:1:7: Expected an identifier.',
      );
      expect(
        namedAfterGenerated(
          'Could not format because the source could not be parsed:\n\nline 1 of /private/var/f/fabrio_formatX1/0.dart',
          '/var/f/fabrio_formatX1',
          paths,
        ),
        'Could not format because the source could not be parsed:\n\nline 1 of a.g.dart',
      );
    });

    test(r'with \ on Windows, also with a short name of the directory', () {
      expect(
        namedAfterGenerated(
          r'C:\Users\RUNNER~1\AppData\Local\Temp\fabrio_formatX1\1.dart:1:7: Expected an identifier.',
          r'C:\Users\runneradmin\AppData\Local\Temp\fabrio_formatX1',
          paths,
        ),
        'models/b.g.dart:1:7: Expected an identifier.',
      );
    });

    test('and leaves another path, or another directory, as it is', () {
      const message = '/tmp/other/1.dart and /tmp/fabrio_formatX12/0.dart';
      expect(namedAfterGenerated(message, '/tmp/fabrio_formatX1', paths), message);
      expect(namedAfterGenerated('x', '/tmp/fabrio_formatX1/', paths), 'x');
    });
  });
}
