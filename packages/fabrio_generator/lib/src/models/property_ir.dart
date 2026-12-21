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

import 'type_ir.dart';

/// The validation keywords of a schema. A property that refers to an alias, such as `ShipmentId`, takes the keywords
/// of the alias, and its own win.
final class PropertyConstraintIR {
  static const none = PropertyConstraintIR();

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

  const PropertyConstraintIR({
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

  /// These constraints, with each one that [override] has replaced by it. A bound of [override] comes with its own
  /// flag; a flag of OpenAPI 3.0 without a bound makes the bound of these exclusive.
  PropertyConstraintIR mergedWith(PropertyConstraintIR override) => PropertyConstraintIR(
    minLength: override.minLength ?? minLength,
    maxLength: override.maxLength ?? maxLength,
    minItems: override.minItems ?? minItems,
    maxItems: override.maxItems ?? maxItems,
    minimum: override.minimum ?? minimum,
    maximum: override.maximum ?? maximum,
    exclusiveMinimum: override.minimum != null
        ? override.exclusiveMinimum
        : exclusiveMinimum || override.exclusiveMinimum,
    exclusiveMaximum: override.maximum != null
        ? override.exclusiveMaximum
        : exclusiveMaximum || override.exclusiveMaximum,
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
  final PropertyConstraintIR constraints;
  final String? description;

  const PropertyIR({
    required this.wireName,
    required this.dartName,
    required this.type,
    required this.required,
    required this.nullable,
    this.readOnly = false,
    this.writeOnly = false,
    this.constraints = PropertyConstraintIR.none,
    this.description,
  });
}
