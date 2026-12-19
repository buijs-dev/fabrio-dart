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
import 'package:test/test.dart';
import 'package:fabrio_generator/src/contract/client_ir.dart';
import 'package:fabrio_generator/src/contract/contract_frontend.dart';
import 'package:fabrio_generator/src/pipeline/problem.dart';

import '../documents.dart';

const fixtures = 'test/fixtures';
const sourcesContract = '$fixtures/sources/sources.rialto.yaml';

/// Reads the bundled contract [file] and the documents of its sources next to it, as the `rialto` command line hands
/// them to a generator, with [options].
({ClientIR ir, List<Problem> problems}) read(String file, [Map<String, String> options = const {}]) {
  final contractDocument = document(file);
  final contract = Contract(contractDocument.root);
  final directory = File(file).parent.path;
  final sources = Sources({
    for (final name in contract.sources.keys)
      name: LoadedSourceDocument(
        name: name,
        document: document('$directory/${contract.sources.object(name).string('path')}'),
      ),
  });
  final problems = Problems(contractDocument, sources);
  final ir = ContractFrontend(contract: contract, sources: sources, problems: problems, options: options).read();
  return (ir: ir, problems: problems.all);
}

/// The source, suffix and base path of each of [apis], in their order.
List<(String, String, String)> summary(List<ApiIR> apis) => [
  for (final api in apis) (api.source, api.suffix, api.basePath),
];

void main() {
  test('the name of the contract, and the current OpenAPI source only', () {
    final (:ir, :problems) = read(sourcesContract);
    expect(problems, isEmpty);
    expect(ir.name, 'shipment');
    // apiV1 is deprecated, and events is no OpenAPI source.
    expect(summary(ir.apis), [('api', '', '/v2')]);
  });

  test('a contract without sources is a client of no API', () {
    final (:ir, :problems) = read('$fixtures/minimal/minimal.rialto.yaml');
    expect(problems, isEmpty);
    expect(ir.name, 'minimal');
    expect(ir.apis, isEmpty);
  });

  group('options (K1.6)', () {
    test('sources selects the OpenAPI sources the app calls, deprecated ones too', () {
      final (:ir, :problems) = read(sourcesContract, const {'sources': 'apiV1'});
      expect(problems, isEmpty);
      expect(summary(ir.apis), [('apiV1', '', '/v1')]);
    });

    test('several sources need a suffix each', () {
      final missing = read(sourcesContract, const {'sources': 'api, apiV1'});
      expect(missing.ir.apis, isEmpty);
      expect(missing.problems.map((p) => p.message), everyElement(contains('needs a suffix')));
      expect(missing.problems.map((p) => p.hint), ['set the option api.suffix, for example api.suffix=Api', anything]);
      expect(missing.problems.map((p) => p.location.pointer), ['/sources/api', '/sources/apiV1']);
      expect(missing.problems.first.location.line, 5);

      final both = read(sourcesContract, const {'sources': 'api,apiV1', 'api.suffix': 'V2', 'apiV1.suffix': 'V1'});
      expect(both.problems, isEmpty);
      expect(summary(both.ir.apis), [('api', 'V2', '/v2'), ('apiV1', 'V1', '/v1')]);
    });

    test('basePath replaces the path of the first server', () {
      final (:ir, :problems) = read(sourcesContract, const {'api.basePath': ''});
      expect(problems, isEmpty);
      expect(ir.apis.single.basePath, '');
    });

    test('sources keeps the order of the contract, and calls a source named twice once', () {
      final (:ir, :problems) = read(sourcesContract, const {
        'sources': 'apiV1, api ,apiV1',
        'api.suffix': 'V2',
        'apiV1.suffix': 'V1',
      });
      expect(problems, isEmpty);
      expect(ir.apis.map((api) => api.source), ['api', 'apiV1']);

      final once = read(sourcesContract, const {'sources': 'api,api'});
      expect(once.problems, isEmpty);
      expect(summary(once.ir.apis), [('api', '', '/v2')]);
    });

    test('sources without a name calls no source', () {
      for (final option in ['', ' , ']) {
        final (:ir, :problems) = read(sourcesContract, {'sources': option});
        expect(problems, isEmpty);
        expect(ir.apis, isEmpty);
      }
    });

    test('a single source takes a suffix too', () {
      final (:ir, :problems) = read(sourcesContract, const {'api.suffix': 'Shipment'});
      expect(problems, isEmpty);
      expect(ir.apis.single.suffix, 'Shipment');
    });

    test('a suffix that cannot end the name of a class fails', () {
      for (final suffix in ['v2-beta', 'V 2', r'V$2']) {
        final (:ir, :problems) = read(sourcesContract, {'api.suffix': suffix});
        expect(ir.apis, isEmpty, reason: suffix);
        expect(problems.map((p) => p.message), [contains('cannot end the name of a Dart class')], reason: suffix);
        expect(problems.single.location.pointer, '/sources/api');
      }

      expect(read(sourcesContract, const {'api.suffix': 'V2_beta'}).problems, isEmpty);
    });

    test('options the frontend does not read are left to the other stages, also those of a source not called', () {
      final (:ir, :problems) = read(sourcesContract, const {
        'package': 'shipment_client',
        'apiV1.suffix': 'V1',
        'apiV1.basePath': '/old',
        'events.suffix': 'Events',
      });
      expect(problems, isEmpty);
      expect(summary(ir.apis), [('api', '', '/v2')]);
    });

    test('a source that is unknown or no OpenAPI source is reported', () {
      final (:ir, :problems) = read(sourcesContract, const {'sources': 'nope,events'});
      expect(ir.apis, isEmpty);
      expect(problems.map((p) => p.message), [contains('"nope"'), contains('"events"')]);
      expect(problems.every((p) => p.severity == ProblemSeverity.error), isTrue);
      expect(problems.map((p) => p.location.pointer), everyElement('/sources'));
      expect(problems.first.location.line, 4);
    });

    test('a known source is still called next to an unknown one', () {
      final (:ir, :problems) = read(sourcesContract, const {'sources': 'api,nope'});
      expect(problems.single.message, contains('"nope"'));
      expect(ir.apis.map((api) => api.source), ['api']);
    });
  });

  group('the base path, from the first server URL', () {
    String basePath(String servers) {
      final openApi = document('openapi.yaml', text: 'openapi: 3.1.0\n$servers\npaths: {}\n');
      final sources = Sources({'api': LoadedSourceDocument(name: 'api', document: openApi)});
      final contract = Contract(
        const JsonObject({
          'rialto': '1.0.0',
          'info': {'name': 'json', 'version': '1.0.0'},
          'sources': {
            'api': {'kind': 'openapi', 'path': 'openapi.yaml', 'version': '1.0.0', 'status': 'current'},
          },
        }),
      );
      final problems = Problems.at((pointer) => Location(file: pointer), sources);
      final ir = ContractFrontend(contract: contract, sources: sources, problems: problems).read();
      expect(problems.all, isEmpty);
      return ir.apis.single.basePath;
    }

    test('is the path of that URL, without a trailing slash', () {
      expect(basePath('servers: [{url: "https://a.invalid/v2/"}, {url: "https://b.invalid/v3"}]'), '/v2');
      expect(basePath('servers: [{url: "https://a.invalid/api/v2"}]'), '/api/v2');
      expect(basePath('servers: [{url: /v4}]'), '/v4');
    });

    test('is empty for a URL without a path, without servers, or for a server without a URL', () {
      expect(basePath('servers: [{url: "https://a.invalid"}]'), '');
      expect(basePath('servers: [{url: "https://a.invalid/"}]'), '');
      expect(basePath('servers: []'), '');
      expect(basePath('servers: [{description: none}]'), '');
      expect(basePath('info: {title: no servers, version: 1.0.0}'), '');
    });
  });

  test('without info.name, which only a contract that skipped validation lacks, the client is named app', () {
    final contract = Contract(
      const JsonObject({
        'rialto': '1.0.0',
        'info': {'version': '1.0.0'},
      }),
    );
    const sources = Sources({});
    expect(
      ContractFrontend(
        contract: contract,
        sources: sources,
        problems: Problems.at((pointer) => Location(file: pointer), sources),
      ).read().name,
      'app',
    );
  });

  test('a contract that arrives as JSON reads the same, located by the caller', () {
    final openApi = document('$fixtures/sources/openapi-v1.yaml');
    final contract = Contract(
      const JsonObject({
        'rialto': '1.0.0',
        'info': {'name': 'json', 'version': '1.0.0'},
        'sources': {
          'api': {'kind': 'openapi', 'path': 'openapi.yaml', 'version': '1.0.0', 'status': 'current'},
          'gone': {'kind': 'openapi', 'path': 'gone.yaml', 'version': '1.0.0', 'status': 'current'},
        },
      }),
    );
    final sources = Sources({'api': LoadedSourceDocument(name: 'api', document: openApi)});
    final problems = Problems.at((pointer) => Location(file: 'contract.json', pointer: pointer), sources);
    final ir = ContractFrontend(
      contract: contract,
      sources: sources,
      problems: problems,
      options: const {'sources': 'gone'},
    ).read();
    expect(ir.name, 'json');
    expect(ir.apis, isEmpty);
    expect(problems.hasErrors, isTrue);
    expect(problems.all.single.message, 'the OpenAPI source "gone" could not be read');
    expect(problems.all.single.location.toString(), 'contract.json #/sources/gone');

    final api = ContractFrontend(
      contract: contract,
      sources: sources,
      problems: Problems.at((pointer) => Location(file: pointer), sources),
      options: const {'sources': 'api'},
    ).read();
    expect(summary(api.apis), [('api', '', '/v1')]);
  });

  test('a source named contract, in any case, would overwrite the file of the whole contract', () {
    for (final name in ['contract', 'Contract']) {
      final contract = document(
        'm.rialto.yaml',
        text:
            '''
rialto: "1.0.0"
info: {name: models, version: 1.0.0}
sources:
  $name: {kind: openapi, path: openapi.yaml, version: 1.0.0, status: current}
''',
      );
      final sources = Sources({});
      final problems = Problems(contract, sources);
      final ir = ContractFrontend(contract: Contract(contract.root), sources: sources, problems: problems).read();
      expect(ir.apis, isEmpty);
      expect(problems.all.single.message, 'a source named "$name" would overwrite contract/contract.g.dart');
      expect(problems.all.single.location.pointer, '/sources/$name');
    }
  });

  test('two sources that would share a directory fail at the second', () {
    final contract = document(
      'm.rialto.yaml',
      text: '''
rialto: "1.0.0"
info: {name: models, version: 1.0.0}
sources:
  aBC: {kind: openapi, path: openapi.yaml, version: 1.0.0, status: current}
  aBc: {kind: openapi, path: openapi.yaml, version: 1.0.0, status: current}
  abc: {kind: openapi, path: openapi.yaml, version: 1.0.0, status: current}
''',
    );
    final sources = Sources({});
    final problems = Problems(contract, sources);
    ContractFrontend(contract: Contract(contract.root), sources: sources, problems: problems).read();
    final shared = [
      for (final problem in problems.all)
        if (problem.message.contains('would both be generated')) (problem.location.pointer, problem.message),
    ];
    expect(shared, [('/sources/aBc', 'the sources "aBC" and "aBc" would both be generated into contract/a_bc')]);
  });
}
