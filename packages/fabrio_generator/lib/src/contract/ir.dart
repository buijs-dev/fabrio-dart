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

/// The client IR: what the generator knows about a Rialto contract and its documents after reading them, before
/// rendering.
///
/// It holds what the contract format itself says (contract K): the contract's name and the OpenAPI sources the app
/// calls; and, from the domain and mapping profiles (slice 1), the models of each source. The other profiles add their
/// part one slice each: the operations and the error model (rest and errors, slice 2), lists (query, slice 4),
/// lifecycles (slice 5), the auth client (slice 6), streams and event types (events, slice 7), and local operations
/// and views (presentation, slice 8).
library;

/// The Dart type of a property, before it is rendered.
sealed class TypeIR {
  const TypeIR();
}

/// The scalars of the contract type system as OpenAPI writes them; `format`, or the contract type a mapping gives,
/// decides between them.
enum ScalarKind {
  string,
  int32,

  /// `format: int64`, or the contract type `int64`: exact also on the web, where a Dart `int` is a double (K2.1).
  int64,

  /// `format: decimal`, a number without a format, or the contract type `decimal`: exact (K2.1).
  decimal,
  float64,
  boolean,
  uuid,
  date,
  time,

  /// `format: date-time`, or the contract type `instant`: a point in time, written in UTC (K2.3).
  dateTime,

  /// The contract types that keep what a `DateTime` loses (K2.3, K2.4): the offset, the zone, or that there is none.
  offsetDateTime,
  zonedDateTime,
  localDateTime,
  duration,

  /// A calendar amount, such as `P1Y2M10D`.
  period,
  email,
  uri,

  /// `format: byte`: base64.
  bytes,

  /// No type, or `{}`: any JSON value, passed through as it is (K2.10).
  json,
}

final class ScalarTypeIR extends TypeIR {
  final ScalarKind kind;

  /// An `int64` or `decimal` that OpenAPI sends as a string (`type: string`), not as a number.
  final bool string;

  const ScalarTypeIR(
    this.kind, {
    this.string = false,
  });

  @override
  bool operator ==(Object other) => other is ScalarTypeIR && other.kind == kind && other.string == string;

  @override
  int get hashCode => Object.hash(kind, string);

  @override
  String toString() => string ? '${kind.name} as string' : kind.name;
}

/// A model, enum or union, by its key in [ApiIR.schemas].
final class RefTypeIR extends TypeIR {
  final String schema;

  const RefTypeIR(this.schema);

  @override
  bool operator ==(Object other) => other is RefTypeIR && other.schema == schema;

  @override
  int get hashCode => schema.hashCode;

  @override
  String toString() => 'ref($schema)';
}

/// An array; [unique] for `uniqueItems: true`.
final class ListTypeIR extends TypeIR {
  final TypeIR item;
  final bool unique;

  const ListTypeIR(
    this.item, {
    this.unique = false,
  });

  @override
  bool operator ==(Object other) => other is ListTypeIR && other.item == item && other.unique == unique;

  @override
  int get hashCode => Object.hash(item, unique);

  @override
  String toString() => '${unique ? 'set' : 'list'}<$item>';
}

/// A JSON object used as a map; [value] is null for a free-form object (`additionalProperties: true`).
final class MapTypeIR extends TypeIR {
  final TypeIR? value;

  const MapTypeIR(this.value);

  @override
  bool operator ==(Object other) => other is MapTypeIR && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'map<${value ?? 'json'}>';
}

/// The validation keywords of a schema. A property that refers to an alias, such as `ShipmentId`, takes the keywords
/// of the alias, and its own win.
final class ConstraintIR {
  static const none = ConstraintIR();

  final int? minLength;
  final int? maxLength;
  final int? minItems;
  final int? maxItems;
  final num? minimum;
  final num? maximum;
  final bool exclusiveMinimum;
  final bool exclusiveMaximum;

  /// ECMA-262, as OpenAPI says (K2.6).
  final String? pattern;

  /// The OpenAPI format as written, such as `uuid`, `date-time` or `uri-reference`.
  final String? format;

  /// Of the contract type `decimal(p,s)` (K2.2).
  final int? precision;
  final int? scale;

  const ConstraintIR({
    this.minLength,
    this.maxLength,
    this.minItems,
    this.maxItems,
    this.minimum,
    this.maximum,
    this.exclusiveMinimum = false,
    this.exclusiveMaximum = false,
    this.pattern,
    this.format,
    this.precision,
    this.scale,
  });

  /// These constraints, with each one that [override] has replaced by it.
  ConstraintIR mergedWith(ConstraintIR override) => ConstraintIR(
    minLength: override.minLength ?? minLength,
    maxLength: override.maxLength ?? maxLength,
    minItems: override.minItems ?? minItems,
    maxItems: override.maxItems ?? maxItems,
    minimum: override.minimum ?? minimum,
    maximum: override.maximum ?? maximum,
    exclusiveMinimum: override.minimum != null ? override.exclusiveMinimum : exclusiveMinimum,
    exclusiveMaximum: override.maximum != null ? override.exclusiveMaximum : exclusiveMaximum,
    pattern: override.pattern ?? pattern,
    format: override.format ?? format,
    precision: override.precision ?? precision,
    scale: override.scale ?? scale,
  );
}

/// One property of an object schema.
final class PropertyIR {
  final String wireName;
  final String dartName;
  final TypeIR type;

  /// Listed in the `required` of the schema; separate from [nullable].
  final bool required;

  /// `null` is a valid value: `type: [x, 'null']`, `anyOf: [x, {type: 'null'}]`, or `nullable: true` of OpenAPI 3.0.
  final bool nullable;

  /// Only in responses (`readOnly`): never sent.
  final bool readOnly;

  /// Only in requests (`writeOnly`): never received.
  final bool writeOnly;
  final ConstraintIR constraints;
  final String? description;

  const PropertyIR({
    required this.wireName,
    required this.dartName,
    required this.type,
    required this.required,
    required this.nullable,
    this.readOnly = false,
    this.writeOnly = false,
    this.constraints = ConstraintIR.none,
    this.description,
  });
}

/// A schema that becomes a Dart type of its own.
sealed class SchemaIR {
  /// The name under `components/schemas`, such as `Shipment`, or for an inline schema a name after where it is, such
  /// as `DecideShipmentDecision`.
  final String key;
  final String dartName;

  /// Where the schema is in its document.
  final String pointer;
  final String? description;

  const SchemaIR({
    required this.key,
    required this.dartName,
    required this.pointer,
    this.description,
  });
}

/// An object schema: a class with a property per property of the schema, those of its `allOf` included.
final class ObjectSchemaIR extends SchemaIR {
  final List<PropertyIR> properties;

  const ObjectSchemaIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.properties,
    super.description,
  });
}

/// One value of an [EnumSchemaIR].
final class EnumValueIR {
  final String wire;
  final String dartName;

  const EnumValueIR(
    this.wire,
    this.dartName,
  );
}

/// A string enum.
final class EnumSchemaIR extends SchemaIR {
  final List<EnumValueIR> values;

  /// A value that is not a member is kept, not rejected (K2.7): from the contract type the schema maps to.
  final bool extensible;

  const EnumSchemaIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.values,
    this.extensible = false,
    super.description,
  });
}

/// One variant of a [UnionSchemaIR]: the object schema [schema], told apart by the discriminator value [wire].
final class UnionVariantIR {
  final String wire;
  final String schema;
  final String dartName;

  const UnionVariantIR({
    required this.wire,
    required this.schema,
    required this.dartName,
  });
}

/// A `oneOf` of object schemas with a `discriminator` (K2.8): a sealed class with a case per variant.
final class UnionSchemaIR extends SchemaIR {
  final String discriminator;
  final List<UnionVariantIR> variants;

  const UnionSchemaIR({
    required super.key,
    required super.dartName,
    required super.pointer,
    required this.discriminator,
    required this.variants,
    super.description,
  });
}

/// One OpenAPI source the app calls (`sources.<name>`, contract: Sources and references).
final class ApiIR {
  /// The name under `sources`, such as `api`.
  final String source;

  /// Appended to every generated type name; empty when the app calls one source.
  final String suffix;

  /// The path of the first server URL, such as `/v2`; empty without one.
  final String basePath;

  /// The schemas that become a Dart type, by key, in the order of their keys: those that a mapping names, and those
  /// that they refer to.
  final Map<String, SchemaIR> schemas;

  const ApiIR({
    required this.source,
    required this.suffix,
    required this.basePath,
    this.schemas = const {},
  });

  @override
  String toString() => 'ApiIR($source, suffix: "$suffix", basePath: "$basePath", schemas: ${schemas.keys})';
}

/// Everything the renderers need of the contract.
final class ClientIR {
  /// `info.name` of the contract, such as `shipment`: names the API classes (`ShipmentApi`).
  final String name;

  /// The OpenAPI sources the app calls, in contract order.
  final List<ApiIR> apis;

  const ClientIR({
    required this.name,
    required this.apis,
  });
}
