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
  static const _enQuad = 0x2000; // First code unit of the block General Punctuation (U+2000 EN QUAD)
  static const _hairSpace = 0x200A; // Last of the run of spaces that starts the block (U+200A HAIR SPACE)
  static const _lastGeneralPunctuation = 0x206F; // Last code unit of the block General Punctuation

  /// Throws a [FormatException] for text that is no e-mail address.
  factory Email.parse(String source) => tryParse(source) ?? (throw FormatException('Invalid e-mail address', source));

  /// Null for text that is no e-mail address; surrounding whitespace is left out.
  static Email? tryParse(String source) {
    final trimmed = source.trim();
    if (trimmed.length < _minLength) {
      return null;
    }

    // The local part ends at the first '@' and may not be empty (`@b.nl`).
    final at = _localPartEnd(trimmed);
    if (at <= 0) {
      return null;
    }

    return _isDomain(trimmed, at + 1) ? Email.trusted(trimmed) : null;
  }

  /// The index of the first '@' in [text], or -1 when there is none or whitespace or a control character comes before
  /// it.
  static int _localPartEnd(String text) {
    for (var i = 0; i < text.length; i++) {
      final codeUnit = text.codeUnitAt(i);
      if (codeUnit == _at) {
        return i;
      }

      if (_isSpaceOrControl(codeUnit)) {
        return -1;
      }
    }

    return -1;
  }

  /// Whether the code units of [text] from [start] are a domain: no whitespace, no control character, no second '@',
  /// and at least one dot, each between two labels.
  static bool _isDomain(String text, int start) {
    var hasDot = false;
    // True at the start and right after '.', where the next character must start a label rather than be a '.'.
    // Rejects leading (`a@.b.nl`), consecutive (`a@b..nl`), and trailing (`a@b.nl.`) dots in the domain.
    var expectLabelChar = true;
    for (var i = start; i < text.length; i++) {
      final codeUnit = text.codeUnitAt(i);
      if (codeUnit == _at || _isSpaceOrControl(codeUnit)) {
        return false;
      }

      final isDot = codeUnit == _dot;
      if (isDot && expectLabelChar) {
        return false;
      }

      hasDot = hasDot || isDot;
      expectLabelChar = isDot;
    }

    return hasDot && !expectLabelChar;
  }

  /// Whether [codeUnit] is whitespace or an ASCII control character.
  @pragma('vm:prefer-inline')
  static bool _isSpaceOrControl(int codeUnit) =>
      // 0x00–0x1F are ASCII control chars (incl. \t, \n, \r), 0x20 is space, 0x7F is DEL.
      // Printable ASCII (0x21–0x7E) short-circuits here without calling [_isUnicodeSpace].
      codeUnit <= _space || codeUnit == _del || (codeUnit >= _nel && _isUnicodeSpace(codeUnit));

  /// Whether a non-ASCII [codeUnit] is Unicode whitespace (matches Dart's [String.trim]).
  static bool _isUnicodeSpace(int codeUnit) {
    if (codeUnit < _enQuad) {
      return _isLatinOrOghamSpace(codeUnit);
    }

    return codeUnit <= _lastGeneralPunctuation ? _isGeneralPunctuationSpace(codeUnit) : _isCjkOrBomSpace(codeUnit);
  }

  /// Whether [codeUnit], below U+2000, is Unicode whitespace.
  static bool _isLatinOrOghamSpace(int codeUnit) =>
      codeUnit == 0x0085 || // NEXT LINE (NEL)
      codeUnit == 0x00A0 || // NO-BREAK SPACE
      codeUnit == 0x1680; // OGHAM SPACE MARK

  /// Whether [codeUnit], in the block General Punctuation (U+2000–U+206F), is Unicode whitespace.
  static bool _isGeneralPunctuationSpace(int codeUnit) =>
      codeUnit <= _hairSpace || // EN QUAD .. HAIR SPACE
      codeUnit == 0x2028 || // LINE SEPARATOR
      codeUnit == 0x2029 || // PARAGRAPH SEPARATOR
      codeUnit == 0x202F || // NARROW NO-BREAK SPACE
      codeUnit == 0x205F; // MEDIUM MATHEMATICAL SPACE

  /// Whether [codeUnit], above U+206F, is Unicode whitespace.
  static bool _isCjkOrBomSpace(int codeUnit) =>
      codeUnit == 0x3000 || // IDEOGRAPHIC SPACE
      codeUnit == 0xFEFF; // ZERO WIDTH NO-BREAK SPACE (BOM)
}
