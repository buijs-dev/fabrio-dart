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

import 'temporal.dart';

/// A zone as it is written, with the offset it is fixed at, or [Temporal.noOffset] for a name.
@internal
typedef TemporalZoneText = ({String text, int offset});

/// Reading the zone of a `zonedDateTime`: a name of the IANA time zone database or a fixed offset in brackets, after
/// the offset, and the suffix tags of RFC 9557 that may follow it. Not exported: [Temporal] is how the types read it.
@internal
abstract final class TemporalZone {
  // ASCII code units used during parsing.
  static const _plus = 0x2B; // '+'
  static const _hyphen = 0x2D; // '-'
  static const _dot = 0x2E; // '.'
  static const _slash = 0x2F; // '/'
  static const _open = 0x5B; // '['
  static const _close = 0x5D; // ']'
  static const _underscore = 0x5F; // '_'
  static const _bang = 0x21; // '!'

  /// Per ASCII code unit: 1 when it may start a part of a zone name (a letter, `.`, `_`), 2 when it may follow (also
  /// a digit, `-`, `+`), else 0.
  static const _zoneClass = <int>[
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    2,
    0,
    2,
    1,
    0,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    2,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    1,
    0,
    0,
    0,
    0,
    0,
  ];

  /// Reads what may follow the offset of a `zonedDateTime`, from [start] to the end of [source]: nothing, when the
  /// zone is the fixed [offsetSeconds]; or the zone in brackets, after a critical flag `!` if any, and the suffix tags
  /// of RFC 9557. The zone as it is written, or null for text that is no zone, for a fixed offset other than
  /// [offsetSeconds], and for a tag that must be rejected: another calendar, or a critical tag of another key.
  @pragma('vm:prefer-inline')
  static String? suffixAt(String source, int start, int offsetSeconds) {
    if (start == source.length) {
      return Temporal.formatZoneOffset(offsetSeconds);
    }

    if (source.codeUnitAt(start) != _open) {
      return null;
    }

    // A name, the most common zone, in one pass up to the bracket; else a fixed offset, or no zone.
    final nameStart = _afterBang(source, start + 1);
    final close = _zoneNameEnd(source, nameStart);
    if (close > 0) {
      return _isTagsAfter(source, close) ? source.substring(nameStart, close) : null;
    }

    return _fixedSuffixAt(source, nameStart, offsetSeconds);
  }

  /// The zone that [source] holds from [start] to [end], as it is written, with the offset it is fixed at, or
  /// [Temporal.noOffset] for a name: a name of the IANA time zone database, such as `Europe/Amsterdam`, an offset
  /// `±HH:MM` or `±HH:MM:SS`, or `UTC`, `GMT` or `UT` directly followed by one, which is that offset; else a name,
  /// such as `GMT+0`. Null for other text.
  /// Whether a name exists is for the server, which knows the database.
  static TemporalZoneText? zoneAt(String source, int start, int end) {
    if (start >= end) {
      return null;
    }

    if (_isSign(source.codeUnitAt(start))) {
      return _fixedZone(source, start, end);
    }

    final prefixed = _prefixedZone(source, start, end);
    if (prefixed != null) {
      return prefixed;
    }

    return _isZoneName(source, start, end) ? (text: source.substring(start, end), offset: Temporal.noOffset) : null;
  }

  /// The zone in brackets from [nameStart] that is no name, and the tags after it: the zone as it is written when it
  /// is the fixed [offsetSeconds] or a name after all, else null.
  static String? _fixedSuffixAt(String source, int nameStart, int offsetSeconds) {
    final close = source.indexOf(']', nameStart);
    if (close < 0 || !_isTagsAfter(source, close)) {
      return null;
    }

    final zone = zoneAt(source, nameStart, close);
    return zone != null && _isOffsetOf(zone.offset, offsetSeconds) ? zone.text : null;
  }

  /// Whether the zone fixed at [zoneOffset], or [Temporal.noOffset] for a name, fits the offset [offsetSeconds].
  @pragma('vm:prefer-inline')
  static bool _isOffsetOf(int zoneOffset, int offsetSeconds) =>
      zoneOffset == Temporal.noOffset || zoneOffset == offsetSeconds;

  /// Whether the end of [source] or suffix tags that may be read follow the `]` at [close].
  @pragma('vm:prefer-inline')
  static bool _isTagsAfter(String source, int close) => close + 1 == source.length || _tagsAt(source, close + 1);

  /// [start], or the code unit after it when a critical flag `!` is there.
  @pragma('vm:prefer-inline')
  static int _afterBang(String source, int start) =>
      start < source.length && source.codeUnitAt(start) == _bang ? start + 1 : start;

  @pragma('vm:prefer-inline')
  static bool _isSign(int codeUnit) => codeUnit == _plus || codeUnit == _hyphen;

  /// Whether [source] holds a name of the IANA time zone database from [start] to [end], by the grammar of RFC 9557:
  /// parts separated by `/`. A fixed offset never fits it, as it has a `:`.
  static bool _isZoneName(String source, int start, int end) {
    var part = start;
    for (var i = start; i < end; i++) {
      if (source.codeUnitAt(i) == _slash) {
        if (!_isZonePart(source, part, i)) {
          return false;
        }

        part = i + 1;
      }
    }

    return _isZonePart(source, part, end);
  }

  /// The index of the `]` that ends the name of a zone from [start], or `-1` when no name of [_isZoneName] is there.
  @pragma('vm:prefer-inline')
  static int _zoneNameEnd(String source, int start) {
    final length = source.length;
    var part = start;
    for (var i = start; i < length; i++) {
      final codeUnit = source.codeUnitAt(i);
      if (codeUnit == _close || codeUnit == _slash) {
        if (!_isZonePart(source, part, i)) {
          return -1;
        }

        if (codeUnit == _close) {
          return i;
        }

        part = i + 1;
      } else if (_zoneClassOf(codeUnit) == 0) {
        return -1;
      }
    }

    return -1;
  }

  /// A zone of `UTC`, `GMT` or `UT` directly followed by a fixed offset, or null.
  static TemporalZoneText? _prefixedZone(String source, int start, int end) {
    // UTC, GMT or UT, and an offset: at least eight code units.
    if (end - start < 8) {
      return null;
    }

    final sign = _prefixEnd(source, start);
    return sign > 0 && _isSign(source.codeUnitAt(sign)) ? _fixedZone(source, sign, end) : null;
  }

  /// The end of `UTC`, `GMT` or `UT` at [start], or `-1`.
  static int _prefixEnd(String source, int start) {
    if (source.startsWith('UTC', start)) {
      return start + 3;
    }

    if (source.startsWith('UT', start)) {
      return start + 2;
    }

    return source.startsWith('GMT', start) ? start + 3 : -1;
  }

  /// A zone that is a fixed offset, written as [Temporal.formatZoneOffset] writes it.
  static TemporalZoneText? _fixedZone(String source, int start, int end) {
    final length = end - start;
    if (length != 6 && length != 9) {
      return null;
    }

    // offsetAt reads up to nine code units from start, which may run into the bracket: the length decides.
    final offset = Temporal.offsetAt(source, start);
    if (offset == Temporal.noOffset || Temporal.offsetLength(source, start) != length) {
      return null;
    }

    return (text: Temporal.formatZoneOffset(offset), offset: offset);
  }

  /// Whether the suffix tags of RFC 9557 from [start] to the end of [source] may be read: `[key=value]`, each with a
  /// critical flag `!` or not. `u-ca=iso8601` and an elective tag of another key are ignored; another calendar, and a
  /// critical tag of another key, are not.
  static bool _tagsAt(String source, int start) {
    final length = source.length;
    var i = start;
    while (i < length) {
      i = _tagEnd(source, i);
      if (i < 0) {
        return false;
      }
    }

    return true;
  }

  /// The end of the suffix tag at [start], after its `]`, or `-1` for text that is no tag, or a tag that must be
  /// rejected: another calendar, or a critical tag of another key.
  static int _tagEnd(String source, int start) {
    if (source.codeUnitAt(start) != _open) {
      return -1;
    }

    final key = _afterBang(source, start + 1);
    final close = source.indexOf(']', key);
    final equals = close < 0 ? -1 : source.indexOf('=', key);
    if (!_isKeyValue(source, key, equals, close)) {
      return -1;
    }

    // A tag is critical when the key does not start right after the bracket.
    final allowed = _isCalendarKey(source, key, equals) ? _isIsoCalendar(source, equals, close) : key == start + 1;
    return allowed ? close + 1 : -1;
  }

  /// Whether `key=value` is from [key] to [close], with the `=` at [equals].
  static bool _isKeyValue(String source, int key, int equals, int close) {
    if (equals < 0 || equals > close) {
      return false;
    }

    return _isTagKey(source, key, equals) && _isTagValue(source, equals + 1, close);
  }

  /// Whether the key from [key] to [equals] is `u-ca`, the calendar.
  @pragma('vm:prefer-inline')
  static bool _isCalendarKey(String source, int key, int equals) => equals - key == 4 && source.startsWith('u-ca', key);

  /// Whether the value after [equals] up to [close] is `iso8601`, the one calendar that is read.
  @pragma('vm:prefer-inline')
  static bool _isIsoCalendar(String source, int equals, int close) =>
      close - equals - 1 == 7 && source.startsWith('iso8601', equals + 1);

  /// `[a-z_][a-z0-9_-]*`, the key of a suffix tag.
  static bool _isTagKey(String source, int start, int end) {
    if (start >= end || !_isKeyStart(source.codeUnitAt(start))) {
      return false;
    }

    for (var i = start + 1; i < end; i++) {
      final c = source.codeUnitAt(i);
      if (!_isKeyStart(c) && !_isDigitOrHyphen(c)) {
        return false;
      }
    }

    return true;
  }

  /// `1*alphanum *("-" 1*alphanum)`, the value of a suffix tag.
  static bool _isTagValue(String source, int start, int end) {
    if (start >= end) {
      return false;
    }

    if (source.codeUnitAt(start) == _hyphen || source.codeUnitAt(end - 1) == _hyphen) {
      return false;
    }

    for (var i = start; i < end; i++) {
      final c = source.codeUnitAt(i);
      // Neither the first nor the last is a hyphen, so the one before a hyphen is in the value.
      final ok = c == _hyphen ? source.codeUnitAt(i - 1) != _hyphen : _isAlphanumeric(c);
      if (!ok) {
        return false;
      }
    }

    return true;
  }

  /// `[a-z_]`, what a key of a suffix tag starts with.
  @pragma('vm:prefer-inline')
  static bool _isKeyStart(int codeUnit) => _isLowerCase(codeUnit) || codeUnit == _underscore;

  @pragma('vm:prefer-inline')
  static bool _isDigitOrHyphen(int codeUnit) => codeUnit == _hyphen || Temporal.digit(codeUnit) >= 0;

  @pragma('vm:prefer-inline')
  static bool _isAlphanumeric(int codeUnit) => _isLetter(codeUnit) || Temporal.digit(codeUnit) >= 0;

  /// A part of a zone name: one to fourteen characters, starting with a letter, `.` or `_`, then also digits, `-` and
  /// `+`; never `.` or `..`.
  @pragma('vm:prefer-inline')
  static bool _isZonePart(String source, int start, int end) {
    final length = end - start;
    if (length < 1 || length > 14) {
      return false;
    }

    final first = source.codeUnitAt(start);
    if (_zoneClassOf(first) != 1) {
      return false;
    }

    if (first == _dot && _isDotOnly(source, start, end)) {
      return false;
    }

    for (var i = start + 1; i < end; i++) {
      if (_zoneClassOf(source.codeUnitAt(i)) == 0) {
        return false;
      }
    }

    return true;
  }

  /// Whether a part from [start] to [end] that starts with a dot is `.` or `..`: one or two code units, the last a
  /// dot.
  @pragma('vm:prefer-inline')
  static bool _isDotOnly(String source, int start, int end) => end - start <= 2 && source.codeUnitAt(end - 1) == _dot;

  /// The class of [codeUnit] in [_zoneClass], and 0 for any code unit beyond ASCII.
  @pragma('vm:prefer-inline')
  static int _zoneClassOf(int codeUnit) => codeUnit >= 0x80 ? 0 : _zoneClass[codeUnit];

  @pragma('vm:prefer-inline')
  static bool _isLetter(int codeUnit) {
    final lower = codeUnit | 0x20; // ASCII lower case
    return _isLowerCase(lower);
  }

  @pragma('vm:prefer-inline')
  static bool _isLowerCase(int codeUnit) => codeUnit >= 0x61 && codeUnit <= 0x7A;
}
