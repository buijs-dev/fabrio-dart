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

import 'package:meta/meta.dart';

/// Reads the parts of an ISO 8601 duration, a number and its designator each, for `Period` (`PnYnMnWnD`) and
/// `IsoDuration` (`PnDTnHnMnS`), with `-` in front of the whole, or of each part instead (K2.13).
///
/// It reads one part ahead, and its type takes the parts in their order with [take]: a part that no [take] asks for,
/// one out of order or twice, stays ahead, and the text is not complete at [finish]. So is text that is no part: a
/// number beyond the largest, parts of both signs, a fraction without digits or of more than nine.
@internal
final class TemporalAmountReader {
  static const _nanosPerSecond = 1000000000;

  // The designator of the part ahead at the end of the text, and for text that is no part.
  static const _end = 0;
  static const _invalid = -1;

  // ASCII code units used during parsing.
  static const _hyphen = 0x2D; // '-'
  static const _dot = 0x2E; // '.'
  static const _zero = 0x30; // '0'
  static const _upperP = 0x50; // 'P'
  static const _upperT = 0x54; // 'T'

  /// The one reader of each parse, so that a parse allocates nothing: a parse is done before the next one starts.
  static final _shared = TemporalAmountReader._();

  /// The text being read, until [finish].
  String _source = '';

  /// The largest number of a part.
  int _max = 0;

  /// Whether the whole has a `-` in front.
  bool _negative = false;

  /// Where the text after the part ahead starts.
  int _index = 0;

  /// Whether the parts have a `-`, once one is read: then each has one. False from the start when the whole has one.
  bool? _partsMinus;

  /// The designator of the part ahead: a code unit, [_end] or [_invalid].
  int _unit = _end;

  /// The number of the part ahead.
  int _value = 0;

  /// The fraction of the part ahead in nanoseconds, -1 when it has none.
  int _fraction = -1;

  /// The parts taken so far.
  int _parts = 0;

  /// The nanoseconds of the fraction that [takeFractional] took.
  int _nanosecond = 0;

  TemporalAmountReader._();

  /// Starts to read [source], whose numbers are at most [max]: reads the `P`, with the `-` in front if there is one,
  /// and the first part. The reader is the one of the parse before, which [finish] ended.
  static TemporalAmountReader start(
    String source,
    int max,
  ) => _shared.._start(source, max);

  /// Whether all text is read, and one part at least; ends the parse. The reader lets go of the text, so that the one
  /// shared reader keeps no text alive, which may be large; [isNegative], [nanosecond] and [signed] still answer.
  bool finish() {
    _source = '';
    return _unit == _end && _parts > 0;
  }

  /// Whether the whole or its parts have a `-`.
  bool get isNegative => _negative || _partsMinus == true;

  /// The nanoseconds of the fraction that [takeFractional] took, 0 without one.
  int get nanosecond => _nanosecond;

  /// [value] with the sign that was read: negated when [isNegative], but zero stays zero. On the web an int is a
  /// double, and `-0` is -0.0, which is equal to 0 but compares below it.
  @pragma('vm:prefer-inline')
  int signed(int value) => isNegative && value != 0 ? -value : value;

  /// The number of the part ahead when it has [designator] and no fraction, and then reads the next part; else 0.
  @pragma('vm:prefer-inline')
  int take(int designator) => _unit == designator && _fraction < 0 ? _advance() : 0;

  /// As [take], also for a part with a fraction, whose nanoseconds [nanosecond] then holds.
  @pragma('vm:prefer-inline')
  int takeFractional(int designator) {
    if (_unit != designator) {
      return 0;
    }

    if (_fraction > 0) {
      _nanosecond = _fraction;
    }

    return _advance();
  }

  /// Whether [designator] without a number is ahead, such as the `T` before the time, and then reads the next part.
  /// Text in which no part follows it is no duration.
  bool skip(int designator) {
    if (_unit != designator) {
      return false;
    }

    _unit = _readPart();
    if (_unit == _end) {
      _unit = _invalid;
      return false;
    }

    return true;
  }

  /// Resets the reader for [source], and reads the `P` and the first part.
  @pragma('vm:prefer-inline')
  void _start(
    String source,
    int max,
  ) {
    final negative = source.isNotEmpty && source.codeUnitAt(0) == _hyphen;
    final p = negative ? 1 : 0;
    _source = source;
    _max = max;
    _negative = negative;
    _partsMinus = negative ? false : null;
    _parts = 0;
    _nanosecond = 0;
    _index = p + 1;
    _unit = p < source.length && source.codeUnitAt(p) == _upperP ? _readPart() : _invalid;
  }

  /// The number of the part ahead, after which it reads the next part.
  @pragma('vm:prefer-inline')
  int _advance() {
    final value = _value;
    _parts++;
    _unit = _readPart();
    return value;
  }

  /// Reads the part at [_index], a `T` alone, or a sign, a number, a fraction and the designator, and gives its
  /// designator.
  @pragma('vm:prefer-inline')
  int _readPart() {
    _fraction = -1;
    if (_index >= _source.length) {
      return _end;
    }

    final codeUnit = _source.codeUnitAt(_index);
    if (codeUnit == _upperT) {
      _index++;
      return codeUnit;
    }

    if (!_readSign() || !_readNumber()) {
      return _invalid;
    }

    return _readFraction() ? _readDesignator() : _invalid;
  }

  /// Reads the designator after the number; a `T` comes alone, never after a number.
  @pragma('vm:prefer-inline')
  int _readDesignator() {
    final designator = _source.codeUnitAt(_index++);
    return designator == _upperT ? _invalid : designator;
  }

  /// Reads a `-`, if any; false when the parts before or the whole differ in it.
  @pragma('vm:prefer-inline')
  bool _readSign() {
    final minus = _source.codeUnitAt(_index) == _hyphen;
    if (minus) {
      _index++;
    }

    final before = _partsMinus;
    _partsMinus = minus;
    return before == null || before == minus;
  }

  /// Reads one or more digits up to [_max] into [_value]; false for none, a larger number, or no designator after it.
  @pragma('vm:prefer-inline')
  bool _readNumber() {
    final length = _source.length;
    final start = _index;
    var i = start;
    var value = 0;
    while (i < length) {
      final digit = _source.codeUnitAt(i) - _zero;
      if (digit < 0 || digit > 9) {
        break;
      }

      value = value * 10 + digit;
      if (value > _max) {
        return false;
      }

      i++;
    }

    _index = i;
    _value = value;
    return i != start && i < length;
  }

  /// Reads a `.` and one to nine digits, if there is a `.`, into [_fraction]; false for no digits, more than nine, or
  /// no designator after them.
  @pragma('vm:prefer-inline')
  bool _readFraction() {
    if (_source.codeUnitAt(_index) != _dot) {
      return true;
    }

    final length = _source.length;
    final first = _index + 1;
    var i = first;
    var fraction = 0;
    var scale = _nanosPerSecond;
    while (i < length) {
      final digit = _source.codeUnitAt(i) - _zero;
      if (digit < 0 || digit > 9) {
        break;
      }

      scale ~/= 10;
      fraction += digit * scale;
      i++;
    }

    _index = i;
    _fraction = fraction;
    return _isDigits(i - first, 9) && i < length;
  }

  /// Whether [count] digits are one up to [max].
  static bool _isDigits(int count, int max) => count > 0 && count <= max;
}
