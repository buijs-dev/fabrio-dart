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

/// A UUID, the Dart type of the contract scalar `uuid`: a lower-case [String] that is checked when it is parsed.
///
/// Parse text from outside with [Uuid.parse] or [Uuid.tryParse]. [Uuid.trusted] does not check, and is meant for
/// literals, such as those of tests.
extension type const Uuid.trusted(String value) implements Object {
  // Canonical 8-4-4-4-12 UUID format: 32 hex digits + 4 hyphens = 36 characters.
  static const _length = 36;
  static const _hyphen = 0x2D; // '-'
  static const _zero = 0x30; // '0'
  static const _nine = 0x39; // '9'
  static const _upperA = 0x41; // 'A'
  static const _upperF = 0x46; // 'F'
  static const _lowerA = 0x61; // 'a'
  static const _lowerF = 0x66; // 'f'

  /// Throws a [FormatException] for text that is no UUID.
  factory Uuid.parse(String source) => tryParse(source) ?? (throw FormatException('Invalid UUID', source));

  /// Null for text that is no UUID; upper-case digits become lower-case.
  static Uuid? tryParse(String source) {
    // Fast-fail on wrong length or missing hyphens in the 8-4-4-4-12 positions.
    if (source.length != _length || !_hasHyphens(source)) {
      return null;
    }

    // Avoid allocating a new string when the input is already lower-case.
    return switch (_hasUpperDigit(source)) {
      null => null,
      true => Uuid.trusted(source.toLowerCase()),
      false => Uuid.trusted(source),
    };
  }

  /// Whether a digit of [source] is upper-case, or null when one is no hexadecimal digit.
  static bool? _hasUpperDigit(String source) {
    var hasUpper = false;
    for (var i = 0; i < _length; i++) {
      if (_isHyphenIndex(i)) {
        continue;
      }
      final codeUnit = source.codeUnitAt(i);
      if (_isLowerHex(codeUnit)) {
        continue;
      }
      if (_isUpperHex(codeUnit)) {
        hasUpper = true;
        continue;
      }
      return null;
    }

    return hasUpper;
  }

  /// Whether [source], of the canonical length, has a hyphen at each position of the `8-4-4-4-12` layout.
  @pragma('vm:prefer-inline')
  static bool _hasHyphens(String source) =>
      source.codeUnitAt(8) == _hyphen &&
      source.codeUnitAt(13) == _hyphen &&
      source.codeUnitAt(18) == _hyphen &&
      source.codeUnitAt(23) == _hyphen;

  /// Hyphen positions in the canonical `8-4-4-4-12` layout.
  @pragma('vm:prefer-inline')
  static bool _isHyphenIndex(int index) => index == 8 || index == 13 || index == 18 || index == 23;

  /// Whether [codeUnit] is `'0'`–`'9'` or `'a'`–`'f'`.
  @pragma('vm:prefer-inline')
  static bool _isLowerHex(int codeUnit) =>
      (codeUnit >= _zero && codeUnit <= _nine) || (codeUnit >= _lowerA && codeUnit <= _lowerF);

  /// Whether [codeUnit] is `'A'`–`'F'`.
  @pragma('vm:prefer-inline')
  static bool _isUpperHex(int codeUnit) => codeUnit >= _upperA && codeUnit <= _upperF;
}
