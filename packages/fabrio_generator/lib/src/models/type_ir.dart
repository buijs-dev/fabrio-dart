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

/// The Dart type of a property, before it is rendered.
sealed class TypeIR {
  const TypeIR();
}

/// The scalars of the contract type system as OpenAPI writes them; `format`, or the contract type a mapping gives,
/// decides between them.
enum TypeScalarKind {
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

  /// `format: time-local`, or the contract type `localTime`: a time of day without an offset (K2.4).
  localTime,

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

final class TypeScalarIR extends TypeIR {
  final TypeScalarKind kind;

  /// An `int64` or `decimal` that OpenAPI sends as a string (`type: string`), not as a number.
  final bool string;

  /// The digits of a `decimal(p,s)` of the contract, which its codec holds it to as to its type (K2.2); null for any
  /// other scalar.
  final int? precision;
  final int? scale;

  /// A string with `format: password`: a value that fails is not shown.
  final bool secret;

  const TypeScalarIR(
    this.kind, {
    this.string = false,
    this.precision,
    this.scale,
    this.secret = false,
  });

  @override
  bool operator ==(Object other) =>
      other is TypeScalarIR &&
      other.kind == kind &&
      other.string == string &&
      other.precision == precision &&
      other.scale == scale &&
      other.secret == secret;

  @override
  int get hashCode => Object.hash(kind, string, precision, scale, secret);

  @override
  String toString() => [
    if (precision != null && scale != null) '${kind.name}($precision,$scale)' else kind.name,
    if (string) 'as string',
    if (secret) 'secret',
  ].join(' ');
}

/// A model, enum or union, by its key in [ApiIR.schemas].
final class TypeRefIR extends TypeIR {
  final String schema;

  const TypeRefIR(this.schema);

  @override
  bool operator ==(Object other) => other is TypeRefIR && other.schema == schema;

  @override
  int get hashCode => schema.hashCode;

  @override
  String toString() => 'ref($schema)';
}

/// An array; [unique] for `uniqueItems: true`.
final class TypeListIR extends TypeIR {
  final TypeIR item;
  final bool unique;

  const TypeListIR(
    this.item, {
    this.unique = false,
  });

  @override
  bool operator ==(Object other) => other is TypeListIR && other.item == item && other.unique == unique;

  @override
  int get hashCode => Object.hash(item, unique);

  @override
  String toString() => '${unique ? 'set' : 'list'}<$item>';
}

/// A JSON object used as a map; [value] is null for a free-form object (`additionalProperties: true`).
final class TypeMapIR extends TypeIR {
  final TypeIR? value;

  const TypeMapIR(this.value);

  @override
  bool operator ==(Object other) => other is TypeMapIR && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'map<${value ?? 'json'}>';
}
