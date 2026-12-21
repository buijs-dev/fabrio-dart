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

import 'dart:io';

import 'package:rialto_generator/rialto_generator.dart';
import 'package:fabrio_generator/src/contract/client_ir.dart';
import 'package:fabrio_generator/src/contract/contract_frontend.dart';
import 'package:fabrio_generator/src/emit/generated_file.dart';
import 'package:fabrio_generator/src/pipeline/generator.dart';
import 'package:fabrio_generator/src/pipeline/problem.dart';

/// The document in [file], or in [text] under that name; a fixture that cannot be read fails the test.
LocatedDocument document(String file, {String? text}) => switch (readDocument(file, text: text)) {
  DocumentResultRead(:final document) => document,
  final DocumentResultUnreadable fault => throw StateError('$fault'),
};

/// A contract as the `rialto` command line hands it to a generator: the bundled contract [file], and the document of
/// each OpenAPI source next to it.
typedef Loaded = ({Contract contract, Sources sources, Problems problems});

/// Loads the contract [file] and the documents of its OpenAPI sources.
Loaded load(String file) {
  final contractDocument = document(file);
  final contract = Contract(contractDocument.root);
  final directory = File(file).parent.path;
  final sources = Sources({
    for (final name in contract.sources.keys)
      if (contract.sources.object(name).string('kind') == 'openapi')
        name: LoadedSourceDocument(
          name: name,
          document: document('$directory/${contract.sources.object(name).string('path')}'),
        ),
  });
  return (contract: contract, sources: sources, problems: Problems(contractDocument, sources));
}

/// The files that the generator generates of the contract [file] with [options], and its problems.
({List<GeneratedFile> files, List<Problem> problems}) generate(String file, [Map<String, String> options = const {}]) {
  final (:contract, :sources, :problems) = load(file);
  final files = FabrioGenerator(contract: contract, sources: sources, problems: problems, options: options).generate();
  return (files: files, problems: problems.all);
}

/// The head of a contract with one OpenAPI source, `api`, for [readText].
const contractHead = '''
rialto: "1.0.0"
info: {name: models, version: 1.0.0}
sources:
  api: {kind: openapi, path: openapi.yaml, version: 1.0.0, status: current}
''';

/// Reads the contract [contract], which [contractHead] starts, with the OpenAPI document [openApi] as its source
/// `api`: the client IR, and the problems of the frontend.
({ClientIR ir, List<Problem> problems}) readText(
  String contract,
  String openApi, [
  Map<String, String> options = const {},
]) {
  final contractDocument = document('models.rialto.yaml', text: '$contractHead$contract');
  final sources = Sources({
    'api': LoadedSourceDocument(
      name: 'api',
      document: document('openapi.yaml', text: openApi),
    ),
  });
  final problems = Problems(contractDocument, sources);
  final ir = ContractFrontend(
    contract: Contract(contractDocument.root),
    sources: sources,
    problems: problems,
    options: options,
  ).read();
  return (ir: ir, problems: problems.all);
}
