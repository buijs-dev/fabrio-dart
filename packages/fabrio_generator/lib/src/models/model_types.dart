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

import 'schema_ir.dart';
import 'property_ir.dart';
import 'type_ir.dart';
import '../emit/dart_naming.dart';

/// Turns the types of the IR into Dart types, and into the expressions that encode and decode them (D1.3). Every
/// scalar keeps its exact value (K2.1): an `int64` decodes with a range check on the web, a `decimal` is a `Decimal`,
/// and a date-time keeps its offset or zone in a type of its own (K2.3).
final class ModelTypes {
  /// The scalars that are sent as the text of their `toString`.
  static const _sentAsText = [
    TypeScalarKind.date,
    TypeScalarKind.time,
    TypeScalarKind.dateTime,
    TypeScalarKind.localDateTime,
    TypeScalarKind.offsetDateTime,
    TypeScalarKind.zonedDateTime,
    TypeScalarKind.period,
    TypeScalarKind.duration,
    TypeScalarKind.uri,
  ];

  /// The scalars that are sent as their `value`.
  static const _sentAsValue = [
    TypeScalarKind.uuid,
    TypeScalarKind.email,
    TypeScalarKind.json,
  ];

  final Map<String, SchemaIR> schemas;

  /// The keys of the schemas that one file refers to; decides whether it imports the models.
  final Set<String> referenced = {};

  /// The libraries besides `fabrio_core` that one file needs, such as `dart:typed_data`.
  final Set<String> libraries = {};

  ModelTypes(this.schemas);

  String type(TypeIR type) => switch (type) {
    TypeScalarIR(:final kind) => switch (kind) {
      TypeScalarKind.string => 'String',
      TypeScalarKind.int32 || TypeScalarKind.int64 => 'int',
      TypeScalarKind.decimal => 'Decimal',
      TypeScalarKind.float64 => 'double',
      TypeScalarKind.boolean => 'bool',
      TypeScalarKind.uuid => 'Uuid',
      TypeScalarKind.date => 'LocalDate',
      TypeScalarKind.time => 'LocalTime',
      TypeScalarKind.localDateTime => 'LocalDateTime',
      TypeScalarKind.dateTime => 'Instant',
      TypeScalarKind.offsetDateTime => 'OffsetDateTime',
      TypeScalarKind.zonedDateTime => 'ZonedDateTime',
      TypeScalarKind.period => 'Period',
      TypeScalarKind.duration => 'IsoDuration',
      TypeScalarKind.email => 'Email',
      TypeScalarKind.uri => 'Uri',
      TypeScalarKind.bytes => 'FrozenBytes',
      TypeScalarKind.json => 'FrozenJson',
    },
    TypeRefIR(:final schema) => _ref(schema).dartName,
    TypeListIR(:final item) => 'FrozenList<${this.type(item)}>',
    TypeMapIR(:final value) => 'FrozenMap<String, ${value == null ? 'Object?' : this.type(value)}>',
  };

  /// Compared and hashed by `DeepEquality`: a collection, element by element, and a `double`, which equals itself when
  /// it is NaN, as it does inside a collection (D5).
  bool usesDeepEquality(TypeIR type) => switch (type) {
    TypeListIR() || TypeMapIR() => true,
    TypeScalarIR(:final kind) =>
      kind == TypeScalarKind.bytes || kind == TypeScalarKind.json || kind == TypeScalarKind.float64,
    TypeRefIR() => false,
  };

  /// Compared element by element, which costs more than a comparison of one value.
  bool isCollection(TypeIR type) => switch (type) {
    TypeListIR() || TypeMapIR() => true,
    TypeScalarIR(:final kind) => kind == TypeScalarKind.bytes || kind == TypeScalarKind.json,
    TypeRefIR() => false,
  };

  /// The Dart type of a property. A write-only one is never in a response, so a decoded model has none; and so is an
  /// optional or nullable one.
  String propertyType(PropertyIR property) {
    final mandatory = property.required && !property.nullable;
    return mandatory && !property.writeOnly ? type(property.type) : _nullable(property.type);
  }

  /// Encodes the Dart value [expression] of [type], which is not null, as a JSON value; [expression] itself when it
  /// needs no conversion.
  String encode(TypeIR type, String expression, [int depth = 0]) => switch (type) {
    TypeScalarIR() => _encodeScalar(type, expression),
    TypeRefIR(:final schema) => switch (_ref(schema)) {
      SchemaEnumIR() => '$expression.wire',
      final model => '${model.dartName}.encode($expression)',
    },
    TypeListIR(:final item) => _encodeList(item, expression, depth),
    TypeMapIR(value: null) => expression,
    TypeMapIR(:final value?) => _encodeMap(value, expression, depth),
  };

  /// A `T Function(Object? json)` that decodes one value of [type].
  String decoder(TypeIR type) => switch (type) {
    TypeScalarIR(:final kind) => switch (kind) {
      TypeScalarKind.string => 'Json.stringValue',
      TypeScalarKind.int32 => 'Json.integerValue',
      TypeScalarKind.int64 => 'Json.int64Value',
      TypeScalarKind.decimal => 'Json.decimalValue',
      TypeScalarKind.float64 => 'Json.numberValue',
      TypeScalarKind.boolean => 'Json.booleanValue',
      TypeScalarKind.uuid => 'Json.uuidValue',
      TypeScalarKind.date => 'Json.dateValue',
      TypeScalarKind.time => 'Json.timeValue',
      TypeScalarKind.localDateTime => 'Json.localDateTimeValue',
      TypeScalarKind.dateTime => 'Json.instantValue',
      TypeScalarKind.offsetDateTime => 'Json.offsetDateTimeValue',
      TypeScalarKind.zonedDateTime => 'Json.zonedDateTimeValue',
      TypeScalarKind.period => 'Json.periodValue',
      TypeScalarKind.duration => 'Json.durationValue',
      TypeScalarKind.email => 'Json.emailValue',
      TypeScalarKind.uri => 'Json.uriValue',
      TypeScalarKind.bytes => 'Json.bytesValue',
      TypeScalarKind.json => 'Json.anyValue',
    },
    TypeRefIR(:final schema) => '${_ref(schema).dartName}.decode',
    TypeListIR(:final item) => '(Object? json) => Json.listValue(json, ${decoder(item)})',
    TypeMapIR(value: null) => 'Json.objectValue',
    TypeMapIR(:final value?) => '(Object? json) => Json.mapOf(json, ${decoder(value)})',
  };

  /// Decodes [property] of the JSON object in the variable `j`: there and not null, there or null, or optional. A
  /// `json` value may be null whatever the schema says, as null is a JSON value: a required one only has to be there.
  String decodeProperty(PropertyIR property) {
    final key = DartNaming.stringLiteral(property.wireName);
    if (_isJson(property.type)) {
      return property.required ? 'Json.nested(j, $key, Json.anyValue)' : 'Json.anyValue(j[$key])';
    }

    final decode = decoder(property.type);
    if (!property.required) {
      return 'Json.nestedOrNull(j, $key, $decode)';
    }

    return property.nullable ? 'Json.nullable(j, $key, $decode)' : 'Json.nested(j, $key, $decode)';
  }

  /// Encodes the scalar [expression] of [type]: a value type as its text or its value, bytes in base64, and an
  /// `int64` of type string as its digits.
  String _encodeScalar(TypeScalarIR type, String expression) => switch (type.kind) {
    TypeScalarKind.int64 when type.string => '$expression.toString()',
    TypeScalarKind.decimal => type.string ? '$expression.value' : '$expression.toNum()',
    TypeScalarKind.bytes => '${_library('dart:convert', 'base64Encode')}($expression)',
    final kind when _sentAsText.contains(kind) => '$expression.toString()',
    final kind when _sentAsValue.contains(kind) => '$expression.value',
    _ => expression,
  };

  /// Encodes the list [expression] with items of [item], element by element; [expression] itself when its items
  /// need no conversion.
  String _encodeList(TypeIR item, String expression, int depth) {
    final element = 'e$depth';
    return switch (encode(item, element, depth + 1)) {
      final encoded when encoded == element => expression,
      final encoded => '[for (final $element in $expression) $encoded]',
    };
  }

  /// Encodes the map [expression] with values of [value], entry by entry; [expression] itself when its values need
  /// no conversion.
  String _encodeMap(TypeIR value, String expression, int depth) {
    final element = 'e$depth';
    return switch (encode(value, '$element.value', depth + 1)) {
      final encoded when encoded == '$element.value' => expression,
      final encoded => '{for (final $element in $expression.entries) $element.key: $encoded}',
    };
  }

  String _nullable(TypeIR type) => '${this.type(type)}?';

  static bool _isJson(TypeIR type) => type is TypeScalarIR && type.kind == TypeScalarKind.json;

  SchemaIR _ref(String key) {
    referenced.add(key);
    return schemas[key]!;
  }

  String _library(String library, String name) {
    libraries.add(library);
    return name;
  }
}
