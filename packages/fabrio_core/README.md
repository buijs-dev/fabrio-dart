# Fabrio Core
[![](https://img.shields.io/badge/Buijs-Software-blue)](https://buijs.dev/)
[![GitHub](https://img.shields.io/github/license/buijs-dev/fabrio-dart?color=black)](https://github.com/buijs-dev/fabrio-dart/blob/main/LICENSE)

The runtime of the code that [fabrio_generator](../fabrio_generator/README.md) generates for a client. Pure Dart:
it runs in Dart, Flutter and on the web. Generated code uses it; an app uses its types in the fields of the models.

| Type | What it is |
|---|---|
| `Json` | decodes one JSON value into the type of a property; a failure is a `JsonDecodeException` that says where |
| `Decimal` | a `decimal(p,s)` of the contract, exact (K2.1); `fits` checks its digits (K2.2), `compareTo` compares exactly |
| `LocalDate` | a `date`: a day, without a time or a zone |
| `LocalTime`, `LocalDateTime` | a `localTime` and a `localDateTime`: a time of day, and a date with one, to the nanosecond, without an offset or a zone; no point in time (K2.4) |
| `Instant` | an `instant`: a point in time to the nanosecond, read with any offset and written in UTC with `Z` (K2.3) |
| `OffsetDateTime`, `ZonedDateTime` | an `offsetDateTime` and a `zonedDateTime`: a point in time that keeps its offset, or its offset and its zone (K2.3); equal by clock, offset and zone, compared by the moment first |
| `Period` | a `period`: years, months and days as they are written, without a time (K2.5), all of one sign; weeks are read as seven days |
| `IsoDuration` | a `duration`: days, hours, minutes and seconds (K2.5), to the nanosecond, up to some 292 years |
| `Uuid`, `Email` | a `uuid` and an `email` in a type of their own |
| | Each date and time type writes one form and reads the forms that standard libraries write for the same value, and rejects a value that not every platform holds (K2.13, K2.14); `test/temporal/vectors/date-time-values.json` holds the vectors of rialto-spec |
| `FrozenList`, `FrozenMap`, `FrozenBytes`, `FrozenJson` | collections that cannot change, the fields of the models: extension types, so the collection itself at no cost; `of` copies, `constant` keeps a `const` one |
| `DeepEquality` | the equality and hash of lists, sets and maps, for `==` of the models; a `DateTime` by its moment; also values deeper than the call stack and collections that contain themselves |
| `UiFieldValidation`, `UiFieldError` | the rules of a field from the contract, for forms; also for a `Decimal` and form text; the server checks them again (C4.2) |

On the web a Dart `int` is a JavaScript number: `Json.int64Value` rejects a value beyond ±2^53 there, from a number
or a string, instead of losing digits.

## Tests

```sh
dart test      # on the VM and in Chrome (dart_test.yaml)
```

`tool/ci.sh` also compiles and runs `benchmark/equality_benchmark.dart`, which fails when `DeepEquality` is slower
than its budget, and `benchmark/temporal_benchmark.dart`, which does the same for reading, writing and comparing the
types of dates and times, against `DateTime` of the SDK. What equal means, and how its speed is kept, is in [doc/equality.md](doc/equality.md).
