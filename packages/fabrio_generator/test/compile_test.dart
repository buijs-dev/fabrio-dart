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

import 'dart:io';

import 'package:test/test.dart';

import 'documents.dart';
import 'reference_test.dart' show cases;

/// The contracts whose generated code must compile: the fixture with every kind of model, and the cases of the
/// reference.
const compiled = {'models': 'test/fixtures/models/models.rialto.yaml', ...cases};

/// The generated code of each contract compiles against fabrio_core: in a package of its own that depends on it, the
/// analyzer finds no error, warning or hint in it. In that package, `round_trip.dart` of the fixture sends its models
/// through JSON and back.
void main() {
  test('the generated code compiles against fabrio_core, and its models come back from JSON as they were', () {
    final package = Directory.systemTemp.createTempSync('fabrio_compile');
    addTearDown(() => package.deleteSync(recursive: true));
    // With / and quoted, so that a path of Windows, such as C:\a\fabrio_core, reads as one in YAML.
    final core = Directory('../fabrio_core').absolute.path.replaceAll(r'\', '/');
    Directory('${package.path}/bin').createSync();
    File('${package.path}/pubspec.yaml').writeAsStringSync('''
name: generated
publish_to: none
environment:
  sdk: ^3.11.0
dependencies:
  fabrio_core: {path: '$core'}
''');
    for (final MapEntry(key: name, value: contract) in compiled.entries) {
      final (:files, :problems) = generate(contract);
      expect(problems, isEmpty, reason: name);
      // The models of a case are under lib/<case>/, as the generator writes them under its output directory.
      for (final file in files) {
        File('${package.path}/lib/$name/${file.path}')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(file.content);
      }
    }

    File('test/fixtures/models/check/round_trip.dart').copySync('${package.path}/bin/round_trip.dart');
    final get = Process.runSync('dart', ['pub', 'get', '--offline'], workingDirectory: package.path);
    expect(get.exitCode, 0, reason: '${get.stdout}${get.stderr}');
    final analyze = Process.runSync('dart', ['analyze', '--fatal-infos', '.'], workingDirectory: package.path);
    expect(analyze.exitCode, 0, reason: '${analyze.stdout}${analyze.stderr}');
    final run = Process.runSync('dart', ['run', 'bin/round_trip.dart'], workingDirectory: package.path);
    expect('${run.stdout}${run.stderr}'.trim(), 'ok');
  });
}
