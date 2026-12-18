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

import '../contract/ir.dart';
import '../naming.dart';

/// Turns the types of the IR into Dart types, and into the expressions that encode and decode them (D1.3). Every
/// scalar keeps its exact value (K2.1): an `int64` decodes with a range check on the web, a `decimal` is a `Decimal`,
/// and a date-time with an offset or a zone stays text (K2.3).
final class DartTypes {
  final Map<String, SchemaIR> schemas;

  /// The keys of the schemas that one file refers to; decides whether it imports the models.
  final Set<String> referenced = {};

  /// The libraries besides `fabrio_core` that one file needs, such as `dart:typed_data`.
  final Set<String> libraries = {};

  DartTypes(this.schemas);

  String type(TypeIR type) => switch (type) {
    ScalarTypeIR(:final kind) => switch (kind) {
      ScalarKind.string ||
      ScalarKind.time ||
      ScalarKind.offsetDateTime ||
      ScalarKind.zonedDateTime ||
      ScalarKind.localDateTime ||
      ScalarKind.period => 'String',
      ScalarKind.int32 || ScalarKind.int64 => 'int',
      ScalarKind.decimal => 'Decimal',
      ScalarKind.float64 => 'double',
      ScalarKind.boolean => 'bool',
      ScalarKind.uuid => 'Uuid',
      ScalarKind.date => 'LocalDate',
      ScalarKind.dateTime => 'DateTime',
      ScalarKind.duration => 'Duration',
      ScalarKind.email => 'Email',
      ScalarKind.uri => 'Uri',
      ScalarKind.bytes => _library('dart:typed_data', 'Uint8List'),
      ScalarKind.json => 'Object?',
    },
    RefTypeIR(:final schema) => _ref(schema).dartName,
    ListTypeIR(:final item) => 'List<${this.type(item)}>',
    MapTypeIR(:final value) => 'Map<String, ${value == null ? 'Object?' : this.type(value)}>',
  };

  /// Compared and hashed element by element.
  bool isCollection(TypeIR type) => switch (type) {
    ListTypeIR() || MapTypeIR() => true,
    ScalarTypeIR(:final kind) => kind == ScalarKind.bytes || kind == ScalarKind.json,
    RefTypeIR() => false,
  };

  /// The Dart type of a property. A write-only one is never in a response, so a decoded model has none; and so is an
  /// optional or nullable one.
  String propertyType(PropertyIR property) {
    final mandatory = property.required && !property.nullable;
    return mandatory && !property.writeOnly ? type(property.type) : _nullable(property.type);
  }

  /// Encodes the Dart value [expression] of [type], which is not null, as a JSON value; [expression] itself when it
  /// needs no conversion.
  String encode(TypeIR type, String expression, [int depth = 0]) {
    final element = 'e$depth';
    return switch (type) {
      ScalarTypeIR(kind: ScalarKind.int64, string: true) => '$expression.toString()',
      ScalarTypeIR(kind: ScalarKind.decimal, :final string) => string ? '$expression.value' : '$expression.toNum()',
      ScalarTypeIR(kind: ScalarKind.uuid || ScalarKind.email) => '$expression.value',
      ScalarTypeIR(kind: ScalarKind.dateTime) => '$expression.toUtc().toIso8601String()',
      ScalarTypeIR(kind: ScalarKind.date || ScalarKind.uri) => '$expression.toString()',
      ScalarTypeIR(kind: ScalarKind.duration) => 'IsoDuration.format($expression)',
      ScalarTypeIR(kind: ScalarKind.bytes) => '${_library('dart:convert', 'base64Encode')}($expression)',
      ScalarTypeIR() => expression,
      RefTypeIR(:final schema) => switch (_ref(schema)) {
        EnumSchemaIR() => '$expression.wire',
        final model => '${model.dartName}.encode($expression)',
      },
      ListTypeIR(:final item) => switch (encode(item, element, depth + 1)) {
        final encoded when encoded == element => expression,
        final encoded => '[for (final $element in $expression) $encoded]',
      },
      MapTypeIR(value: null) => expression,
      MapTypeIR(:final value?) => switch (encode(value, '$element.value', depth + 1)) {
        final encoded when encoded == '$element.value' => expression,
        final encoded => '{for (final $element in $expression.entries) $element.key: $encoded}',
      },
    };
  }

  /// A `T Function(Object? json)` that decodes one value of [type].
  String decoder(TypeIR type) => switch (type) {
    ScalarTypeIR(:final kind) => switch (kind) {
      ScalarKind.string ||
      ScalarKind.time ||
      ScalarKind.offsetDateTime ||
      ScalarKind.zonedDateTime ||
      ScalarKind.localDateTime ||
      ScalarKind.period => 'Json.stringValue',
      ScalarKind.int32 => 'Json.integerValue',
      ScalarKind.int64 => 'Json.int64Value',
      ScalarKind.decimal => 'Json.decimalValue',
      ScalarKind.float64 => 'Json.numberValue',
      ScalarKind.boolean => 'Json.booleanValue',
      ScalarKind.uuid => 'Json.uuidValue',
      ScalarKind.date => 'Json.dateValue',
      ScalarKind.dateTime => 'Json.dateTimeValue',
      ScalarKind.duration => 'Json.durationValue',
      ScalarKind.email => 'Json.emailValue',
      ScalarKind.uri => 'Json.uriValue',
      ScalarKind.bytes => 'Json.bytesValue',
      ScalarKind.json => 'Json.anyValue',
    },
    RefTypeIR(:final schema) => '${_ref(schema).dartName}.decode',
    ListTypeIR(:final item) => '(Object? json) => Json.listValue(json, ${decoder(item)})',
    MapTypeIR(value: null) => 'Json.objectValue',
    MapTypeIR(:final value?) => '(Object? json) => Json.mapOf(json, ${decoder(value)})',
  };

  /// Decodes [property] of the JSON object in the variable `j`: there and not null, there or null, or optional. A
  /// `json` value may be null whatever the schema says, as null is a JSON value: a required one only has to be there.
  String decodeProperty(PropertyIR property) {
    final key = Naming.stringLiteral(property.wireName);
    if (_isJson(property.type)) {
      return property.required ? 'Json.nested(j, $key, Json.anyValue)' : 'Json.anyValue(j[$key])';
    }

    final decode = decoder(property.type);
    if (!property.required) {
      return 'Json.nestedOrNull(j, $key, $decode)';
    }

    return property.nullable ? 'Json.nullable(j, $key, $decode)' : 'Json.nested(j, $key, $decode)';
  }

  String _nullable(TypeIR type) => _isJson(type) ? 'Object?' : '${this.type(type)}?';

  static bool _isJson(TypeIR type) => type is ScalarTypeIR && type.kind == ScalarKind.json;

  SchemaIR _ref(String key) {
    referenced.add(key);
    return schemas[key]!;
  }

  String _library(String library, String name) {
    libraries.add(library);
    return name;
  }
}
