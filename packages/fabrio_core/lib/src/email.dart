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

/// An e-mail address, the Dart type of OpenAPI `format: email`.
///
/// The check is shallow on purpose: one `@`, a dot in the domain, no whitespace. The server decides.
extension type const Email.trusted(String value) implements Object {
  /// Throws a [FormatException] for text that is no e-mail address.
  factory Email.parse(String source) => tryParse(source) ?? (throw FormatException('Invalid e-mail address', source));

  /// Null for text that is no e-mail address; surrounding whitespace is left out.
  static Email? tryParse(String source) {
    final trimmed = source.trim();
    final length = trimmed.length;
    if (length < 5) {
      return null;
    }

    var hasAt = false;
    var hasDot = false;
    var prevDot = false;

    for (var i = 0; i < length; i++) {
      final c = trimmed.codeUnitAt(i);
      if (c <= 0x20 || c == 0x7F || (c >= 0x85 && _isUnicodeSpace(c))) {
        return null;
      }
      if (c == 0x40) {
        if (hasAt || i == 0) {
          return null;
        }
        hasAt = true;
        prevDot = true;
      } else if (hasAt) {
        if (c == 0x2E) {
          if (prevDot) {
            return null;
          }
          hasDot = true;
          prevDot = true;
        } else {
          prevDot = false;
        }
      }
    }

    return hasDot && !prevDot ? Email.trusted(trimmed) : null;
  }

  static bool _isUnicodeSpace(int c) =>
      c == 0x0085 ||
      c == 0x00A0 ||
      c == 0x1680 ||
      (c >= 0x2000 && c <= 0x200A) ||
      c == 0x2028 ||
      c == 0x2029 ||
      c == 0x202F ||
      c == 0x205F ||
      c == 0x3000 ||
      c == 0xFEFF;
}
