# Fabrio Dart guide

How the parts fit together and where each part lives. The package table and the status per slice are in the
[README](../README.md); the changes are in the [CHANGELOG](../CHANGELOG.md).

## How the pieces fit

```
Rialto contract ──► rialto (the command line of rialto-jvm): validates and bundles
                        │  the bundled contract and its source documents
                        ▼
                  fabrio_generator: contract frontend ──► client IR ──► renderer ──► dart format
                        reads them with rialto_generator (rialto-dart)            │
                                                                                  ▼
                                                    the models of the app, on fabrio_core
```

In slice 1 the generator renders the models of each OpenAPI source. The HTTP client, the views, and the widget kits
that draw them follow one slice per profile.

## Where to find what

Paths are relative to `packages/`. The *Spec* column names the requirements of the
[Rialto specification](https://github.com/buijs-dev/rialto-spec) that the code implements.

| Concept | Package and file | Spec | Worked example |
|---|---|---|---|
| The contract to the client IR: the contract's name, the OpenAPI sources the app calls, the options | `fabrio_generator/lib/src/contract/contract_frontend.dart` | contract K1.4, K1.6 | `fabrio_generator/test/contract/contract_frontend_test.dart` |
| The client IR (`ClientIR`, `ApiIR`) | `fabrio_generator/lib/src/contract/client_ir.dart` | contract | `fabrio_generator/test/contract/client_ir_test.dart` |
| The IR of a model: `SchemaIR`, `PropertyIR`, `TypeIR` and their variants | `fabrio_generator/lib/src/models/schema_ir.dart`, `property_ir.dart`, `type_ir.dart` | K2 | `fabrio_generator/test/models/type_ir_test.dart` |
| Problems of a generation run, located in the contract or a source | `fabrio_generator/lib/src/pipeline/problem.dart` | — | `fabrio_generator/test/pipeline/problem_test.dart` |
| Which schemas become models, and how: objects, enums, unions, scalars, constraints | `fabrio_generator/lib/src/models/schema_reader.dart` | K2.1, K2.2, K2.7, K2.8, K2.11 | `fabrio_generator/test/models/schema_reader_test.dart` |
| What the contract types of `mappings` add to a schema | `fabrio_generator/lib/src/contract/contract_typing.dart` | mapping | `fabrio_generator/test/fixtures/models/models.rialto.yaml` |
| The files of the client, and the models in Dart with their validation | `fabrio_generator/lib/src/contract/contract_renderer.dart`, `fabrio_generator/lib/src/models/model_renderer.dart` and `model_types.dart` | K2.7, K2.8, C4.2 | `fabrio_generator/test/reference/expected/` |
| Every stage in one call, formatted | `fabrio_generator/lib/src/pipeline/generator.dart` | — | `fabrio_generator/test/pipeline/generator_test.dart` |
| The runtime of the models: JSON, scalars, equality, field rules | `fabrio_core/lib/src/` | K2.1, K2.2, K2.5, C4.2 | `fabrio_core/test/` |

## Tools and checks

Run everything from the workspace root.

| Command | What it does |
|---|---|
| `dart pub get` | resolves the workspace, with `rialto_generator` from git (or a path in `pubspec_overrides.yaml`) |
| `tool/ci.sh` | all CI checks, in order: format, analyze, every package's tests, every package's benchmarks |
