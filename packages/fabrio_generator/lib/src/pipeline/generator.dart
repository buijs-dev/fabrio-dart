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

import '../contract/contract_frontend.dart';
import '../contract/client_ir.dart';
import 'problem.dart';
import '../contract/contract_renderer.dart';
import '../emit/generated_file.dart';

/// The client generator: a contract that the `rialto` command line has validated and bundled, and the documents of
/// its sources, to formatted Dart files.
///
/// It reads the contract into the [ClientIR], renders the files of each part, and formats them. It renders nothing
/// when [problems] holds an error after reading: that error says what the contract asks that the generator cannot
/// generate.
final class FabrioGenerator {
  final Contract contract;
  final Sources sources;
  final Problems problems;

  /// The options of the generator (K1.6), as [ContractFrontend] reads them.
  final Map<String, String> options;
  final GeneratedFormatter formatter;

  FabrioGenerator({
    required this.contract,
    required this.sources,
    required this.problems,
    this.options = const {},
    GeneratedFormatter? formatter,
  }) : formatter = formatter ?? GeneratedFormatter();

  /// The generated files; none when the contract asks what the generator cannot generate.
  List<GeneratedFile> generate() {
    final client = ContractFrontend(contract: contract, sources: sources, problems: problems, options: options).read();
    if (problems.hasErrors) {
      return const [];
    }

    return formatter.formatAll(ContractRenderer(client).render());
  }
}
