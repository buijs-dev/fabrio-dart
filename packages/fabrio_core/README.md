# Fabrio Core

The runtime of the code that [fabrio_generator](../fabrio_generator/README.md) generates for a client. Pure Dart:
it runs in Dart, Flutter and on the web. Generated code uses it; an app uses its types in the fields of the models.

| Type | What it is |
|---|---|
| `Json` | decodes one JSON value into the type of a property; a failure is a `JsonDecodeException` that says where |
| `Decimal` | a `decimal(p,s)` of the contract, exact (K2.1); `fits` checks its digits (K2.2), `compareTo` compares exactly |
| `LocalDate` | a `date`: a day, without a time or a zone |
| `IsoDuration` | reads and writes a `duration` as ISO 8601 text, without years or months (K2.5), up to 2^53 µs |
| `Uuid`, `Email` | a `uuid` and an `email` in a type of their own |
| `DeepEquality` | the equality and hash of lists and maps, for `==` of the models |
| `UiFieldValidation`, `FieldError` | the rules of a field from the contract, for forms; also for a `Decimal` and form text; the server checks them again (C4.2) |

On the web a Dart `int` is a JavaScript number: `Json.int64Value` rejects a value beyond ±2^53 there, from a number
or a string, instead of losing digits.

## Tests

```sh
dart test      # on the VM and in Chrome (dart_test.yaml)
```

`tool/ci.sh` also compiles and runs `benchmark/equality_benchmark.dart`, which fails when `DeepEquality` is slower
than its budget. What equal means, and how its speed is kept, is in [doc/equality.md](doc/equality.md).
