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

  /// The members that every generated enum already has.
  static const _enumMembers = {'values', 'index', 'name', 'wire'};

  /// The member that an extensible enum has besides, which is a class: whether a value is one this client knows.
  static const _extensibleMembers = {'isKnown'};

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
    final camel = parts.isEmpty ? 'value' : parts.first + parts.skip(1).map(_capitalize).join();
    final name = camel.startsWith(RegExp('[0-9]')) ? 'v$camel' : camel;
    return _reserved.contains(name) ? '$name\$' : name;
  }

  /// The name of an enum value from its wire value; a URI gives its last path segment
  /// (`https://errors.example.invalid/not-found` gives `notFound`). An [extensible] enum also has `isKnown`.
  static String enumValue(
    String wire, {
    bool extensible = false,
  }) {
    final uri = Uri.tryParse(wire);
    final segments = uri != null && uri.hasScheme ? uri.pathSegments.where((s) => s.isNotEmpty) : const <String>[];
    final name = member(segments.isEmpty ? wire : segments.last);
    final taken = _enumMembers.contains(name) || (extensible && _extensibleMembers.contains(name));
    return taken ? '$name\$' : name;
  }

  /// A Dart string literal of [value]: raw when it can be, so that a regular expression stays readable.
  static String stringLiteral(String value) {
    if (!value.contains(RegExp("['\n\r]"))) {
      return value.contains(RegExp(r'[\\$]')) ? "r'$value'" : "'$value'";
    }

    final escaped = value
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll(r'$', r'\$')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r');
    return "'$escaped'";
  }

  /// The lines of a `///` doc comment of [text]: trimmed, without blank lines at the end; none without text.
  static List<String> docLines(String? text) {
    if (text == null || text.trim().isEmpty) {
      return const [];
    }

    return [
      for (final line in text.trim().split('\n').map((line) => line.trimRight())) line.isEmpty ? '///' : '/// $line',
    ];
  }

  static String _capitalize(String word) => word[0].toUpperCase() + word.substring(1);
}
