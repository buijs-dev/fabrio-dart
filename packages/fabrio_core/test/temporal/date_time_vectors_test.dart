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

import 'temporal_matchers.dart';
import 'vectors/date_time_vectors.g.dart';

/// The vectors of rialto-spec, `examples/types/date-time-values.json`, copied to `test/temporal/vectors` and written as
/// Dart by `tool/generate_vectors.dart`, so that they run on the VM and in the browser: each valid text is read and
/// written as the vector says, each other text rejected (K2.13, K2.14).
void main() {
  const vectors = dateTimeVectors;

  test('every type has a parser here, and valid and invalid vectors', () {
    expect(vectors.map((vector) => vector.type).toSet(), _parsers.keys.toSet());
    for (final type in _parsers.keys) {
      final valid = vectors.where((vector) => vector.type == type).map((vector) => vector.valid).toSet();
      expect(valid, {true, false}, reason: type);
    }
  });

  for (final vector in vectors) {
    final (:type, :text, :valid, :written, :reason) = vector;
    test('$type $text: $reason', () {
      final (:tryParse, :parse) = _parsers[type]!;
      final value = tryParse(text);
      if (valid) {
        expect(value, isNotNull);
        expect(parse(text), value);
        expect('$value', written);
        expect(tryParse(written!), value, reason: 'the written form reads back as the same value');
        expect('${tryParse(written)}', written, reason: 'and is written again as the same text');
      } else {
        expect(value, isNull);
        expect(() => parse(text), failsWith(text));
      }
    });
  }
}

/// The parsers of the eight types of the vectors, each `tryParse` and `parse`.
final _parsers = <String, ({Object? Function(String text) tryParse, Object Function(String text) parse})>{
  'date': (tryParse: LocalDate.tryParse, parse: LocalDate.parse),
  'localTime': (tryParse: LocalTime.tryParse, parse: LocalTime.parse),
  'localDateTime': (tryParse: LocalDateTime.tryParse, parse: LocalDateTime.parse),
  'instant': (tryParse: Instant.tryParse, parse: Instant.parse),
  'offsetDateTime': (tryParse: OffsetDateTime.tryParse, parse: OffsetDateTime.parse),
  'zonedDateTime': (tryParse: ZonedDateTime.tryParse, parse: ZonedDateTime.parse),
  'duration': (tryParse: IsoDuration.tryParse, parse: IsoDuration.parse),
  'period': (tryParse: Period.tryParse, parse: Period.parse),
};
