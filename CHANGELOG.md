# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Towards 1.0.0, built in slices. This section holds slice 0, the foundation, and slice 1, domain and mapping.

### Added

- `fabrio_core`, the runtime of the generated code: `Json`, which decodes a value with the path of what fails, also
  on the web (an int64 beyond 2^53 fails there instead of losing digits, and on the VM a number that `jsonDecode`
  rounded to a double beyond 2^53 fails too; an `int32` beyond 32 bits fails, `Json.int32Value`); `Decimal`, `LocalDate`, `Uuid` and
  `Email`; `DeepEquality` for lists, sets and maps, whatever their order, also nested deeper than the call stack or
  containing themselves, with a `DateTime` equal to one of the same moment; `FrozenList`, `FrozenMap`, `FrozenBytes`
  and `FrozenJson`, extension types for collections that cannot change, at no cost while the app runs, which the
  decoders of `Json` give; and `UiFieldValidation` with `UiFieldFormat` and `UiFieldError`, the
  rules of a field from the contract. The bounds of a number and the digits of a `decimal(p,s)` (code `precision`,
  K2.2) hold for a `num`, a `Decimal` and the text of a form field, compared exactly; text that is no number fails
  there with the code `number`. For any text, `Decimal.tryParse` gives null rather than throw, and `Json` a
  `JsonDecodeException` with the path: also for a `decimal` with an exponent beyond ±1000. A decoded list, map, free
  object, `json` value or base64 bytes is unmodifiable, also within, and a copy: changing the document never changes a model. An `int64` or a `decimal` sent
  as a string is as a server writes it, without `+` or whitespace (a `decimal` may have an exponent, as `BigDecimal`
  writes it), and a `LocalDate` has a year within 0001..9999, so that it always reads back from its text (K2.14).
- `fabrio_core`: a type of its own for each date and time of the contract, to the nanosecond, which a `DateTime` or
  a `Duration` cannot hold: `LocalTime` (`localTime`), `LocalDateTime` (`localDateTime`), `Instant` (`instant`),
  `OffsetDateTime` (`offsetDateTime`, which keeps its offset), `ZonedDateTime`
  (`zonedDateTime`, which keeps its offset and its zone, K2.3), `IsoDuration` (`duration`) and `Period` (`period`),
  with the decoders `Json.localTimeValue`, `localDateTimeValue`, `instantValue`, `offsetDateTimeValue`,
  `zonedDateTimeValue`, `durationValue` and `periodValue`. Each writes one form and reads leniently, as the contract
  format has it (K2.13): seconds left out when zero, a fraction with trailing zeros, an
  `instant` with any offset, a `zonedDateTime` without a zone, with `UTC+01:00`, a critical flag or the suffix tags of
  RFC 9557, a sign per part of a duration or period, and weeks in a period. It rejects other text and a value that
  not every platform holds (K2.4, K2.5, K2.14): a local time with an offset, a point in time without one, a date or
  time that does not exist, a year outside 0001..9999, also in UTC, a fraction beyond nanoseconds, an offset with
  seconds or beyond ±14:00, another calendar, a period of two signs, a duration beyond some 292 years, also for the
  ints at the ends of 64 bits. `test/temporal/date_time_vectors_test.dart` runs the vectors of rialto-spec, from a
  Dart file that `tool/generate_vectors.dart` writes (`--check` in CI), `temporal_matrix_test.dart` every combination
  of the parts of a form, and `temporal_exhaustive_test.dart` every date, every second of a day and every offset. They read and write the text code unit by code unit, without regular expressions, and an offset or zoned date-time compares by the moment first, as `minimumOf` and `maximumOf` need (D3.7).
  `benchmark/temporal_benchmark.dart` keeps them fast, against `DateTime` of the SDK. `LocalDate` shares their
  reading and writing.
- `fabrio_generator` generates the models of each OpenAPI source, for the schemas that a mapping names and the
  schemas they refer to (slice 1):
  - objects, closed and extensible enums (K2.7), and unions with a discriminator (K2.8); `readOnly` and
    `writeOnly`, also through an alias, an `allOf` of one part, a schema or null and a reference to a model, which
    also gives its nullability; a part of an `allOf` that declares an inherited property again adds a description
    or stricter bounds to it, and fails when it changes its type or gives another pattern; nullable and required properties, lists, sets and maps;
  - the options `<source>.propertyNaming` (`camelCase`, `snake_case` or `original`) and `<source>.nameMappings` for the
    names of properties; by default `address.city` is `addressCity` and `$type` is `dollarType`;
  - names that never clash with what the generated code declares itself, such as `isKnown` of an extensible enum,
    `identical` (`identical$`), a field `other` in `==` and an enum value `json` in `decode`, and wire names written
    out as they are, also with a line break;
  - `toString` of a model shows `***` for a `writeOnly` property and one with `format: password`, so that no log
    holds a password or a token, and `decode` reads a password with `Json.secretValue`, also in a list or a map,
    whose `JsonDecodeException` leaves out a value that is no string; `encode` fails with `ArgumentError` for a required `writeOnly` property that is not
    nullable and that the request leaves out;
  - the contract types of `mappings` type each property more exactly than OpenAPI: `decimal(p,s)`, `int64`,
    `offsetDateTime`, a description, the elements of `list<T>` and `set<T>` and the values of `map<K, V>`; each date and time is a type of `fabrio_core`, not text, a `DateTime` or a
    `Duration`; a property has the contract type that the mapping names for it (M2.11), under its wire name, and otherwise the type
    of OpenAPI; a schema that
    several entries map has the contract type of the first; a property that a converter or authored code maps keeps
    the type of OpenAPI, which is what its wire holds;
  - without a mapping a `string` with `format: time-local` is a `LocalTime`, and one with `format: date-time-local` a
    `LocalDateTime`: the formats of the OpenAPI registry without an offset (M3.13); `format: time`, which has an offset,
    is a `String`, and an error with a `localTime` or a `localDateTime`, with the hint of the local format;
  - `==` and `hashCode` of a model: a `double` field, a collection and free JSON through `DeepEquality`, so that a
    model with NaN equals its copy (D5); the fields that are one value compared before the collections;
  - the collections, bytes and free JSON of a model are `FrozenList`, `FrozenMap`, `FrozenBytes` and `FrozenJson`,
    so that the constructor stays `const` and no one can change them afterwards: a plain `List` does not compile
    there, `FrozenList.of` copies one, and `decode` gives them without a copy;
  - a schema key that starts with a digit names a model that does not (`2faToken` gives `V2faToken`);
  - a required `json` property has to be there, though it may be null, as null is a JSON value;
  - `null` without quotes in the `type` of a schema, which YAML reads as no text, is the type `'null'` too, also in a
    list of types, in a schema or null and in a part of an `allOf` (M2.8);
  - a description or a bound next to a reference wins over that of the schema it refers to, also in an `allOf` of one
    part and in a schema or null;
  - a `decimal(p,s)` is held to its digits as part of its type, also as an element of a list or a value of a map:
    `decode` fails beyond them (`Json.decimalOf`), and so does `encode`, with an `ArgumentError` that names the field
    (`Json.checkDecimal`); `encode` fails as well for an `int32` beyond 32 bits (`Json.checkInt32`) and for a
    `float64` that is NaN or infinite (`Json.checkNumber`), which JSON does not have, instead of `jsonEncode` later
    without the field (K2.2);
  - the constraints of each property as `<Model>Validation`, for forms, with `precision` and `scale` of a
    `decimal(p,s)`; the server checks them again (C4.2);
  - errors for what the generator cannot generate: binary content (K2.11), a union without discriminator or as an
    `anyOf`, a variant of a union that is no object schema (an enum, a union, a map or a scalar), an enum without a
    string value, an alias that contains itself, a map with nullable values, a pattern that does not compile, two
    schemas with one Dart name, a union without variants, two variants with one discriminator value and two values
    of one variant, a schema key without a letter or digit, a suffix that cannot end the name of a class, two sources in one directory, a `$ref` into another document; a warning for a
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
