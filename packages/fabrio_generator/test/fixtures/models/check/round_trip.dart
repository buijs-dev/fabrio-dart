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

// Runs in the package of compile_test.dart, against the code generated of models.rialto.yaml: each model goes through
// JSON text and back, and is equal to what it was. It exits with an error at the first check that fails.

import 'dart:convert';

import 'package:fabrio_core/fabrio_core.dart';
import 'package:generated/models/contract/contract.g.dart';

void check(bool condition, String what) {
  if (!condition) {
    throw StateError('failed: $what');
  }
}

bool throwsUnsupported(void Function() change) {
  try {
    change();
    return false;
  } on UnsupportedError {
    return true;
  }
}

T roundTrip<T>(T value, Map<String, Object?> Function(T value) encode, T Function(Object? json) decode) =>
    decode(jsonDecode(jsonEncode(encode(value))));

void main() {
  final parcel = fullParcel();
  checkEncoding(parcel);
  final decoded = roundTrip(parcel, Parcel.encode, Parcel.decode);
  check(decoded.secret == null && decoded.pin == null, 'a write-only property is never received');
  checkEquality(parcel, decoded, sentParcel(parcel));
  checkDoubles();
  checkVariants();
  checkFrozen(parcel, decoded);
  checkBuilt(parcel);
  checkConstant();
  checkEvents();
  checkValidation(parcel);
  checkCredentials();
  checkContractTypes(parcel);
  print('ok');
}

/// A parcel with a value for every property but the write-only ones.
Parcel fullParcel() => Parcel(
  id: Uuid.parse('6f1c2b3a-0d4e-4f5a-9b8c-7d6e5f4a3b2c'),
  label: 'ABC',
  count: 3,
  big: 9007199254740991,
  bigText: 42,
  weight: Decimal.parse('12.345'),
  price: Decimal.parse('0.10'),
  ratio: 0.5,
  fragile: true,
  sentOn: LocalDate(2026, 12, 18),
  sentAt: Instant.parse('2026-12-18T09:30:00.123456789Z'),
  opensAt: LocalTime(9, 0),
  startsAt: OffsetDateTime.parse('2026-12-18T09:30:00+01:00'),
  meetsAt: ZonedDateTime.parse('2026-12-18T09:30:00+01:00[Europe/Amsterdam]'),
  localAt: LocalDateTime(2026, 12, 18, 9, 30),
  term: Period(years: 1, months: 2),
  lead: IsoDuration.parse('P1DT2H0.000000001S'),
  contact: Email.parse('a@b.nl'),
  site: Uri.parse('https://example.invalid'),
  link: Uri.parse('/parcels/1'),
  photo: FrozenBytes.of([1, 2, 3]),
  note: null,
  remark: 'fragile',
  either: 'x',
  tags: FrozenList.of(['a', 'b']),
  lines: const FrozenList.constant([
    Line(
      sku: 'a',
      parent: Line(sku: 'b'),
    ),
  ]),
  matrix: FrozenList.of([
    FrozenList.of([1, 2]),
    FrozenList.of([3]),
  ]),
  attributes: FrozenMap.of({'due': LocalDate(2027, 1, 1)}),
  free: FrozenMap.json({'a': 1}),
  freeToo: FrozenMap.json({
    'b': [true],
  }),
  anything: FrozenJson.of([1, 'two']),
  size: ParcelSize.m,
  outcome: ParcelOutcome.notFound2,
  origin: const Address(city: 'Utrecht', street: 'Oudegracht'),
  backup: const Address(street: 'Neude'),
  code: 'AB12',
  status: Status.done,
  shape: const ShapeCircle(Circle(radius: 1.5)),
  dimensions: const ParcelDimensions(width: 10),
  switch$: 'on',
  dollarKind: 'box',
  kinds: const FrozenMap.constant({'first': Status.new$}),
  due: LocalDate(2027, 2, 1),
  pin: Uuid.parse('7c9e6679-7425-40de-944b-e07fc1f90ae7'),
  token: null,
  records: FrozenList.of([
    FrozenMap.json({'a': 1}),
  ]),
  values: FrozenList.of([FrozenJson.of(1), FrozenJson.of(null), FrozenJson.of('x')]),
  labels: const FrozenMap.constant({'colour': 'red'}),
);

/// How each scalar, a required null and a variant are sent.
void checkEncoding(Parcel parcel) {
  final json = Parcel.encode(parcel);
  check(json['bigText'] == '42', 'an int64 of type string is sent as a string');
  check(json['weight'] == 12.345 && json['price'] == '0.1', 'a decimal is sent as its type says');
  check(json['sentAt'] == '2026-12-18T09:30:00.123456789Z', 'an instant is sent in UTC, to the nanosecond (K2.14)');
  check(json['lead'] == 'P1DT2H0.000000001S', 'a duration is sent to the nanosecond (K2.14)');
  check(
    json['startsAt'] == '2026-12-18T09:30:00+01:00' &&
        json['meetsAt'] == '2026-12-18T09:30:00+01:00[Europe/Amsterdam]' &&
        json['localAt'] == '2026-12-18T09:30:00' &&
        json['opensAt'] == '09:00:00' &&
        json['term'] == 'P1Y2M',
    'an offset, a zone, a local date-time, a time and a period are sent as they are (K2.3)',
  );
  check(json.containsKey('note') && !json.containsKey('version'), 'a required null is sent, a read-only not');
  check((json['shape'] as Map<String, Object?>)['kind'] == 'round', 'a variant is sent with its discriminator');
}

/// A parcel with its write-only properties, which are sent.
Parcel sentParcel(Parcel parcel) {
  final sent = Parcel(
    id: parcel.id,
    label: parcel.label,
    weight: parcel.weight,
    sentAt: parcel.sentAt,
    note: null,
    tags: parcel.tags,
    code: parcel.code,
    secret: 'hidden',
    due: null,
    pin: parcel.pin,
    token: 'secret',
  );
  final sentJson = Parcel.encode(sent);
  check(sentJson['secret'] == 'hidden' && sentJson['token'] == 'secret', 'a write-only property is sent');
  check(sentJson['pin'] == parcel.pin!.value && sentJson.containsKey('due'), 'a required null is sent');
  return sent;
}

/// [decoded], the round trip of [parcel], equals [parcel] without its write-only properties, and differs from [sent].
void checkEquality(Parcel parcel, Parcel decoded, Parcel sent) {
  final received = withoutWriteOnly(parcel);
  check(decoded == received, 'a parcel equals what it sent, without its write-only properties: $decoded');
  check(decoded.hashCode == received.hashCode, 'equal parcels have equal hashes');
  check(decoded != sent, 'different parcels differ');
}

/// [parcel] as it is received: without its write-only properties.
Parcel withoutWriteOnly(Parcel parcel) => Parcel(
  id: parcel.id,
  label: parcel.label,
  count: parcel.count,
  big: parcel.big,
  bigText: parcel.bigText,
  weight: parcel.weight,
  price: parcel.price,
  ratio: parcel.ratio,
  fragile: parcel.fragile,
  sentOn: parcel.sentOn,
  sentAt: parcel.sentAt,
  opensAt: parcel.opensAt,
  startsAt: parcel.startsAt,
  meetsAt: parcel.meetsAt,
  localAt: parcel.localAt,
  term: parcel.term,
  lead: parcel.lead,
  contact: parcel.contact,
  site: parcel.site,
  link: parcel.link,
  photo: parcel.photo,
  note: parcel.note,
  remark: parcel.remark,
  either: parcel.either,
  tags: parcel.tags,
  lines: parcel.lines,
  matrix: parcel.matrix,
  attributes: parcel.attributes,
  free: parcel.free,
  freeToo: parcel.freeToo,
  anything: parcel.anything,
  size: parcel.size,
  outcome: parcel.outcome,
  origin: parcel.origin,
  backup: parcel.backup,
  code: parcel.code,
  status: parcel.status,
  shape: parcel.shape,
  dimensions: parcel.dimensions,
  switch$: parcel.switch$,
  dollarKind: parcel.dollarKind,
  kinds: parcel.kinds,
  due: parcel.due,
  token: parcel.token,
  records: parcel.records,
  values: parcel.values,
  labels: parcel.labels,
);

/// A double that is NaN, and an exclusive flag without its bound.
void checkDoubles() {
  const nan = Circle(radius: double.nan);
  check(nan == const Circle(radius: double.nan), 'a double field that is NaN equals its copy (D5)');
  check(nan.hashCode == const Circle(radius: double.nan).hashCode, 'and has its hash');
  check(!ParcelValidation.floor.exclusiveMinimum, 'an exclusive flag without its bound bounds nothing');
}

/// Variants and enums come back, and an unknown one is rejected.
void checkVariants() {
  final square = roundTrip<Shape>(const ShapeSquare(Square()), Shape.encode, Shape.decode);
  check(square == const ShapeSquare(Square()), 'a variant without properties comes back');
  check(Status.decode('lost').wire == 'lost' && !Status.decode('lost').isKnown, 'an extensible enum keeps a value');
  try {
    ParcelSize.decode('XL');
    check(false, 'a closed enum rejects a value that is no member');
  } on JsonDecodeException catch (e) {
    check(e.expected == 'ParcelSize', 'the rejection names the enum');
  }

  try {
    Shape.decode({'kind': 'triangle'});
    check(false, 'a union rejects an unknown discriminator value');
  } on JsonDecodeException catch (e) {
    check(e.expected == 'Shape', 'the rejection names the union');
  }
}

/// Neither a decoded model nor one that was built can be changed.
void checkFrozen(Parcel parcel, Parcel decoded) {
  check(
    [
      () => decoded.free!['x'] = 1,
      () => decoded.records!.single['x'] = 1,
      () => (decoded.anything! as List<Object?>).add(3),
      () => (decoded.freeToo!['b']! as List<Object?>).add(false),
    ].every(throwsUnsupported),
    'a decoded free object or json value cannot be changed, also within',
  );
  check(
    [
      () => parcel.tags.add('c'),
      () => parcel.matrix!.first.add(4),
      () => parcel.attributes!['x'] = LocalDate(2027, 1, 2),
      () => parcel.free!['x'] = 1,
      () => (parcel.freeToo!['b']! as List<Object?>).add(false),
      () => parcel.photo![0] = 9,
    ].every(throwsUnsupported),
    'a model that was built cannot be changed either, also within',
  );
}

/// A model that was built does not change with the list it was given.
void checkBuilt(Parcel parcel) {
  final tags = ['a'];
  final built = Parcel(
    id: parcel.id,
    label: parcel.label,
    weight: parcel.weight,
    sentAt: parcel.sentAt,
    note: null,
    tags: FrozenList.of(tags),
    code: parcel.code,
    due: null,
    token: null,
  );
  final hash = built.hashCode;
  tags.add('b');
  check(
    built.tags.length == 1 && built.hashCode == hash,
    'FrozenList.of copies: changing the list it was given changes neither the model nor its hash',
  );
}

/// A const model holds const collections, and a model never changes with its document.
void checkConstant() {
  const constant = Event(
    payload: FrozenJson.constant({
      'n': [1],
    }),
  );
  check(
    throwsUnsupported(() => ((constant.payload.value! as Map<String, Object?>)['n']! as List<Object?>).add(2)),
    'a const model holds const collections, which cannot change',
  );
  check(constant == Event.decode(Event.encode(constant)), 'and equals what it decodes to');
  final document = <String, Object?>{
    'payload': {
      'n': [1],
    },
  };
  final event = Event.decode(document);
  ((document['payload']! as Map<String, Object?>)['n']! as List<Object?>).add(2);
  check(event.payload.toString() == '{n: [1]}' && event.extra == null, 'changing the document never changes a model');
  check(Event.decode({'payload': null}).payload == null, 'a required json value may be null, as null is a JSON value');
}

/// The json values and the wire names of an event.
void checkEvents() {
  final lines = Event.decode({'payload': 1, 'two\nlines': 'x'});
  check(lines.twoLines == 'x' && '$lines'.contains('two\nlines: x'), 'a wire name with a line break is written out');
  check(Status.isKnown$.wire == 'isKnown' && Status.isKnown$.isKnown, 'a member isKnown of an extensible enum');
  try {
    Event.decode(const {'extra': 1});
    check(false, 'a required json value has to be there');
  } on JsonDecodeException catch (e) {
    check(e.path == 'payload', 'the rejection names the property');
  }
}

/// The rules of the properties.
void checkValidation(Parcel parcel) {
  check(ParcelValidation.tags.check(['a', 'a']) == const UiFieldError.code('uniqueItems'), 'the rules of a property');
  check(
    ParcelValidation.weight.check(Decimal.parse('1.2345')) == const UiFieldError.code('precision') &&
        ParcelValidation.weight.check(parcel.weight) == null,
    'a decimal(p,s) has its digits checked (K2.2)',
  );
  check(
    ParcelValidation.count.check('100') == const UiFieldError.maximum(100, exclusive: true),
    'form text has bounds',
  );
  check(
    Parcel.decode(
          jsonDecode(
            '{"id": "${parcel.id}", "label": "A", "weight": "1.5", "sentAt": "2026-01-01T00:00:00Z", '
            '"note": null, "tags": ["t"], "code": "AB", "due": null}',
          ),
        ).weight ==
        Decimal.parse('1.5'),
    'a decimal is read from a string too',
  );
}

/// Names that the generated code uses itself, a required write-only property, and secrets that no log shows.
void checkCredentials() {
  const sent = Credentials(password: 'p4ss', hint: 'pet', other: 'a', identical$: 'b', format: Format.json);
  final json = Credentials.encode(sent);
  check(json['password'] == 'p4ss', 'a required write-only property is sent');
  check(json['identical'] == 'b', 'a field identical is sent by its own name');
  final received = Credentials.decode(jsonDecode(jsonEncode(json)));
  check(received.password == null, 'and is never received');
  check(received.format == Format.json, 'the other properties are');
  check(
    received == const Credentials(hint: 'pet', other: 'a', identical$: 'b', format: Format.json),
    'a field other or identical is compared as any other',
  );
  check(received != const Credentials(hint: 'pet', other: 'x', identical$: 'b', format: Format.json), 'and differs');
  check(!'$sent'.contains('p4ss'), 'toString hides a password');
  check(!'$sent'.contains('pet'), 'and a write-only property');
  check('$sent'.contains('other: a'), 'but shows the rest');
  checkCredentialFailures();
}

/// A password that fails to decode leaves its value out of the failure, which a log may show; a request without a
/// required write-only property fails to encode.
void checkCredentialFailures() {
  check(
    fails<JsonDecodeException>(
      () => Credentials.decode({'hint': 4821, 'other': 'a', 'identical': 'b', 'format': 'json'}),
      (e) => e.path == 'hint' && e.actual == null && !'$e'.contains('4821'),
    ),
    'a password that is no string fails, without the value, which no log shows',
  );
  check(
    fails<JsonDecodeException>(
      () => Credentials.decode({
        'other': 'a',
        'identical': 'b',
        'format': 'json',
        'pins': ['1', 4821],
      }),
      (e) => e.path == 'pins[1]' && !'$e'.contains('4821'),
    ),
    'a password in a list that is no string fails, also without its value',
  );
  check(
    failsFor('password', () => Credentials.encode(const Credentials(other: 'a', identical$: 'b', format: Format.text))),
    'a request without a required write-only property fails, naming the property',
  );
}

/// Whether [run] throws an [E] that [matches].
bool fails<E extends Object>(void Function() run, bool Function(E error) matches) {
  try {
    run();
    return false;
  } on E catch (e) {
    return matches(e);
  }
}

/// Throws an [ArgumentError] for the field [name].
bool failsFor(String name, void Function() encode) => fails<ArgumentError>(encode, (e) => e.name == name);

/// A decimal(p,s), also in a list, holds to its type in the codec, both ways (K2.2).
void checkContractTypes(Parcel parcel) {
  check(
    fails<JsonDecodeException>(
      () => Parcel.decode({...Parcel.encode(parcel), 'weight': 1.2345}),
      (e) => e.path == 'weight' && e.expected == 'decimal(8,3)',
    ),
    'a decimal(8,3) with four decimals fails to decode, naming the field and the type',
  );
  check(
    fails<JsonDecodeException>(
      () => Parcel.decode({
        ...Parcel.encode(parcel),
        'weights': [1.5, 1234.5],
      }),
      (e) => e.path == 'weights[1]',
    ),
    'an element of list<decimal(5,2)> beyond its digits fails to decode, naming the element',
  );

  final decoded = Parcel.decode({
    ...Parcel.encode(parcel),
    'weights': [1.5, 123.45],
  });
  check(decoded.weights!.last == Decimal.parse('123.45'), 'an element within its digits is read');
  check(
    failsFor('weight', () => Parcel.encode(minimalParcel(parcel, weight: Decimal.parse('1.2345')))),
    'a decimal(p,s) beyond its digits fails to encode',
  );
  check(
    failsFor('weights', () => Parcel.encode(minimalParcel(parcel, weights: [Decimal.parse('1234.5')]))),
    'also in a list',
  );
  checkNumberBounds(parcel);
}

/// An int32, also in a list, and a double hold to their type when encoded, and the failure names the field (K2.2).
void checkNumberBounds(Parcel parcel) {
  final beyond = <(String, String, void Function())>[
    ('count', 'an int32 beyond 2^31 - 1', () => Parcel.encode(minimalParcel(parcel, count: 2147483648))),
    ('count', 'an int32 beyond -2^31', () => Parcel.encode(minimalParcel(parcel, count: -2147483649))),
    (
      'matrix',
      'an int32 in a list beyond 32 bits',
      () => Parcel.encode(
        minimalParcel(
          parcel,
          matrix: [
            const FrozenList.constant([2147483648]),
          ],
        ),
      ),
    ),
    ('radius', 'NaN', () => Circle.encode(const Circle(radius: double.nan))),
    ('radius', 'infinity', () => Circle.encode(const Circle(radius: double.infinity))),
    ('ratio', 'NaN among more fields', () => Parcel.encode(minimalParcel(parcel, ratio: double.nan))),
  ];
  for (final (field, what, encode) in beyond) {
    check(failsFor(field, encode), '$what fails to encode, naming the field');
  }
}

/// A parcel with its required properties of [parcel], and [count], [weight], [weights], [matrix] and [ratio].
Parcel minimalParcel(
  Parcel parcel, {
  int? count,
  Decimal? weight,
  List<Decimal>? weights,
  List<FrozenList<int>>? matrix,
  double? ratio,
}) => Parcel(
  id: parcel.id,
  label: parcel.label,
  count: count,
  weight: weight ?? parcel.weight,
  weights: weights == null ? null : FrozenList.of(weights),
  matrix: matrix == null ? null : FrozenList.of(matrix),
  ratio: ratio,
  sentAt: parcel.sentAt,
  note: null,
  tags: parcel.tags,
  code: parcel.code,
  due: null,
  token: null,
);
