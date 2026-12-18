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
  // Shortest valid address is `a@b.c` (5 characters).
  static const _minLength = 5;

  // ASCII code units used during parsing.
  static const _space = 0x20; // ' ' (0x00–0x1F are ASCII control characters)
  static const _dot = 0x2E; // '.'
  static const _at = 0x40; // '@'
  static const _del = 0x7F; // ASCII DEL control character
  static const _nel = 0x85; // First non-ASCII whitespace code unit (U+0085 NEXT LINE)

  /// Throws a [FormatException] for text that is no e-mail address.
  factory Email.parse(String source) => tryParse(source) ?? (throw FormatException('Invalid e-mail address', source));

  /// Null for text that is no e-mail address; surrounding whitespace is left out.
  static Email? tryParse(String source) {
    final trimmed = source.trim();
    final length = trimmed.length;
    if (length < _minLength) {
      return null;
    }

    var hasAt = false;
    var hasDot = false;
    // True right after '@' or '.', where the next domain character must start a label rather than be a '.'.
    // Rejects leading (`a@.b.nl`), consecutive (`a@b..nl`), and trailing (`a@b.nl.`) dots in the domain.
    var expectDomainLabelChar = false;

    for (var i = 0; i < length; i++) {
      final codeUnit = trimmed.codeUnitAt(i);
      if (_isSpaceOrControl(codeUnit)) {
        return null;
      }

      if (codeUnit == _at) {
        // Reject a second '@' or an empty local part (`@b.nl`).
        if (hasAt || i == 0) {
          return null;
        }

        hasAt = true;
        expectDomainLabelChar = true;
      } else if (hasAt) {
        if (codeUnit == _dot) {
          if (expectDomainLabelChar) {
            return null;
          }
          hasDot = true;
          expectDomainLabelChar = true;
        } else {
          expectDomainLabelChar = false;
        }
      }
    }

    // Valid when the domain contains at least one dot and does not end with a dot.
    return hasDot && !expectDomainLabelChar ? Email.trusted(trimmed) : null;
  }

  /// Whether [codeUnit] is whitespace or an ASCII control character.
  @pragma('vm:prefer-inline')
  static bool _isSpaceOrControl(int codeUnit) =>
      // 0x00–0x1F are ASCII control chars (incl. \t, \n, \r), 0x20 is space, 0x7F is DEL.
      // Printable ASCII (0x21–0x7E) short-circuits here without calling [_isUnicodeSpace].
      codeUnit <= _space || codeUnit == _del || (codeUnit >= _nel && _isUnicodeSpace(codeUnit));

  /// Whether a non-ASCII [codeUnit] is Unicode whitespace (matches Dart's [String.trim]).
  static bool _isUnicodeSpace(int codeUnit) =>
      codeUnit == 0x0085 || // NEXT LINE (NEL)
      codeUnit == 0x00A0 || // NO-BREAK SPACE
      codeUnit == 0x1680 || // OGHAM SPACE MARK
      (codeUnit >= 0x2000 && codeUnit <= 0x200A) || // EN QUAD .. HAIR SPACE
      codeUnit == 0x2028 || // LINE SEPARATOR
      codeUnit == 0x2029 || // PARAGRAPH SEPARATOR
      codeUnit == 0x202F || // NARROW NO-BREAK SPACE
      codeUnit == 0x205F || // MEDIUM MATHEMATICAL SPACE
      codeUnit == 0x3000 || // IDEOGRAPHIC SPACE
      codeUnit == 0xFEFF; // ZERO WIDTH NO-BREAK SPACE (BOM)
}
