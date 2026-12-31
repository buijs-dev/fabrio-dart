# Fabrio Generator
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/fabrio-dart?color=black)](https://github.com/buijs-dev/fabrio-dart/blob/main/LICENSE)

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

It gives none when `problems` holds an error. `problems.all` then holds what the generator reports, located in the
contract or in a source document; a contract that arrives as JSON, without its document, takes `Problems.at(…)`, which
locates a pointer by the caller. The stages themselves (frontend, IR, renderers) are internal.

| Option | Meaning | Default |
|---|---|---|
| `sources` | the OpenAPI sources the app calls, comma-separated | every OpenAPI source that is not deprecated |
| `<source>.suffix` | appended to the type names of a source | required with several sources |
| `<source>.basePath` | the path before the operation paths | the path of the source's first server |
| `<source>.propertyNaming` | how a property gets its name in Dart: `camelCase`, `snake_case` or `original` | `camelCase` |
| `<source>.nameMappings` | the Dart names of single properties, comma-separated, such as `$type=kind,first-name=givenName` | none |

Options are generator configuration, outside the contract (K1.6).

### The name of a property

An OpenAPI document may use names that Dart does not have. `propertyNaming` decides what they become:

| In the document | `camelCase` | `snake_case` | `original` |
|---|---|---|---|
| `first-name` | `firstName` | `first_name` | an error |
| `address.city` | `addressCity` | `address_city` | an error |
| `$type` | `dollarType` | `dollar_type` | `$type` |
| `@id` | `atId` | `at_id` | an error |

The default follows OpenAPI Generator for Kotlin, so that both generators of Fabrio give one name: a `.`, `-`, `/`, `:` or
space separates two words, and another character gives its own name. A name in `nameMappings` wins over every strategy. A
reserved name, such as `switch`, gets a `$` after it, and so does the second of two properties with one name.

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

- `contract/`: the contract and the client as a whole:
  - `client_ir.dart`: `ClientIR`, the contract's name and its APIs; `ApiIR`, one OpenAPI source and its models;
  - `contract_frontend.dart`: the contract to the IR;
  - `contract_typing.dart`: what the contract types of `mappings` say about a schema;
  - `contract_terms.dart`: the keys, values and options that the generator reads (`ContractKey`, `OpenApiKey`, …);
  - `contract_renderer.dart`: the files of the client and the libraries that export them;
- `models/`: the models of a source (slice 1):
  - `schema_ir.dart`, `property_ir.dart`, `type_ir.dart`: `SchemaIR`, `PropertyIR` and `TypeIR`, each with its variants
    under its own prefix (`SchemaObjectIR`, `PropertyConstraintIR`, `TypeScalarIR`);
  - `property_naming.dart`: the Dart name of a property, by the options of its source;
  - `schema_reader.dart`: the schemas of an OpenAPI document to models;
  - `model_renderer.dart` and `model_types.dart`: a model and its validation in Dart, and the Dart type, encoder and
    decoder of each property;
- `emit/`: what every file needs: `generated_file.dart` (the files, their header, `GeneratedFormatter`),
  `formatter_paths.dart` and `dart_naming.dart` (Dart identifiers and literals);
- `pipeline/`: `generator.dart` (`FabrioGenerator`, every stage in one call) and `problem.dart` (what the generator
  reports, located in the contract or in one of its documents).

`lib/fabrio_generator.dart` exports only `FabrioGenerator` and what its signature names. Each feature of a later slice
gets a directory of its own next to `models/`, such as `operations/` in slice 2. The names follow the code conventions
of Rialto and Fabrio.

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
