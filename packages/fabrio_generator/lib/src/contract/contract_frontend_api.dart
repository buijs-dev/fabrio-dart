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

import 'package:rialto_generator/rialto_generator.dart';

import '../emit/dart_naming.dart';
import '../models/property_naming.dart';
import '../models/schema_ir.dart';
import '../models/schema_reader.dart';
import '../pipeline/problem.dart';
import 'client_ir.dart';
import 'contract_frontend.dart';
import 'contract_terms.dart';
import 'contract_typing.dart';

/// Reads the client of one OpenAPI source that the app calls, for [ContractFrontend]: its suffix, its base path and
/// its models. A source that would overwrite the file of another, that could not be read, or whose suffix is missing
/// or cannot end a class name fails, and has no client.
final class ContractFrontendApi {
  /// The name of the file that exports the client of every source, `contract/contract.g.dart`, which a source of that
  /// name would overwrite with its own.
  static const _reserved = 'contract';

  /// What a suffix may hold: it ends the name of a class, and a `$` would start an interpolation in a string of it.
  static final _suffix = RegExp(r'^[A-Za-z0-9_]*$');

  /// A contract that is validated and bundled.
  final Contract contract;
  final Sources sources;
  final Problems problems;
  final Map<String, String> options;

  /// The name of the source in the contract.
  final String source;

  /// How many sources the app calls; when several, each needs a suffix.
  final int count;

  ContractFrontendApi({
    required this.contract,
    required this.sources,
    required this.problems,
    required this.options,
    required this.source,
    required this.count,
  });

  /// The client of the source, or null when it fails.
  ApiIR? read() {
    if (!_hasOwnDirectory()) {
      return null;
    }

    final loaded = _document();
    final suffix = loaded == null ? null : _validSuffix();
    if (loaded == null || suffix == null) {
      return null;
    }

    final root = loaded.document.root;
    final naming = _naming();
    final mappings = _nameMappings(root);
    if (naming == null || mappings == null) {
      return null;
    }

    return ApiIR(
      source: source,
      suffix: suffix,
      basePath: options[GeneratorOption.basePath(source)] ?? _basePath(root),
      schemas: _schemas(root, suffix, PropertyNames(naming: naming, mappings: mappings)),
    );
  }

  /// Whether the source is generated into a directory of its own, not over the file that exports every client.
  bool _hasOwnDirectory() {
    if (DartNaming.snake(source) != _reserved) {
      return true;
    }

    problems.error(
      message: 'a source named "$source" would overwrite contract/$_reserved.g.dart',
      pointer: _pointer,
    );
    return false;
  }

  /// The OpenAPI document of the source, or null when it could not be read.
  LoadedSourceDocument? _document() {
    if (sources.loaded[source] case final LoadedSourceDocument loaded) {
      return loaded;
    }

    problems.error(
      message: 'the OpenAPI source "$source" could not be read',
      pointer: _pointer,
    );
    return null;
  }

  /// The suffix of the type names of the source; null when it is missing while the app calls several sources, or
  /// when it cannot end the name of a Dart class.
  String? _validSuffix() {
    final option = GeneratorOption.suffix(source);
    if (count > 1 && !options.containsKey(option)) {
      problems.error(
        message: 'the app calls several OpenAPI sources, so "$source" needs a suffix for its type names',
        pointer: _pointer,
        hint: 'set the option $option, for example $option=${DartNaming.pascal(source)}',
      );
      return null;
    }

    final suffix = options[option] ?? '';
    if (!_suffix.hasMatch(suffix)) {
      problems.error(
        message: 'the suffix "$suffix" of "$source" cannot end the name of a Dart class',
        pointer: _pointer,
        hint: 'use letters, digits and _ only, for example $option=${DartNaming.pascal(suffix)}',
      );
      return null;
    }

    return suffix;
  }

  /// How the properties of the source get their names, or null when the option has another value.
  PropertyNaming? _naming() {
    final option = GeneratorOption.propertyNaming(source);
    final value = options[option];
    if (value == null) {
      return PropertyNaming.camelCase;
    }

    for (final naming in PropertyNaming.values) {
      if (naming.option == value) {
        return naming;
      }
    }

    problems.error(
      message: 'the option $option has the unknown value "$value"',
      pointer: _pointer,
      hint: 'choose one of: ${PropertyNaming.values.map((naming) => naming.option).join(', ')}',
    );
    return null;
  }

  /// The Dart name of each property that the option names, or null when a pair has no two names, or names a property
  /// that no schema of [root] has. The last `=` of a pair separates its names.
  Map<String, String>? _nameMappings(JsonObject root) {
    final option = GeneratorOption.nameMappings(source);
    final pairs = (options[option] ?? '').split(',').map((pair) => pair.trim()).where((pair) => pair.isNotEmpty);
    final known = pairs.isEmpty ? const <String>{} : root.values.expand(_propertyNames).toSet();
    final names = <String, String>{};
    for (final pair in pairs) {
      final at = pair.lastIndexOf('=');
      if (at < 1 || at == pair.length - 1) {
        problems.error(
          message: 'the option $option has "$pair", which is not of the form <name in the schema>=<name in Dart>',
          pointer: _pointer,
        );
        return null;
      }

      final wire = pair.substring(0, at);
      if (!known.contains(wire)) {
        problems.error(
          message: 'the option $option names "$wire", which is no property of a schema',
          pointer: _pointer,
        );
        return null;
      }

      names[wire] = pair.substring(at + 1);
    }

    return names;
  }

  /// The names of the properties of every schema in [node], at any depth.
  static Iterable<String> _propertyNames(Object? node) sync* {
    if (node is List<Object?>) {
      yield* node.expand(_propertyNames);
    } else if (node is Map<String, Object?>) {
      if (node[OpenApiKey.properties] case final Map<String, Object?> properties) {
        yield* properties.keys;
      }

      yield* node.values.expand(_propertyNames);
    }
  }

  /// The models of the source, whose document has the root [root], with [suffix] after their names: the schemas that
  /// `mappings` names, and those they refer to. [names] gives the names of their properties.
  Map<String, SchemaIR> _schemas(JsonObject root, String suffix, PropertyNames names) {
    final reader = SchemaReader(
      source: source,
      root: root,
      suffix: suffix,
      typing: ContractTyping(contract, source),
      names: names,
      problems: problems,
    );
    final sides = [
      for (final mapping in contract.mappings.whereType<Mapping>()) ...[mapping.source, mapping.target],
    ];
    for (final key in sides.map((side) => ContractTyping.schemaKey(source, side)).nonNulls) {
      reader.component(key);
    }

    return reader.schemas;
  }

  /// Where the source is in the contract.
  String get _pointer => '/${ContractKey.sources}/$source';

  static String _basePath(JsonObject root) {
    final servers = root.list(OpenApiKey.servers);
    final first = servers.isEmpty ? null : servers.first;
    if (first is! Map<String, Object?>) {
      return '';
    }

    final path = Uri.tryParse(JsonObject(first).string(OpenApiKey.url) ?? '')?.path ?? '';
    return path.endsWith('/') ? path.substring(0, path.length - 1) : path;
  }
}
