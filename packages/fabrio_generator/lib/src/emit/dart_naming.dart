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

/// Turns the names of a contract and its OpenAPI documents into Dart identifiers.
abstract final class DartNaming {
  /// The reserved words of Dart, never an identifier, the members that every generated model already has, and
  /// `identical`, which its `==` calls: a field of that name would hide it.
  static const _reserved = {
    'assert',
    'await',
    'break',
    'case',
    'catch',
    'class',
    'const',
    'continue',
    'default',
    'do',
    'else',
    'enum',
    'extends',
    'false',
    'final',
    'finally',
    'for',
    'if',
    'in',
    'is',
    'new',
    'null',
    'rethrow',
    'return',
    'super',
    'switch',
    'this',
    'throw',
    'true',
    'try',
    'var',
    'void',
    'while',
    'with',
    'yield',
    'hashCode',
    'runtimeType',
    'toString',
    'noSuchMethod',
    'encode',
    'decode',
    'identical',
  };

  /// A public name in Dart.
  static final _public = RegExp(r'^[A-Za-z$][A-Za-z0-9_$]*$');

  /// Splits `create_match`, `createMatch`, `If-Match` and `HIGHER_WINS` into lower-case words.
  static List<String> words(String input) {
    final spaced = input
        .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .replaceAllMapped(RegExp('([A-Z]+)([A-Z][a-z])'), (m) => '${m[1]} ${m[2]}');
    return [
      for (final word in spaced.split(RegExp('[^A-Za-z0-9]+')))
        if (word.isNotEmpty) word.toLowerCase(),
    ];
  }

  /// `PascalCase`: a part of the name of a class, which may start with a digit after the part before it.
  static String pascal(String input) => words(input).map(_capitalize).join();

  /// The name of a class: [pascal], never starting with a digit; empty for a name without letters or digits.
  static String typeName(String input) {
    final name = pascal(input);
    return name.startsWith(RegExp('[0-9]')) ? 'V$name' : name;
  }

  /// `snake_case`: the name of a file.
  static String snake(String input) => words(input).join('_');

  /// The name of a member, such as a field or a parameter: camelCase, never reserved, never starting with a digit.
  static String member(String input) {
    final parts = words(input);
    return _member(parts.isEmpty ? '' : parts.first + parts.skip(1).map(_capitalize).join());
  }

  /// The name of a member in snake_case, with the rules of [member].
  static String snakeMember(String input) => _member(snake(input));

  /// [name] as the name of a member, not in another case: with a `$` when it is reserved, and null when Dart does not
  /// allow it. A name that starts with `_` is private, so a constructor could not take it.
  static String? kept(String name) => _public.hasMatch(name) ? _member(name) : null;

  static String _member(String name) {
    final started = switch (name) {
      '' => 'value',
      _ when name.startsWith(RegExp('[0-9]')) => 'v$name',
      _ => name,
    };
    return _reserved.contains(started) ? '$started\$' : started;
  }

  static String _capitalize(String word) => word[0].toUpperCase() + word.substring(1);
}
