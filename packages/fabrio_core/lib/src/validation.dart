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

import 'package:meta/meta.dart';

import 'email.dart';
import 'equality.dart';
import 'uuid.dart';
import 'local_date.dart';
import 'scalars.dart';

/// The string formats of the contract that a client checks.
enum UiFormat {
  uuid,
  date,
  dateTime,
  email,
  uri,

  /// Only a hint for the input, which hides what is typed; it never fails.
  password;

  /// Whether [value] has this format. Fields of a string type use it; a typed field, such as a [Uuid] or a
  /// [DateTime], has its format by construction.
  bool matches(String value) => switch (this) {
    uuid => Uuid.tryParse(value) != null,
    date => LocalDate.tryParse(value) != null,
    dateTime => DateTime.tryParse(value) != null,
    email => Email.tryParse(value) != null,
    uri => Uri.tryParse(value)?.hasScheme ?? false,
    password => true,
  };
}

/// The rules of one field, which the generated validation of a model holds as constants.
///
/// The server checks them again, and decides (C4.2); [check] gives a client the first rule a value breaks before it
/// sends.
@immutable
final class UiFieldValidation {
  /// No rules: every value passes.
  static const none = UiFieldValidation();

  /// The patterns compiled so far; the patterns of a contract are constants, so there are only as many as it has.
  static final _patterns = <String, RegExp>{};

  final bool required;
  final int? minLength;
  final int? maxLength;
  final int? minItems;
  final int? maxItems;

  /// `uniqueItems: true` (D3.8): two equal items fail with the code `uniqueItems`. Items are equal when their values
  /// are ([DeepEquality]); comparing the identities of entities is the server's to do.
  final bool uniqueItems;
  final num? minimum;
  final num? maximum;
  final bool exclusiveMinimum;
  final bool exclusiveMaximum;

  /// `decimal(precision, scale)` (K2.2): a value with more digits fails with the code `precision`. Checked only when
  /// both are given.
  final int? precision;
  final int? scale;

  /// An ECMA-262 regular expression of the contract, that a value matches anywhere, as in JSON Schema.
  final String? pattern;
  final UiFormat? format;

  const UiFieldValidation({
    this.required = false,
    this.minLength,
    this.maxLength,
    this.minItems,
    this.maxItems,
    this.uniqueItems = false,
    this.minimum,
    this.maximum,
    this.exclusiveMinimum = false,
    this.exclusiveMaximum = false,
    this.precision,
    this.scale,
    this.pattern,
    this.format,
  });

  /// The first rule [value] breaks, or null when it breaks none.
  ///
  /// An empty string counts as missing for [required]. An empty list does not: as in JSON Schema, a required list only
  /// has to be there, and [minItems] says how many items it needs.
  ///
  /// The rules of a number hold for a `num`, for a [Decimal], and for the text of a form field, compared exactly. A
  /// [Decimal] is a `String` at runtime, so text is read as a decimal number whenever there is such a rule; text that
  /// is no number then fails with the code `number`.
  FieldError? check(Object? value) => switch (value) {
    null || '' => required ? const FieldError.required() : null,
    final String text => _string(text),
    final List<Object?> list => _list(list),
    final num number => _number(number),
    _ => null,
  };

  FieldError? _string(String value) {
    final length = value.runes.length;
    if (minLength case final min? when length < min) {
      return FieldError.minLength(min);
    }

    if (maxLength case final max? when length > max) {
      return FieldError.maxLength(max);
    }

    if (format case final format? when !format.matches(value)) {
      return FieldError.format(format);
    }

    if (pattern case final pattern? when !_regExp(pattern).hasMatch(value)) {
      return FieldError.pattern(pattern);
    }

    if (!_hasNumberRules) {
      return null;
    }

    return switch (Decimal.tryParse(value)) {
      final decimal? => _decimal(decimal),
      null => const FieldError.code('number'),
    };
  }

  FieldError? _list(List<Object?> value) {
    if (minItems case final min? when value.length < min) {
      return FieldError.minItems(min);
    }

    if (maxItems case final max? when value.length > max) {
      return FieldError.maxItems(max);
    }

    if (uniqueItems && _hasDuplicate(value)) {
      return const FieldError.code('uniqueItems');
    }

    return null;
  }

  /// Whether two items of [value] are equal: one that a set of the items before it already holds. The set compares as
  /// [DeepEquality] does, whose hash agrees with its equality.
  static bool _hasDuplicate(List<Object?> value) {
    final seen = HashSet<Object?>(equals: DeepEquality.equals, hashCode: DeepEquality.hash);
    return !value.every(seen.add);
  }

  /// The regular expression of [pattern], compiled once: a form checks a field at every change.
  static RegExp _regExp(String pattern) => _patterns.putIfAbsent(pattern, () => RegExp(pattern, unicode: true));

  FieldError? _number(num value) {
    if (!_hasNumberRules) {
      return null;
    }

    return value.isFinite ? _decimal(Decimal.fromNum(value)) : const FieldError.code('number');
  }

  bool get _hasNumberRules => minimum != null || maximum != null || (precision != null && scale != null);

  FieldError? _decimal(Decimal value) {
    if (minimum case final min? when _below(value, min)) {
      return FieldError.minimum(min, exclusive: exclusiveMinimum);
    }

    if (maximum case final max? when _above(value, max)) {
      return FieldError.maximum(max, exclusive: exclusiveMaximum);
    }

    if ((precision, scale) case (final precision?, final scale?) when !value.fits(precision, scale)) {
      return const FieldError.code('precision');
    }

    return null;
  }

  bool _below(Decimal value, num min) {
    final order = value.compareTo(Decimal.fromNum(min));
    return exclusiveMinimum ? order <= 0 : order < 0;
  }

  bool _above(Decimal value, num max) {
    final order = value.compareTo(Decimal.fromNum(max));
    return exclusiveMaximum ? order >= 0 : order > 0;
  }

  @override
  bool operator ==(Object other) => other is UiFieldValidation && other._fields == _fields;

  @override
  int get hashCode => _fields.hashCode;

  (bool, int?, int?, int?, int?, bool, num?, num?, bool, bool, int?, int?, String?, UiFormat?) get _fields => (
    required,
    minLength,
    maxLength,
    minItems,
    maxItems,
    uniqueItems,
    minimum,
    maximum,
    exclusiveMinimum,
    exclusiveMaximum,
    precision,
    scale,
    pattern,
    format,
  );
}

/// Why a field value is invalid. A view shows it through its message for the error, by the code; the error carries no
/// text to show.
@immutable
sealed class FieldError {
  const FieldError();

  const factory FieldError.required() = RequiredError;
  const factory FieldError.minLength(int min) = MinLengthError;
  const factory FieldError.maxLength(int max) = MaxLengthError;
  const factory FieldError.minItems(int min) = MinItemsError;
  const factory FieldError.maxItems(int max) = MaxItemsError;
  const factory FieldError.minimum(num min, {bool exclusive}) = MinimumError;
  const factory FieldError.maximum(num max, {bool exclusive}) = MaximumError;
  const factory FieldError.pattern(String pattern) = PatternError;
  const factory FieldError.format(UiFormat format) = FormatError;

  /// A rule without a limit to show, by its code: `uniqueItems` (D3.8), `precision` (K2.2), or `number` for text
  /// that is no number where a field has rules of a number.
  const factory FieldError.code(String code) = CodeError;
}

/// A required value is missing: null, or an empty string.
final class RequiredError extends FieldError {
  const RequiredError();

  @override
  bool operator ==(Object other) => other is RequiredError;

  @override
  int get hashCode => (RequiredError).hashCode;

  @override
  String toString() => 'FieldError.required()';
}

/// A string has fewer characters than [min].
final class MinLengthError extends FieldError {
  final int min;

  const MinLengthError(this.min);

  @override
  bool operator ==(Object other) => other is MinLengthError && other.min == min;

  @override
  int get hashCode => Object.hash(MinLengthError, min);

  @override
  String toString() => 'FieldError.minLength($min)';
}

/// A string has more characters than [max].
final class MaxLengthError extends FieldError {
  final int max;

  const MaxLengthError(this.max);

  @override
  bool operator ==(Object other) => other is MaxLengthError && other.max == max;

  @override
  int get hashCode => Object.hash(MaxLengthError, max);

  @override
  String toString() => 'FieldError.maxLength($max)';
}

/// A list has fewer items than [min].
final class MinItemsError extends FieldError {
  final int min;

  const MinItemsError(this.min);

  @override
  bool operator ==(Object other) => other is MinItemsError && other.min == min;

  @override
  int get hashCode => Object.hash(MinItemsError, min);

  @override
  String toString() => 'FieldError.minItems($min)';
}

/// A list has more items than [max].
final class MaxItemsError extends FieldError {
  final int max;

  const MaxItemsError(this.max);

  @override
  bool operator ==(Object other) => other is MaxItemsError && other.max == max;

  @override
  int get hashCode => Object.hash(MaxItemsError, max);

  @override
  String toString() => 'FieldError.maxItems($max)';
}

/// A number is less than [min], or equal to it when [exclusive].
final class MinimumError extends FieldError {
  final num min;

  /// Whether [min] itself fails too (`exclusiveMinimum`).
  final bool exclusive;

  const MinimumError(
    this.min, {
    this.exclusive = false,
  });

  @override
  bool operator ==(Object other) => other is MinimumError && other.min == min && other.exclusive == exclusive;

  @override
  int get hashCode => Object.hash(MinimumError, min, exclusive);

  @override
  String toString() => 'FieldError.minimum($min, exclusive: $exclusive)';
}

/// A number is greater than [max], or equal to it when [exclusive].
final class MaximumError extends FieldError {
  final num max;

  /// Whether [max] itself fails too (`exclusiveMaximum`).
  final bool exclusive;

  const MaximumError(
    this.max, {
    this.exclusive = false,
  });

  @override
  bool operator ==(Object other) => other is MaximumError && other.max == max && other.exclusive == exclusive;

  @override
  int get hashCode => Object.hash(MaximumError, max, exclusive);

  @override
  String toString() => 'FieldError.maximum($max, exclusive: $exclusive)';
}

/// A string does not match [pattern].
final class PatternError extends FieldError {
  final String pattern;

  const PatternError(this.pattern);

  @override
  bool operator ==(Object other) => other is PatternError && other.pattern == pattern;

  @override
  int get hashCode => Object.hash(PatternError, pattern);

  @override
  String toString() => 'FieldError.pattern($pattern)';
}

/// A string is not of [format].
final class FormatError extends FieldError {
  final UiFormat format;

  const FormatError(this.format);

  @override
  bool operator ==(Object other) => other is FormatError && other.format == format;

  @override
  int get hashCode => Object.hash(FormatError, format);

  @override
  String toString() => 'FieldError.format(${format.name})';
}

/// A rule without a limit to show, by its code: `uniqueItems` (D3.8), `precision` (K2.2), or `number` for text that
/// is no number where a field has rules of a number.
final class CodeError extends FieldError {
  final String code;

  const CodeError(this.code);

  @override
  bool operator ==(Object other) => other is CodeError && other.code == code;

  @override
  int get hashCode => Object.hash(CodeError, code);

  @override
  String toString() => 'FieldError.code($code)';
}
