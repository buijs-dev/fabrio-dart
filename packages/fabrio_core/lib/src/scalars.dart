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

/// An exact decimal number, the Dart type of the contract scalar `decimal` (K2.1): its decimal digits, never a binary
/// floating point value. The text is canonical, without exponent, leading zeros or trailing zeros after the point, so
/// equal numbers are equal values: `Decimal.parse('1.50') == Decimal.parse('1.5')`.
extension type const Decimal._(String value) implements Object {
  static final _pattern = RegExp(r'^([+-]?)(\d+)(?:\.(\d+))?(?:[eE]([+-]?\d+))?$');

  /// The largest exponent [tryParse] reads, positive or negative. The text of a decimal has no exponent, so `1e1000`
  /// is a thousand digits; a larger one would let a few bytes of JSON become a string of any length.
  static const _maxExponent = 1000;

  /// Null for text that is no decimal number, or whose exponent is beyond ±1000.
  static Decimal? tryParse(String source) {
    final match = _pattern.firstMatch(source.trim());
    if (match == null) {
      return null;
    }

    final exponent = int.tryParse(match[4] ?? '0');
    if (exponent == null || exponent.abs() > _maxExponent) {
      return null;
    }

    var digits = '${match[2]}${match[3] ?? ''}';
    var point = match[2]!.length + exponent;
    if (point < 0) {
      digits = '${'0' * -point}$digits';
      point = 0;
    } else if (point > digits.length) {
      digits = digits.padRight(point, '0');
    }

    final whole = digits.substring(0, point).replaceFirst(RegExp('^0+'), '');
    final fraction = digits.substring(point).replaceFirst(RegExp(r'0+$'), '');
    final zero = whole.isEmpty && fraction.isEmpty;
    final sign = match[1] == '-' && !zero ? '-' : '';
    return Decimal._('$sign${whole.isEmpty ? '0' : whole}${fraction.isEmpty ? '' : '.$fraction'}');
  }

  /// Throws a [FormatException] for text that is no decimal number.
  static Decimal parse(String source) => tryParse(source) ?? (throw FormatException('Not a decimal number', source));

  /// A JSON number as decoded: its shortest round-trip text is exact for up to 15 significant digits. Throws a
  /// [FormatException] for infinity and NaN.
  static Decimal fromNum(num value) {
    if (!value.isFinite) {
      throw FormatException('Not a finite number', '$value');
    }

    return parse('$value');
  }

  /// Whether the value fits `decimal(precision, scale)`: at most [scale] digits after the point, and at most
  /// `precision - scale` before it (K2.2).
  bool fits(int precision, int scale) => _scale <= scale && _integerDigits <= precision - scale;

  /// Compares by value, exactly, never through floating point: negative when this is less than [other], zero when
  /// equal, positive when greater.
  int compareTo(Decimal other) {
    final negative = _isNegative;
    if (negative != other._isNegative) {
      return negative ? -1 : 1;
    }

    final magnitude = _compareMagnitude(_magnitude, other._magnitude);
    return negative ? -magnitude : magnitude;
  }

  /// For JSON: a number keeps its value through `jsonEncode` for up to 15 significant digits.
  num toNum() => num.parse(value);

  bool get _isNegative => value.startsWith('-');

  String get _magnitude => _isNegative ? value.substring(1) : value;

  /// Compares two canonical magnitudes: the longer integer part is the greater, else the digits decide.
  static int _compareMagnitude(String a, String b) {
    final (aWhole, aFraction) = _parts(a);
    final (bWhole, bFraction) = _parts(b);
    if (aWhole.length != bWhole.length) {
      return aWhole.length.compareTo(bWhole.length);
    }

    final whole = aWhole.compareTo(bWhole);
    if (whole != 0) {
      return whole;
    }

    final length = aFraction.length > bFraction.length ? aFraction.length : bFraction.length;
    return aFraction.padRight(length, '0').compareTo(bFraction.padRight(length, '0'));
  }

  static (String, String) _parts(String magnitude) {
    final point = magnitude.indexOf('.');
    return point < 0 ? (magnitude, '') : (magnitude.substring(0, point), magnitude.substring(point + 1));
  }

  int get _scale => value.contains('.') ? value.length - value.indexOf('.') - 1 : 0;

  int get _integerDigits => value.split('.').first.replaceFirst('-', '').replaceFirst(RegExp('^0+'), '').length;
}

/// ISO 8601 durations with days, hours, minutes and seconds only, a day being 86 400 s (K2.5): `P1DT2H30M`.
abstract final class IsoDuration {
  static final _pattern = RegExp(r'^(-)?P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)(?:\.(\d+))?S)?)?$');

  /// The longest duration [tryParse] reads, in microseconds, positive or negative: 2^53, some 285 years. On the web a
  /// Dart `int` is exact up to there only, so the VM and the web read the same durations.
  static const _maxMicroseconds = 9007199254740992;

  /// Null for text that is no such duration, also for one with years or months, or one longer than 2^53 µs. A
  /// fraction finer than a microsecond, such as the nanoseconds of `java.time.Duration`, is rounded to microseconds.
  static Duration? tryParse(String source) {
    final match = _pattern.firstMatch(source);
    if (match == null || !_complete(match)) {
      return null;
    }

    final micros = _microseconds([
      (match[2], Duration.microsecondsPerDay),
      (match[3], Duration.microsecondsPerHour),
      (match[4], Duration.microsecondsPerMinute),
      (match[5], Duration.microsecondsPerSecond),
    ], _fraction(match[6] ?? ''));
    if (micros == null) {
      return null;
    }

    return Duration(microseconds: match[1] == '-' ? -micros : micros);
  }

  /// The sum of [parts], each its digits times its unit, and [fraction]; null beyond [_maxMicroseconds]. Each step
  /// stays within it, so no step overflows or rounds, on the VM nor on the web.
  static int? _microseconds(List<(String?, int)> parts, int fraction) {
    var total = 0;
    for (final (digits, unit) in parts) {
      final value = int.tryParse(digits ?? '0');
      if (value == null || value > (_maxMicroseconds - total) ~/ unit) {
        return null;
      }

      total += value * unit;
    }

    return fraction > _maxMicroseconds - total ? null : total + fraction;
  }

  /// The microseconds of the digits after the point of the seconds, rounded half up at the seventh digit.
  static int _fraction(String digits) {
    final padded = digits.padRight(7, '0');
    final micros = int.parse(padded.substring(0, 6));
    return padded.codeUnitAt(6) >= 0x35 ? micros + 1 : micros;
  }

  /// Whether [match] holds a part, and a time part after a `T`: `P`, `-P`, `PT` and `P1DT` do not.
  static bool _complete(RegExpMatch match) =>
      !match[0]!.endsWith('T') && match.groups([2, 3, 4, 5]).any((part) => part != null);

  /// The ISO 8601 text of [duration], in days, hours, minutes and seconds; `PT0S` for zero.
  static String format(Duration duration) {
    var rest = duration.abs();
    final days = rest.inDays;
    rest -= Duration(days: days);
    final hours = rest.inHours;
    rest -= Duration(hours: hours);
    final minutes = rest.inMinutes;
    rest -= Duration(minutes: minutes);
    final micros = rest.inMicroseconds;
    final seconds = micros % Duration.microsecondsPerSecond == 0
        ? '${micros ~/ Duration.microsecondsPerSecond}'
        : (micros / Duration.microsecondsPerSecond).toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '');
    final time = [if (hours > 0) '${hours}H', if (minutes > 0) '${minutes}M', if (micros > 0) '${seconds}S'].join();
    final body = '${days > 0 ? '${days}D' : ''}${time.isEmpty ? '' : 'T$time'}';
    return '${duration.isNegative ? '-' : ''}P${body.isEmpty ? 'T0S' : body}';
  }
}
