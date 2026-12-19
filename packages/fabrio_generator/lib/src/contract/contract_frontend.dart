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
import '../pipeline/problem.dart';
import 'contract_terms.dart';
import 'contract_typing.dart';
import 'client_ir.dart';
import '../models/schema_reader.dart';

/// Reads what a client needs from a Rialto contract and the documents of its sources.
///
/// It does not validate: the `rialto` command line validates a contract and bundles it, and hands a generator the
/// result.
///
/// It reads what the contract format itself says: the name of the contract and the OpenAPI sources the app calls,
/// each with its suffix and base path. Of the domain and mapping profiles it reads the models of each source: the
/// schemas that `mappings` names, and those they refer to, typed by the contract. The sections of the other profiles
/// are left alone (K1.4) until the slice of each profile reads them; see [ClientIR].
///
/// Options, generator configuration outside the contract (K1.6):
/// - `sources`: the OpenAPI sources the app calls, comma-separated; default every source that is not deprecated;
/// - `<source>.suffix`: appended to its type names; required when the app calls several sources;
/// - `<source>.basePath`: the path before the operation paths; default the path of the first server URL.
final class ContractFrontend {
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

  ContractFrontend({
    required this.contract,
    required this.sources,
    required this.problems,
    this.options = const {},
  });

  ClientIR read() {
    final selected = _selectedSources();
    final apis = <ApiIR>[];
    // The directory of each source, contract/<snake case of its name>: aBC and aBc would share one.
    final directories = <String, String>{};
    for (final name in selected) {
      final directory = DartNaming.snake(name);
      if (directories[directory] case final other?) {
        problems.error(
          message: 'the sources "$other" and "$name" would both be generated into contract/$directory',
          pointer: '/${ContractKey.sources}/$name',
        );
        continue;
      }

      directories[directory] = name;
      if (_api(name, selected.length) case final api?) {
        apis.add(api);
      }
    }

    final name = contract.info.string(ContractKey.name) ?? defaultClientName;
    return ClientIR(name: name, apis: apis);
  }

  List<String> _selectedSources() {
    final openApi = <String, JsonObject>{};
    for (final name in contract.sources.keys) {
      final source = contract.sources.object(name);
      if (source.string(ContractKey.kind) == ContractValue.openApi) {
        openApi[name] = source;
      }
    }

    final option = options[GeneratorOption.sources];
    if (option == null) {
      return [
        for (final MapEntry(:key, :value) in openApi.entries)
          if (value.string(ContractKey.status) != ContractValue.deprecated) key,
      ];
    }

    final names = {
      for (final name in option.split(','))
        if (name.trim().isNotEmpty) name.trim(),
    };

    for (final name in names) {
      if (!openApi.containsKey(name)) {
        problems.error(
          message:
              'the option ${GeneratorOption.sources} names "$name", which is not an OpenAPI source of the contract',
          pointer: '/${ContractKey.sources}',
        );
      }
    }

    // In contract order, as the IR has them, whatever the order of the option; a name given twice is called once.
    return [
      for (final name in openApi.keys)
        if (names.contains(name)) name,
    ];
  }

  ApiIR? _api(String source, int count) {
    if (DartNaming.snake(source) == _reserved) {
      problems.error(
        message: 'a source named "$source" would overwrite contract/$_reserved.g.dart',
        pointer: '/${ContractKey.sources}/$source',
      );
      return null;
    }

    final loaded = sources.loaded[source];
    if (loaded is! LoadedSourceDocument) {
      problems.error(
        message: 'the OpenAPI source "$source" could not be read',
        pointer: '/${ContractKey.sources}/$source',
      );
      return null;
    }

    if (count > 1 && !options.containsKey(GeneratorOption.suffix(source))) {
      problems.error(
        message: 'the app calls several OpenAPI sources, so "$source" needs a suffix for its type names',
        pointer: '/${ContractKey.sources}/$source',
        hint:
            'set the option ${GeneratorOption.suffix(source)}, for example ${GeneratorOption.suffix(source)}=${DartNaming.pascal(source)}',
      );
      return null;
    }

    final suffix = options[GeneratorOption.suffix(source)] ?? '';
    if (!_suffix.hasMatch(suffix)) {
      problems.error(
        message: 'the suffix "$suffix" of "$source" cannot end the name of a Dart class',
        pointer: '/${ContractKey.sources}/$source',
        hint:
            'use letters, digits and _ only, for example ${GeneratorOption.suffix(source)}=${DartNaming.pascal(suffix)}',
      );
      return null;
    }

    final reader = SchemaReader(
      source: source,
      root: loaded.document.root,
      suffix: suffix,
      typing: ContractTyping(contract, source),
      problems: problems,
    );
    for (final mapping in contract.mappings.whereType<Mapping>()) {
      for (final side in [mapping.source, mapping.target]) {
        if (ContractTyping.schemaKey(source, side) case final key?) {
          reader.component(key);
        }
      }
    }

    return ApiIR(
      source: source,
      suffix: suffix,
      basePath: options[GeneratorOption.basePath(source)] ?? _basePath(loaded.document.root),
      schemas: reader.schemas,
    );
  }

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
