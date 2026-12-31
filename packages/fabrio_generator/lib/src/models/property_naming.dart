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

import '../emit/dart_naming.dart';

/// How a property of an OpenAPI schema gets its name in Dart, the option `<source>.propertyNaming`.
enum PropertyNaming {
  /// Camel case, such as `firstName` for `first-name`: the default.
  camelCase('camelCase'),

  /// Snake case, such as `first_name` for `first-name` and `firstName`.
  snakeCase('snake_case'),

  /// The name as the schema has it.
  original('original');

  /// The value of the option.
  final String option;

  const PropertyNaming(this.option);
}

/// The Dart names of the properties of one source: by its [naming], but for those that [mappings] names.
final class PropertyNames {
  /// The names of the characters that separate no words, as OpenAPI Generator writes them: they keep `$type` and
  /// `type` apart.
  static const _characters = {
    r'$': 'Dollar',
    '€': 'Euro',
    '^': 'Caret',
    '=': 'Equal',
    '*': 'Star',
    '&': 'Ampersand',
    '%': 'Percent',
    '#': 'Hash',
    '@': 'At',
    '!': 'Exclamation',
    '+': 'Plus',
    ';': 'Semicolon',
    '>': 'GreaterThan',
    '<': 'LessThan',
    '?': 'QuestionMark',
    ',': 'Comma',
    "'": 'Quote',
    '"': 'DoubleQuote',
    '{': 'LeftCurlyBracket',
    '}': 'RightCurlyBracket',
    '~': 'Tilde',
    '`': 'Backtick',
  };

  final PropertyNaming naming;

  /// The Dart name of each property that [naming] does not decide, by its name in the schemas.
  final Map<String, String> mappings;

  const PropertyNames({
    this.naming = PropertyNaming.camelCase,
    this.mappings = const {},
  });

  /// The name of the field of the property [wire], or null when it gives no name in Dart.
  String? field(String wire) => switch (mappings[wire]) {
    final name? => DartNaming.kept(name),
    null => switch (naming) {
      PropertyNaming.camelCase => DartNaming.member(_spelled(wire)),
      PropertyNaming.snakeCase => DartNaming.snakeMember(_spelled(wire)),
      PropertyNaming.original => DartNaming.kept(wire),
    },
  };

  /// What the property [wire] adds to the name of a model it declares inline, in Pascal case with every [naming].
  String typePart(String wire) => DartNaming.pascal(_spelled(mappings[wire] ?? wire));

  static String _spelled(String wire) => [
    for (final character in wire.split(''))
      if (_characters[character] case final name?) ' $name ' else character,
  ].join();
}
