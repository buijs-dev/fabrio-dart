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

@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:fabrio_core/fabrio_core.dart';
import 'package:test/test.dart';

/// The vectors of rialto-spec, `examples/types/date-time-values.json`, copied to `test/temporal/vectors`: each valid
/// text is read and written as the vector says, each other text rejected (K2.13, K2.14).
void main() {
  final document =
      jsonDecode(File('test/temporal/vectors/date-time-values.json').readAsStringSync()) as Map<String, Object?>;
  final vectors = (document['vectors']! as List<Object?>).cast<Map<String, Object?>>();
  final parsers = <String, Object? Function(String text)>{
    'time': LocalTime.tryParse,
    'localDateTime': LocalDateTime.tryParse,
    'instant': Instant.tryParse,
    'offsetDateTime': OffsetDateTime.tryParse,
    'zonedDateTime': ZonedDateTime.tryParse,
    'duration': IsoDuration.tryParse,
    'period': Period.tryParse,
  };

  test('every vector has a type that is read here', () {
    expect(vectors.map((vector) => vector['type']).toSet().difference(parsers.keys.toSet()), isEmpty);
  });

  for (final vector in vectors) {
    final type = vector['type']! as String;
    final text = vector['text']! as String;
    test('$type $text: ${vector['reason']}', () {
      final value = parsers[type]!(text);
      if (vector['valid'] == true) {
        expect(value, isNotNull);
        expect('$value', vector['written']);
        expect(parsers[type]!('$value'), value, reason: 'the written form reads back as the same value');
      } else {
        expect(value, isNull);
      }
    });
  }
}
