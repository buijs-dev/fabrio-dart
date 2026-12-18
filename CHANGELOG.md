# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Towards 1.0.0, built in slices. This section holds slice 0, the foundation, and slice 1, domain and mapping.

### Added

- `fabrio_core`, the runtime of the generated code: `Json`, which decodes a value with the path of what fails, also
  on the web (an int64 beyond 2^53 fails there instead of losing digits); `Decimal`, `LocalDate`, `IsoDuration`,
  `Uuid` and `Email`; `DeepEquality` for lists and maps; and `UiFieldValidation` with `FieldError`, the rules of a
  field from the contract. The bounds of a number and the digits of a `decimal(p,s)` (code `precision`, K2.2) hold
  for a `num`, a `Decimal` and the text of a form field, compared exactly; text that is no number fails there with
  the code `number`. For any text, `Decimal.tryParse` and `IsoDuration.tryParse` give null rather than throw, and
  `Json` a `JsonDecodeException` with the path: also for a `decimal` with an exponent beyond ±1000, and a `duration`
  beyond 2^53 µs (some 285 years, on the VM and the web alike). A decoded list, map, free object or `json` value is
  unmodifiable, also within, and a copy: changing the document never changes a model. An `int64` or a `decimal` sent
  as a string is as a server writes it, without `+` or whitespace (a `decimal` may have an exponent, as `BigDecimal`
  writes it), and a `LocalDate` has a year within 0..9999, so that it always reads back from its text.
- `fabrio_generator` generates the models of each OpenAPI source, for the schemas that a mapping names and the
  schemas they refer to (slice 1):
  - objects, closed and extensible enums (K2.7), and unions with a discriminator (K2.8); `readOnly` and
    `writeOnly`; nullable and required properties, lists, sets and maps;
  - names that never clash with what the generated code declares itself, such as `isKnown` of an extensible enum,
    and wire names written out as they are, also with a line break;
  - the contract types of `mappings` type each property more exactly than OpenAPI: `decimal(p,s)`, `int64`,
    `offsetDateTime`, a description; a property renamed in the mapping is found under its wire name; a schema that
    several entries map has the contract type of the first;
  - a required `json` property has to be there, though it may be null, as null is a JSON value;
  - a description or a bound next to a reference wins over that of the schema it refers to, also in an `allOf` of one
    part and in a schema or null;
  - the constraints of each property as `<Model>Validation`, for forms, with `precision` and `scale` of a
    `decimal(p,s)`; the server checks them again (C4.2);
  - errors for what the generator cannot generate: binary content (K2.11), a union without discriminator or as an
    `anyOf`, a variant of a union that is no object schema (an enum, a union, a map or a scalar), an enum without a
    string value, an alias that contains itself, a map with nullable values, a pattern that does not compile, two
    schemas with one Dart name, two sources in one directory, a `$ref` into another document; a warning for a
    `decimal` beyond 15 digits sent as a JSON number, and for a value that an enum lists twice, which it then has
    once;
  - `FabrioGenerator`, which runs the frontend and the renderer, and formats the files with `dart format`, on
    Linux, macOS and Windows.
- Tests of the generator against the output of the generator that came before (`test/reference`, with a ratchet of
  the files that still differ), and a compile test: the generated code of the fixtures is analyzed against
  `fabrio_core`, and its models go through JSON and back.

- The workspace: `fabrio_generator`, the recommended lints with strict casts, inference and raw types, braces around
  the body of every if statement and loop, analysis with `--fatal-infos`, and `tool/ci.sh` (format, analyze, tests).
  CI runs it on Linux, macOS and Windows, and `.gitattributes` keeps every text file at LF line endings.
  The Rialto generator library comes from git, from rialto-dart at the branch of the same slice; a
  `pubspec_overrides.yaml` can point it at a local checkout instead.
- `fabrio_generator`, its first stage at the level of the contract format:
  - `ContractFrontend`: a contract that the `rialto` command line has validated and bundled, read with
    `rialto_generator`, to the client IR;
  - `ClientIR` and `ApiIR`: the name of the contract, and the OpenAPI sources the app calls, each with its suffix
    and base path; the options `sources`, `<source>.suffix` and `<source>.basePath`;
  - `Problems`: what the generator reports, located in the contract or in a source document.
- CI: format, analysis and tests on every pull request and on pushes to `develop` and `main`.
