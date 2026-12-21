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

const reference = 'test/reference';

/// The cases of the reference: each contract, and the directory of its expected output.
const cases = {
  'shipment': '$reference/inputs/shipment/shipment.rialto.yaml',
  'client': '$reference/inputs/contracts/valid/client.yaml',
};

/// The safety net: per case, the generator generates the contract, and every file it produces is the file of the
/// reference, byte for byte, or one that `ratchet.yaml` says differs on purpose. A file the reference does not have
/// fails. The files of the reference that the generator does not produce yet are its coverage; per case it may not
/// drop below `ratchet.yaml`, which each slice raises.
void main() {
  final ratchet = document('$reference/ratchet.yaml').root;
  final report = <String>[];

  test('every case has a ratchet, and every ratchet a case', () {
    expect(ratchet.keys, unorderedEquals(cases.keys));
  });

  for (final MapEntry(key: name, value: contract) in cases.entries) {
    test('$name: the generator produces the reference output byte for byte', () {
      final (:files, :problems) = generate(contract);
      expect(problems, isEmpty);
      final case_ = ratchet.object(name);
      final differs = case_.object('differs');
      final expected = '$reference/expected/$name';
      final unexpected = <String>[];
      final different = <String>[];
      final alike = <String>[];
      var produced = 0;
      for (final file in files) {
        final reference = File('$expected/${file.path}');
        if (!reference.existsSync()) {
          unexpected.add(file.path);
        } else if (reference.readAsStringSync() == file.content) {
          produced++;
          if (differs.containsKey(file.path)) {
            alike.add(file.path);
          }
        } else if (!differs.containsKey(file.path)) {
          different.add(file.path);
        }
      }

      final total = Directory(expected).listSync(recursive: true).whereType<File>().length;
      report.add('$name: $produced of $total reference files produced byte for byte');
      expect(unexpected, isEmpty, reason: 'files the reference does not have');
      expect(different, isEmpty, reason: 'files that differ from the reference');
      expect(alike, isEmpty, reason: 'files under differs in ratchet.yaml that no longer differ');
      expect(
        differs.keys.where((path) => files.every((file) => file.path != path)),
        isEmpty,
        reason: 'files under differs in ratchet.yaml that the generator does not produce',
      );
      expect(produced, greaterThanOrEqualTo(case_['produced'] as int), reason: 'produced in ratchet.yaml');
    });
  }

  tearDownAll(() => report.forEach(print));
}
