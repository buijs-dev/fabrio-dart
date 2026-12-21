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

import 'package:rialto_generator/rialto_generator.dart';
import 'package:test/test.dart';
import 'package:fabrio_generator/src/emit/generated_file.dart';
import 'package:fabrio_generator/src/pipeline/generator.dart';
import 'package:fabrio_generator/src/pipeline/problem.dart';

import '../documents.dart';

void main() {
  test('generates the formatted files of a contract, each with the header of generated code', () {
    final (:files, :problems) = generate('test/fixtures/models/models.rialto.yaml');
    expect(problems, isEmpty);
    expect(files, isNotEmpty);
    for (final file in files) {
      expect(file.content, startsWith(generatedHeader), reason: file.path);
    }
  });

  test('generates nothing when the frontend reports an error', () {
    final contract = document('models.rialto.yaml', text: '$contractHead\nmappings: []\n');
    final sources = Sources({});
    final problems = Problems(contract, sources);
    final files = FabrioGenerator(contract: Contract(contract.root), sources: sources, problems: problems).generate();
    expect(files, isEmpty);
    expect(problems.all.single.message, 'the OpenAPI source "api" could not be read');
  });
}
