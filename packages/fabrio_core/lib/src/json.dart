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

import 'dart:convert';
import 'dart:typed_data';

import 'email.dart';
import 'uuid.dart';
import 'local_date.dart';
import 'scalars.dart';

/// A JSON document does not have the form the contract promises.
///
/// [path] points at the offending value, such as `lines[1].sku`.
final class JsonDecodeException implements Exception {
  /// What the contract promises at [path], such as `uuid` or `Recipient`.
  final String expected;

  /// The value found instead.
  final Object? actual;

  final List<String> _path;

  JsonDecodeException(
    this.expected,
    this.actual, [
    List<String> path = const [],
  ]) : _path = List.unmodifiable(path);

  /// Where the value is: `$` for the document itself, else the keys and indexes that lead to it.
  String get path => _path.isEmpty ? r'$' : _path.join('.').replaceAll('.[', '[');

  /// A copy with [segment] in front of the path.
  JsonDecodeException at(String segment) => JsonDecodeException(expected, actual, [segment, ..._path]);

  @override
  String toString() => 'JsonDecodeException at $path: expected $expected, got ${_describe(actual)}';

  static String _describe(Object? value) => switch (value) {
    null => 'null',
    String() => 'string "$value"',
    _ => '${value.runtimeType} $value',
  };
}

/// What the decoders of generated models call.
///
/// Each returns the typed value, or throws a [JsonDecodeException] with the path of the offending value. Generated
/// code calls them in straight lines, without reflection.
abstract final class Json {
  // On the web an int is a double: identical(0, 0.0) holds there.
  static const _web = identical(0, 0.0);
  static const _maxSafe = 9007199254740991;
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

    return _guard(key, () => decode(json[key]));
  }

  /// An optional property: absent and null are both null.
  static T? nestedOrNull<T extends Object>(Map<String, Object?> json, String key, T Function(Object? json) decode) {
    final value = json[key];
    return value == null ? null : _guard(key, () => decode(value));
  }

  /// A property that is required but may be null: `required` and nullable are separate (R2.1).
  static T? nullable<T extends Object>(Map<String, Object?> json, String key, T Function(Object? json) decode) {
    if (!json.containsKey(key)) {
      throw JsonDecodeException('value or null', null, [key]);
    }

    return nestedOrNull(json, key, decode);
  }

  /// An unmodifiable list whose items [decode] decodes.
  static List<T> listValue<T>(Object? json, T Function(Object? json) decode) {
    if (json is! List<Object?>) {
      throw JsonDecodeException('array', json);
    }

    return List.unmodifiable([for (var i = 0; i < json.length; i++) _guard('[$i]', () => decode(json[i]))]);
  }

  /// An unmodifiable object whose values [decode] decodes (`additionalProperties: <schema>`).
  static Map<String, T> mapOf<T>(Object? json, T Function(Object? json) decode) {
    final source = object(json);
    return Map.unmodifiable({
      for (final entry in source.entries) entry.key: _guard(entry.key, () => decode(entry.value)),
    });
  }

  static String stringValue(Object? json) => json is String ? json : throw JsonDecodeException('string', json);

  static int integerValue(Object? json) => _asInt(json) ?? (throw JsonDecodeException('integer', json));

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

    if (_web && value.abs() > _maxSafe) {
      throw JsonDecodeException('int64 within ±2^53 on the web', json);
    }

    return value;
  }

  /// A `decimal`, from a number or a string (as OpenAPI allows); exact, never through floating point (K2.1). A string
  /// is as a server writes it: no sign `+`, no whitespace, and an exponent where `BigDecimal.toString` of Java writes
  /// one (`1E-7`). [Decimal.tryParse] reads more, for the text of a form field.
  static Decimal decimalValue(Object? json) {
    final value = switch (json) {
      final String text when _decimalText.hasMatch(text) => Decimal.tryParse(text),
      final num number when number.isFinite => Decimal.fromNum(number),
      _ => null,
    };
    return value ?? (throw JsonDecodeException('decimal', json));
  }

  static double numberValue(Object? json) => json is num ? json.toDouble() : throw JsonDecodeException('number', json);

  static bool booleanValue(Object? json) => json is bool ? json : throw JsonDecodeException('boolean', json);

  static Uuid uuidValue(Object? json) =>
      (json is String ? Uuid.tryParse(json) : null) ?? (throw JsonDecodeException('uuid', json));

  static LocalDate dateValue(Object? json) =>
      (json is String ? LocalDate.tryParse(json) : null) ?? (throw JsonDecodeException('date', json));

  static DateTime dateTimeValue(Object? json) =>
      (json is String ? DateTime.tryParse(json) : null) ?? (throw JsonDecodeException('date-time', json));

  /// An ISO 8601 duration with days, hours, minutes and seconds only (K2.5).
  static Duration durationValue(Object? json) =>
      (json is String ? IsoDuration.tryParse(json) : null) ?? (throw JsonDecodeException('duration', json));

  static Email emailValue(Object? json) =>
      (json is String ? Email.tryParse(json) : null) ?? (throw JsonDecodeException('email', json));

  static Uri uriValue(Object? json) =>
      (json is String ? Uri.tryParse(json) : null) ?? (throw JsonDecodeException('uri', json));

  /// Base64 (RFC 4648 §4).
  static Uint8List bytesValue(Object? json) {
    if (json is String) {
      try {
        return base64Decode(json);
      } on FormatException {
        // Reported below, as any other value that is no base64.
      }
    }

    throw JsonDecodeException('base64', json);
  }

  /// An object of any values, unmodifiable, also within (`type: object` without a schema of its values).
  static Map<String, Object?> objectValue(Object? json) => _frozen(object(json));

  /// Any JSON value, unchecked: the value of a schema without a type. A list or an object is an unmodifiable copy,
  /// also within, so that changing the document never changes a model.
  static Object? anyValue(Object? json) => switch (json) {
    final List<Object?> list => List<Object?>.unmodifiable(list.map(anyValue)),
    final Map<Object?, Object?> map => _frozen(map),
    _ => json,
  };

  static Map<String, Object?> _frozen(Map<Object?, Object?> map) => Map.unmodifiable({
    for (final MapEntry(:key, :value) in map.entries) key.toString(): anyValue(value),
  });

  static T _guard<T>(String segment, T Function() decode) {
    try {
      return decode();
    } on JsonDecodeException catch (e) {
      throw e.at(segment);
    }
  }

  // On the web every number is a double, and infinity is an int too: an integral finite number is an integer.
  static int? _asInt(Object? value) => switch (value) {
    final num number when number.isFinite && number == number.truncateToDouble() => number.toInt(),
    _ => null,
  };
}
