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
import 'contract_frontend_api.dart';
import 'contract_terms.dart';
import 'client_ir.dart';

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
      final api = ContractFrontendApi(
        contract: contract,
        sources: sources,
        problems: problems,
        options: options,
        source: name,
        count: selected.length,
      ).read();
      if (api != null) {
        apis.add(api);
      }
    }

    final name = contract.info.string(ContractKey.name) ?? defaultClientName;
    return ClientIR(name: name, apis: apis);
  }

  List<String> _selectedSources() {
    final openApi = _openApiSources();
    final option = options[GeneratorOption.sources];
    if (option == null) {
      return [
        for (final MapEntry(:key, :value) in openApi.entries)
          if (value.string(ContractKey.status) != ContractValue.deprecated) key,
      ];
    }

    final names = _namedSources(option, openApi.keys);
    // In contract order, as the IR has them, whatever the order of the option; a name given twice is called once.
    return [
      for (final name in openApi.keys)
        if (names.contains(name)) name,
    ];
  }

  /// The OpenAPI sources of the contract, by name.
  Map<String, JsonObject> _openApiSources() => {
    for (final name in contract.sources.keys)
      if (contract.sources.object(name) case final source when source.string(ContractKey.kind) == ContractValue.openApi)
        name: source,
  };

  /// The names in the option [option], each once; a name that is none of [openApi] fails.
  Set<String> _namedSources(String option, Iterable<String> openApi) {
    final names = {
      for (final name in option.split(','))
        if (name.trim().isNotEmpty) name.trim(),
    };

    for (final name in names.where((name) => !openApi.contains(name))) {
      problems.error(
        message: 'the option ${GeneratorOption.sources} names "$name", which is not an OpenAPI source of the contract',
        pointer: '/${ContractKey.sources}',
      );
    }

    return names;
  }
}
