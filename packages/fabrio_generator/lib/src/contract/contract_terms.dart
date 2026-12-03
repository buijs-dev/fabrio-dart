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
abstract final class Key {
  // The sections of a contract.
  static const sources = 'sources';

  // The keys of `info`.
  static const name = 'name';

  // The keys of a source.
  static const kind = 'kind';
  static const status = 'status';
}

/// The values of the contract that the generator compares with.
abstract final class Value {
  /// The kind of an OpenAPI source.
  static const openApi = 'openapi';

  /// The status of a source the app no longer calls by default.
  static const deprecated = 'deprecated';
}

/// The keys of an OpenAPI document that the generator reads.
abstract final class OpenApiKey {
  static const servers = 'servers';
  static const url = 'url';
}

/// The options of the generator, its configuration outside the contract (K1.6).
abstract final class Option {
  /// The OpenAPI sources the app calls, comma-separated.
  static const sources = 'sources';

  /// Appended to the type names of a source: `<source>.suffix`.
  static String suffix(String source) => '$source.suffix';

  /// The path before the operation paths of a source: `<source>.basePath`.
  static String basePath(String source) => '$source.basePath';
}

/// The name of a client whose contract has no `info.name`.
const defaultClientName = 'app';
