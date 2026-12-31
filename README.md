# Fabrio Dart
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/fabrio-dart?color=black)](https://github.com/buijs-dev/fabrio-dart/blob/main/LICENSE)
[![codecov](https://codecov.io/gh/buijs-dev/fabrio-dart/branch/develop/graph/badge.svg)](https://codecov.io/gh/buijs-dev/fabrio-dart)
[![CodeScene Average Code Health](https://codescene.io/projects/89499/status-badges/average-code-health)](https://codescene.io/projects/89499)
[![CodeScene System Mastery](https://codescene.io/projects/89499/status-badges/system-mastery)](https://codescene.io/projects/89499)

The Dart and Flutter side of Fabrio, the reference implementation of the
[Rialto specification](https://github.com/buijs-dev/rialto-spec): a client generator for Rialto contracts, the
runtime the generated code uses, and widget kits. Its server side is
[fabrio-jvm](https://github.com/buijs-dev/fabrio-jvm); both are generated from the same Rialto contract and work
together without shared code.

**Status:** slice 1 of the way to 1.0.0, domain and mapping. Fabrio Dart is built again in slices: each slice brings one
profile of the specification through every layer, and each is green on its own. See [Status](#status).

## Packages

| Package | Platform | Contents |
|---|---|---|
| `fabrio_core` | Dart, Flutter, web | the runtime of the generated code: JSON decoding, the scalars of the contract, equality, field rules |
| `fabrio_generator` | Dart (tool) | the client generator: the contract frontend, the client IR, and the models of each OpenAPI source ([README](packages/fabrio_generator/README.md)) |

The guide is in [docs/README.md](docs/README.md); the changes are in the [CHANGELOG](CHANGELOG.md).

## Status

| Slice | Profile | Fabrio Dart | State |
|---|---|---|---|
| 0 | Foundation: core, contract | the workspace; the contract frontend and the IR of the generator, at the level of the contract format | done |
| 1 | Domain and mapping | the models of each OpenAPI source, typed by the contract through `mappings`; `fabrio_core` | this slice |
| 2 | REST and errors | the HTTP client, error handling | planned |
| 3 | Persistence | — | — |
| 4 | Query | lists and search | planned |
| 5 | Lifecycle | actions and their availability | planned |
| 6 | Auth | the session, access | planned |
| 7 | Events | live views | planned |
| 8 | Presentation | views, forms, navigation and the widget kits | planned |
| 9 | Versioning and compatibility | — | — |
| 10 | Ecosystem | the generator protocol (`serveProtocol`), the manifest | planned |

The runtime packages, the optional libraries and the example apps arrive with the slice that needs them.

## Building and testing

The generator reads a contract with `rialto_generator`, the generator library of
[rialto-dart](https://github.com/buijs-dev/rialto-dart). It goes to pub.dev after 1.0.0; until then the
`dependency_overrides` of the root `pubspec.yaml` take it from git: from `develop`, or from the branch of the same
slice while that is not merged yet.

To build against a local checkout of rialto-dart instead, add a `pubspec_overrides.yaml` (gitignored) to the root:

```yaml
dependency_overrides:
  rialto_generator: {path: ../../rialto/rialto-dart/packages/rialto_generator}
```

Use the Dart SDK that [mise.toml](mise.toml) pins (`mise install`); CI installs the same version.

```sh
dart pub get
tool/ci.sh     # format, analyze, and the tests of every package
```

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE).
