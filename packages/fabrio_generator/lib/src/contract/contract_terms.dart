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

// Every key, value and word of the contract format, of its OpenAPI documents and of the options that the generator
// reads by or compares with is a constant here, so that each is written once. rialto_generator keeps its own terms
// internal, so the generator names those it reads itself.

/// The keys of the contract that the generator reads.
abstract final class ContractKey {
  // The sections of a contract.
  static const sources = 'sources';

  // The keys of `info`.
  static const name = 'name';

  // The keys of a source.
  static const kind = 'kind';
  static const status = 'status';

  // The keys of a property.
  static const description = 'description';
}

/// The values of the contract that the generator compares with.
abstract final class ContractValue {
  /// The kind of an OpenAPI source.
  static const openApi = 'openapi';

  /// The status of a source the app no longer calls by default.
  static const deprecated = 'deprecated';
}

/// The scalars of the contract type system (K2) that decide the Dart type of a property.
abstract final class ContractScalar {
  static const int32 = 'int32';
  static const int64 = 'int64';
  static const decimal = 'decimal';
  static const float64 = 'float64';
  static const date = 'date';
  static const localTime = 'localTime';
  static const instant = 'instant';
  static const offsetDateTime = 'offsetDateTime';
  static const zonedDateTime = 'zonedDateTime';
  static const localDateTime = 'localDateTime';
  static const duration = 'duration';
  static const period = 'period';
  static const json = 'json';
  static const uuid = 'uuid';
  static const bytes = 'bytes';
  static const binary = 'binary';
}

/// The keys of an OpenAPI document that the generator reads.
abstract final class OpenApiKey {
  static const servers = 'servers';
  static const url = 'url';

  // Where the schemas are.
  static const components = 'components';
  static const schemas = 'schemas';

  // The keys of a schema.
  static const ref = r'$ref';
  static const type = 'type';
  static const format = 'format';
  static const contentMediaType = 'contentMediaType';
  static const description = 'description';
  static const nullable = 'nullable';
  static const readOnly = 'readOnly';
  static const writeOnly = 'writeOnly';
  static const enumValues = 'enum';
  static const properties = 'properties';
  static const required = 'required';
  static const additionalProperties = 'additionalProperties';
  static const items = 'items';
  static const uniqueItems = 'uniqueItems';
  static const allOf = 'allOf';
  static const oneOf = 'oneOf';
  static const anyOf = 'anyOf';
  static const discriminator = 'discriminator';
  static const propertyName = 'propertyName';
  static const mapping = 'mapping';

  // The validation keywords of a schema.
  static const minLength = 'minLength';
  static const maxLength = 'maxLength';
  static const minItems = 'minItems';
  static const maxItems = 'maxItems';
  static const minimum = 'minimum';
  static const maximum = 'maximum';
  static const exclusiveMinimum = 'exclusiveMinimum';
  static const exclusiveMaximum = 'exclusiveMaximum';
  static const pattern = 'pattern';
}

/// The values of an OpenAPI document that the generator compares with.
abstract final class OpenApiValue {
  // The types of a schema.
  static const object = 'object';
  static const array = 'array';
  static const string = 'string';
  static const integer = 'integer';
  static const number = 'number';
  static const boolean = 'boolean';
  static const nullType = 'null';

  // The formats of a schema.
  static const int32 = 'int32';
  static const int64 = 'int64';
  static const float = 'float';
  static const double = 'double';
  static const decimal = 'decimal';
  static const uuid = 'uuid';
  static const date = 'date';
  static const time = 'time';
  static const timeLocal = 'time-local';
  static const dateTime = 'date-time';
  static const dateTimeLocal = 'date-time-local';
  static const duration = 'duration';
  static const email = 'email';
  static const uri = 'uri';
  static const uriReference = 'uri-reference';
  static const byte = 'byte';
  static const binary = 'binary';
  static const password = 'password';

  /// The pointer to a schema under `components/schemas`, without its name.
  static const schemaPointer = '/${OpenApiKey.components}/${OpenApiKey.schemas}/';
}

/// The options of the generator, its configuration outside the contract (K1.6).
abstract final class GeneratorOption {
  /// The OpenAPI sources the app calls, comma-separated.
  static const sources = 'sources';

  /// Appended to the type names of a source: `<source>.suffix`.
  static String suffix(String source) => '$source.suffix';

  /// The path before the operation paths of a source: `<source>.basePath`.
  static String basePath(String source) => '$source.basePath';

  /// How a property of a schema gets its name: `<source>.propertyNaming`.
  static String propertyNaming(String source) => '$source.propertyNaming';

  /// The names of single properties, `<name in the schema>=<name in Dart>`, comma-separated: `<source>.nameMappings`.
  static String nameMappings(String source) => '$source.nameMappings';
}

/// The name of a client whose contract has no `info.name`.
const defaultClientName = 'app';
