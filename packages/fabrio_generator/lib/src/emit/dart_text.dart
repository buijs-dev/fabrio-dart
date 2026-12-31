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

/// Writes text of a contract and its OpenAPI documents, such as a wire name or a description, as Dart source.
abstract final class DartText {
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
}
