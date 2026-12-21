# The reference

The safety net of the generator: `reference_test.dart` generates each case and compares every file it produces, byte
for byte, with the file of the reference.

- `inputs/`: the contracts and their sources. `shipment/` is the Shipment example of rialto-spec, with its OpenAPI,
  AsyncAPI and SQL; `contracts/` holds `valid/client.yaml` and `support/client.json`, the test contract `client` of
  the specification as it was before the slices, which rialto-spec brings back in a later slice.
- `expected/`: the output of the generator before the slices (`examples/shipment/lib/gen` and
  `examples/shipment/test/conformance/client` of the reference app), frozen, with the edits below.
- `ratchet.yaml`: per case, how many files the generator must produce byte for byte at least, and the files that
  differ on purpose until a later slice, each with why.

## Edits to the frozen output

Each edit follows from a deliberate change of the inputs or of the rules; the rest of the frozen output is as it was.

| Slice | Files | Why |
|---|---|---|
| 1 | `shipment`: `models/shipment.g.dart`, `validation/shipment.g.dart` | `nullAs` left the mapping profile, so `Shipment.serviceCodes` is no longer nullable in the OpenAPI of the example |
| 1 | `shipment`: `models/count_shipments.g.dart`, `models/warehouse_priority.g.dart`, `models/warehouse_service.g.dart`, `validation/count_shipments.g.dart`, `validation/warehouse_service.g.dart` | added: a schema that a mapping names becomes a model, also when no operation uses it |
| 1 | `client` and `shipment`: every `validation/*.g.dart` | `UiFormat` of `fabrio_core` is `UiFieldFormat`, in the group `UiField*` of the code conventions |
| 1 | `shipment`: `models/carrier.g.dart`, `models/shipment.g.dart`, `models/shipment_summary.g.dart`, `models/tracking_scan.g.dart` | an `instant` is an `Instant` of `fabrio_core`, to the nanosecond, written in UTC with `Z` (K2.13, K2.14), instead of a `DateTime` |
| 1 | `shipment`: `validation/shipment_package.g.dart`, `validation/create_shipment_package.g.dart` | `UiFieldValidation` checks `decimal(p,s)` itself: `precision: 8, scale: 3` instead of a comment that points at `Decimal.fits` |
| 1 | `shipment`: `models/shipment.g.dart` | `==` compares the fields that are one value before the collections, which finds a difference sooner (`fabrio_core/doc/equality.md`, section 5) |
| 1 | `shipment`: `models/shipment.g.dart` | a list is a `FrozenList` of `fabrio_core`, so that no one can change it while the constructor stays `const` (`fabrio_core/doc/equality.md`, section 5) |
| 1 | `shipment`: `models/pallet.g.dart`, `models/shipment.g.dart`, `models/shipment_line.g.dart`, `models/create_shipment_line.g.dart`, `models/reconcile_shipment_line.g.dart` | an `int32` is held to 32 bits in the codec, both ways: `Json.int32Value` and `Json.checkInt32` instead of `Json.integerValue` and the plain `int` |
| 1 | `shipment`: `models/shipment_package.g.dart`, `models/create_shipment_package.g.dart` | a `decimal(p,s)` is held to its digits in the codec, as part of its type (K2.2): `Json.decimalOf(8, 3)` and `Json.checkDecimal` instead of `Json.decimalValue` and `toNum()` alone |
