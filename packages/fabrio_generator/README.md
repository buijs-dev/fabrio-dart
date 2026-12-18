# Fabrio Generator

The client generator of Fabrio: in the end, the Dart client and Flutter views of a
[Rialto contract](https://github.com/buijs-dev/rialto-spec), on the runtime packages of Fabrio.

**Slice 1** generates the models of each OpenAPI source the app calls. The contract frontend reads a contract and
the documents of its sources into the client IR; the renderer turns the IR into Dart, on `fabrio_core`. A schema
becomes a model when a mapping of the contract names it, and so does each schema it refers to: the contract types
of those mappings type its properties more exactly than OpenAPI can (`decimal(8,3)`, `int64`, a description).

The generator does not validate. The `rialto` command line of
[rialto-jvm](https://github.com/buijs-dev/rialto-jvm) validates a contract and bundles it, and hands a generator the
result. The frontend reads it with `rialto_generator`, the generator library of
[rialto-dart](https://github.com/buijs-dev/rialto-dart).

## Use

`FabrioGenerator` runs every stage, and gives the files to write under the output directory, formatted:

```dart
final files = FabrioGenerator(contract: contract, sources: sources, problems: problems, options: options).generate();
```

It gives none when `problems` holds an error. The stages can also run one by one:

```dart
import 'package:fabrio_generator/fabrio_generator.dart';
import 'package:rialto_generator/rialto_generator.dart';

void main() {
  final read = readDocument('build/shipment.bundled.yaml');
  final readApi = readDocument('openapi.yaml');
  if (read is! ReadDocument || readApi is! ReadDocument) {
    [read, readApi].whereType<UnreadableDocument>().forEach(print);
    return;
  }

  final document = read.document;
  final sources = Sources({'api': DocumentSource(name: 'api', document: readApi.document)});
  final problems = Problems(document, sources);
  final ir = ContractFrontend(
    contract: Contract(document.root),
    sources: sources,
    problems: problems,
    options: {'sources': 'api'},
  ).read();
  print('${ir.name} calls ${ir.apis.map((api) => api.source).join(', ')}');
  problems.all.forEach(print);
}
```

`problems.all` holds what the frontend reports, located in the contract or in a source document. A contract that
arrives as JSON, without its document, takes `Problems.at(…)`, which locates a pointer by the caller.

| Option | Meaning | Default |
|---|---|---|
| `sources` | the OpenAPI sources the app calls, comma-separated | every OpenAPI source that is not deprecated |
| `<source>.suffix` | appended to the type names of a source | required with several sources |
| `<source>.basePath` | the path before the operation paths | the path of the source's first server |

Options are generator configuration, outside the contract (K1.6).

## What it generates

For a source `api`, under the output directory:

| File | Contents |
|---|---|
| `contract/api/models/<model>.g.dart` | a model: a class with `encode`, `decode`, `==`; an enum; or a sealed union |
| `contract/api/validation/<model>.g.dart` | `<Model>Validation`: the constraints of each property, for forms (C4.2) |
| `contract/api/models.g.dart`, `contract/api.g.dart` | the models of the source; the models and their validation |
| `contract/contract.g.dart` | every source |

## What is in slice 1, and what follows

`lib/src/`:

- `contract/ir.dart`: `ClientIR`, the contract's name and its APIs; `ApiIR`, one OpenAPI source and its models
  (`SchemaIR`);
- `contract/contract_frontend.dart`: the contract to the IR;
- `contract/schema_reader.dart`: the schemas of an OpenAPI document to models;
- `contract/contract_typing.dart`: what the contract types of `mappings` say about a schema;
- `render/contract_renderer.dart` and `render/dart_types.dart`: the IR to Dart;
- `render/generated_file.dart`: the files, their header, and `GeneratedFormatter`;
- `generator.dart`: `FabrioGenerator`, every stage in one call;
- `problems.dart`: what the generator reports, located in the contract or in one of its documents.

The cut follows the slices: the contract format in slice 0, the meaning of each profile in its own slice.

| Slice | Adds to the frontend and the IR |
|---|---|
| 2 | the operations with a REST binding, their parameters and security, and the error model; the models that only an operation reaches, and `Patch` models |
| 4 | lists: fields, filter and sort encodings, pagination, counts |
| 5 | lifecycles, preconditions, idempotency and batches |
| 6 | the auth client of the app (the option `clients`) |
| 7 | streams and event types |
| 8 | local operations; then the view planner and the renderers |
| 10 | the generator itself on `rialto_generator`: the manifest, `serveProtocol`, and problems as `RIALTO-G006` |

## Tests

```sh
dart test
```

`test/reference` compares the output with that of the generator that came before, for the Shipment example and
the conformance contract `client`; its `ratchet.yaml` lists the files that still differ, and why. `compile_test.dart`
analyzes the generated code of `test/fixtures/models` and of the reference cases against `fabrio_core`, and sends
the models of the fixture through JSON and back.
