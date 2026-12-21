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

import 'dart:collection';
import 'dart:convert';

import 'email.dart';
import 'frozen.dart';
import 'temporal/instant.dart';
import 'temporal/iso_duration.dart';
import 'temporal/local_date.dart';
import 'temporal/local_date_time.dart';
import 'temporal/local_time.dart';
import 'temporal/offset_date_time.dart';
import 'temporal/period.dart';
import 'decimal.dart';
import 'uuid.dart';
import 'temporal/zoned_date_time.dart';

/// A JSON document does not have the form the contract promises.
///
/// [path] points at the offending value, such as `lines[1].sku`.
final class JsonDecodeException implements Exception {
  /// What the contract promises at [path], such as `uuid` or `Recipient`.
  final String expected;

  /// The value found instead; null for a secret, which [Json.secretValue] never shows.
  final Object? actual;

  final List<String> _path;

  /// Whether the value is a secret, such as a password: neither [actual] nor [toString] gives it.
  final bool _secret;

  JsonDecodeException(
    this.expected,
    this.actual, [
    List<String> path = const [],
  ]) : _path = List.unmodifiable(path),
       _secret = false;

  /// A secret that does not have the form the contract promises, without the value found.
  JsonDecodeException._secret(
    this.expected, [
    List<String> path = const [],
  ]) : actual = null,
       _path = List.unmodifiable(path),
       _secret = true;

  /// Where the value is: `$` for the document itself, else the keys and indexes that lead to it.
  String get path {
    if (_path.isEmpty) {
      return r'$';
    }

    final buffer = StringBuffer(_path.first);
    for (var i = 1; i < _path.length; i++) {
      final segment = _path[i];
      if (!segment.startsWith('[')) {
        buffer.write('.');
      }
      buffer.write(segment);
    }
    return buffer.toString();
  }

  /// A copy with [segment] in front of the path.
  JsonDecodeException at(String segment) => _secret
      ? JsonDecodeException._secret(expected, [segment, ..._path])
      : JsonDecodeException(expected, actual, [segment, ..._path]);

  @override
  String toString() =>
      'JsonDecodeException at $path: expected $expected, got ${_secret ? 'a value that is not shown' : _describe(actual)}';

  static String _describe(Object? value) => switch (value) {
    null => 'null',
    String() => 'string "$value"',
    _ => '${value.runtimeType} $value',
  };
}

/// What the codecs of generated models call.
///
/// Each decoder returns the typed value, or throws a [JsonDecodeException] with the path of the offending value. The
/// checks of `encode`, `check…`, return the value, or throw an [ArgumentError] that names the field, for a value that
/// its type of the contract does not hold. Generated code calls them in straight lines, without reflection.
abstract final class Json {
  // On the web an int is a double: identical(0, 0.0) holds there.
  static const _web = identical(0, 0.0);
  static const _maxSafe = 9007199254740991;
  static const _minInt32 = -2147483648;
  static const _maxInt32 = 2147483647;
  static final _integerText = RegExp(r'^-?\d+$');
  static final _decimalText = RegExp(r'^-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?$');

  /// A JSON object, the value of an object schema, as it is: for a decoder that reads its properties, not for a field
  /// of a model, which [objectValue] gives.
  static Map<String, Object?> object(Object? json) => switch (json) {
    Map<String, Object?>() => json,
    Map() => json.map((key, value) => MapEntry(key.toString(), value)),
    _ => throw JsonDecodeException('object', json),
  };

  /// A property that is required and not null, decoded by [decode]: absent fails, and so does null unless [decode]
  /// takes it.
  static T nested<T>(Map<String, Object?> json, String key, T Function(Object? json) decode) {
    if (!json.containsKey(key)) {
      throw JsonDecodeException('value', null, [key]);
    }

    return _guard(key, decode, json[key]);
  }

  /// An optional property: absent and null are both null.
  static T? nestedOrNull<T extends Object>(Map<String, Object?> json, String key, T Function(Object? json) decode) {
    final value = json[key];
    return value == null ? null : _guard(key, decode, value);
  }

  /// A property that is required but may be null: `required` and nullable are separate (R2.1).
  static T? nullable<T extends Object>(Map<String, Object?> json, String key, T Function(Object? json) decode) {
    if (!json.containsKey(key)) {
      throw JsonDecodeException('value or null', null, [key]);
    }

    return nestedOrNull(json, key, decode);
  }

  /// An unmodifiable list whose items [decode] decodes.
  static FrozenList<T> listValue<T>(Object? json, T Function(Object? json) decode) {
    if (json is! List<Object?>) {
      throw JsonDecodeException('array', json);
    }

    return FrozenList.constant(
      UnmodifiableListView(
        List<T>.generate(json.length, (i) {
          try {
            return decode(json[i]);
          } on JsonDecodeException catch (e) {
            throw e.at('[$i]');
          }
        }, growable: false),
      ),
    );
  }

  /// An unmodifiable object whose values [decode] decodes (`additionalProperties: <schema>`).
  static FrozenMap<String, T> mapOf<T>(Object? json, T Function(Object? json) decode) {
    final source = object(json);
    return FrozenMap.constant(
      UnmodifiableMapView({
        for (final entry in source.entries) entry.key: _guard(entry.key, decode, entry.value),
      }),
    );
  }

  static String stringValue(Object? json) => json is String ? json : throw JsonDecodeException('string', json);

  /// A string that is a secret, such as a password (`format: password`): as [stringValue], but a value that is no
  /// string is not in the [JsonDecodeException], so that no log or crash report holds it.
  static String secretValue(Object? json) => json is String ? json : throw JsonDecodeException._secret('string');

  /// An integer. On the web a number is a double: one beyond ±2^53 is not exact there, so it fails, as an int64 does.
  static int integerValue(Object? json) {
    final value = _asInt(json);
    if (value == null || _isUnsafeOnWeb(value)) {
      throw JsonDecodeException('integer', json);
    }

    return value;
  }

  /// An `int32`: an integer from -2^31 to 2^31 - 1. One beyond fails rather than being read as a value that the
  /// server, which holds 32 bits, never sent.
  static int int32Value(Object? json) {
    final value = _asInt(json);
    if (value == null || !_isInt32(value)) {
      throw JsonDecodeException('int32', json);
    }

    return value;
  }

  static bool _isInt32(int value) => value >= _minInt32 && value <= _maxInt32;

  /// An `int64`, from a number or a string (as OpenAPI allows) of decimal digits only, as a server writes it: no sign
  /// `+`, no hexadecimal, no whitespace. On the web a number is a double: a value beyond ±2^53 cannot be read exactly
  /// there, so it fails instead of being rounded (K2.1).
  static int int64Value(Object? json) {
    final value = switch (json) {
      final String text when _integerText.hasMatch(text) => int.tryParse(text),
      String() => null,
      _ => _asInt(json),
    };
    if (value == null) {
      throw JsonDecodeException('int64', json);
    }

    if (_isUnsafeOnWeb(value)) {
      throw JsonDecodeException('int64 within ±2^53 on the web', json);
    }

    return value;
  }

  /// A `decimal`, from a string or a number (as OpenAPI allows). A string is read exactly, never through floating
  /// point (K2.1): as a server writes it, with no sign `+`, no whitespace, and an exponent where `BigDecimal.toString`
  /// of Java writes one (`1E-7`). [Decimal.tryParse] reads more, for the text of a form field. A number is what
  /// `jsonDecode` made of it, a double: exact for up to 15 significant digits only, as [Decimal.fromNum] says, so a
  /// decimal that needs more is sent as a string.
  static Decimal decimalValue(Object? json) {
    final value = switch (json) {
      final String text when _decimalText.hasMatch(text) => Decimal.tryParse(text),
      final num number when number.isFinite => Decimal.fromNum(number),
      _ => null,
    };
    return value ?? (throw JsonDecodeException('decimal', json));
  }

  /// A `decimal(precision, scale)`: as [decimalValue], and a value beyond its digits fails, as one beyond 32 bits
  /// does for an `int32` (K2.2).
  static Decimal Function(Object? json) decimalOf(int precision, int scale) => (json) {
    final value = decimalValue(json);
    return value.fits(precision, scale) ? value : throw JsonDecodeException('decimal($precision,$scale)', json);
  };

  /// [value] of the field [name], an `int32`, when it fits 32 bits: -2^31 to 2^31 - 1.
  static int checkInt32(int value, String name) =>
      value >= _minInt32 && value <= _maxInt32 ? value : throw ArgumentError.value(value, name, 'does not fit int32');

  /// [value] of the field [name], a `decimal(precision, scale)`, when it fits its digits (K2.2).
  static Decimal checkDecimal(Decimal value, int precision, int scale, String name) => value.fits(precision, scale)
      ? value
      : throw ArgumentError.value(value, name, 'does not fit decimal($precision,$scale)');

  /// [value] of the field [name], a `float64`, when it is finite: JSON has no NaN and no infinity.
  static double checkNumber(double value, String name) =>
      value.isFinite ? value : throw ArgumentError.value(value, name, 'is not finite, which JSON requires');

  static double numberValue(Object? json) =>
      json is num && json.isFinite ? json.toDouble() : throw JsonDecodeException('number', json);

  static bool booleanValue(Object? json) => json is bool ? json : throw JsonDecodeException('boolean', json);

  static Uuid uuidValue(Object? json) =>
      (json is String ? Uuid.tryParse(json) : null) ?? (throw JsonDecodeException('uuid', json));

  static LocalDate dateValue(Object? json) =>
      (json is String ? LocalDate.tryParse(json) : null) ?? (throw JsonDecodeException('date', json));

  /// An `instant`: RFC 3339 with any offset, the point in time it names (K2.3).
  static Instant instantValue(Object? json) =>
      (json is String ? Instant.tryParse(json) : null) ?? (throw JsonDecodeException('instant', json));

  /// A `localTime`: `HH:MM:SS` or `HH:MM`, without an offset.
  static LocalTime localTimeValue(Object? json) =>
      (json is String ? LocalTime.tryParse(json) : null) ?? (throw JsonDecodeException('localTime', json));

  /// A `localDateTime`: without an offset or a zone (K2.4).
  static LocalDateTime localDateTimeValue(Object? json) =>
      (json is String ? LocalDateTime.tryParse(json) : null) ?? (throw JsonDecodeException('localDateTime', json));

  /// An `offsetDateTime`, which keeps its offset (K2.3).
  static OffsetDateTime offsetDateTimeValue(Object? json) =>
      (json is String ? OffsetDateTime.tryParse(json) : null) ?? (throw JsonDecodeException('offsetDateTime', json));

  /// A `zonedDateTime`, which keeps its zone (K2.3).
  static ZonedDateTime zonedDateTimeValue(Object? json) =>
      (json is String ? ZonedDateTime.tryParse(json) : null) ?? (throw JsonDecodeException('zonedDateTime', json));

  /// An ISO 8601 duration with years, months and days only (K2.5).
  static Period periodValue(Object? json) =>
      (json is String ? Period.tryParse(json) : null) ?? (throw JsonDecodeException('period', json));

  /// An ISO 8601 duration with days, hours, minutes and seconds only (K2.5).
  static IsoDuration durationValue(Object? json) =>
      (json is String ? IsoDuration.tryParse(json) : null) ?? (throw JsonDecodeException('duration', json));

  /// An e-mail address. Unlike the other scalars, surrounding whitespace is left out rather than rejected, as
  /// [Email.tryParse] does: the address is the same with or without it, and the check is shallow on purpose, as the
  /// server decides.
  static Email emailValue(Object? json) =>
      (json is String ? Email.tryParse(json) : null) ?? (throw JsonDecodeException('email', json));

  static Uri uriValue(Object? json) =>
      (json is String ? Uri.tryParse(json) : null) ?? (throw JsonDecodeException('uri', json));

  /// Base64 (RFC 4648 §4), unmodifiable, as every collection a decoder gives.
  static FrozenBytes bytesValue(Object? json) {
    if (json is String) {
      try {
        return FrozenBytes.constant(base64Decode(json).asUnmodifiableView());
      } on FormatException {
        // Reported below, as any other value that is no base64.
      }
    }

    throw JsonDecodeException('base64', json);
  }

  /// An object of any values, unmodifiable, also within (`type: object` without a schema of its values).
  static FrozenMap<String, Object?> objectValue(Object? json) =>
      json is Map<Object?, Object?> ? FrozenMap.constant(_frozen(json)) : throw JsonDecodeException('object', json);

  /// Any JSON value, unchecked: the value of a schema without a type. A list or an object is an unmodifiable copy,
  /// also within, so that changing the document never changes a model.
  static FrozenJson anyValue(Object? json) => FrozenJson.constant(_any(json));

  static Object? _any(Object? json) => switch (json) {
    final List<Object?> list => UnmodifiableListView(
      List<Object?>.generate(list.length, (i) => _any(list[i]), growable: false),
    ),
    final Map<Object?, Object?> map => _frozen(map),
    _ => json,
  };

  static Map<String, Object?> _frozen(Map<Object?, Object?> map) => UnmodifiableMapView({
    for (final MapEntry(:key, :value) in map.entries) key.toString(): _any(value),
  });

  static T _guard<T>(String segment, T Function(Object? json) decode, Object? value) {
    try {
      return decode(value);
    } on JsonDecodeException catch (e) {
      throw e.at(segment);
    }
  }

  // On the VM, every `int` is already an exact signed 64-bit integer (avoiding `truncateToDouble()`, which loses
  // precision beyond ±2^53). On the web, every number is a double and infinity is an `int` too, so we require a
  // finite integral value.
  static int? _asInt(Object? value) => switch (value) {
    final int integer when !_web => integer,
    final num number when _isIntegral(number) && _isExactDouble(number) => number.toInt(),
    _ => null,
  };

  /// Whether [value] is a finite number without a fraction.
  @pragma('vm:prefer-inline')
  static bool _isIntegral(num value) => value.isFinite && value == value.truncateToDouble();

  /// Whether the integral double [value] names one integer only. On the VM `dart:convert` reads an integer as an
  /// exact `int`, and a double only for `1.0`, `1e3` or a number beyond 64 bits: beyond ±2^53 such a double is
  /// rounded, as `9007199254740993.0` to `9007199254740992`, so it fails instead (K2.1). On the web every number is a
  /// double, and [_isUnsafeOnWeb] gives the reason.
  @pragma('vm:prefer-inline')
  static bool _isExactDouble(num value) => _web || value.abs() <= _maxSafe;

  /// Whether [value] is beyond ±2^53 on the web, where a number that large is not exact.
  @pragma('vm:prefer-inline')
  static bool _isUnsafeOnWeb(int value) => _web && value.abs() > _maxSafe;
}
