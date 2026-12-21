# Equality

What it means for two values to be equal in Fabrio, the steps `DeepEquality` takes to decide it, and how that is
tested and kept fast. [`lib/src/deep_equality.dart`](../lib/src/deep_equality.dart) implements sections 2 and 3;
[section 5](#5-generated-code) says what the generated code does, and [section 7](#7-what-is-left) what is left.

Every claim about Dart's behaviour below was measured on Dart 3.12, on the VM and compiled to JavaScript.

## 1. The contract

*Identical* means the same object (`identical(a, b)`). *Equal* means the same value. Identical values are equal; the
question this document answers is when two different objects are.

`DeepEquality.equals` and `DeepEquality.hash` promise:

1. **An equivalence relation.** Reflexive (`equals(a, a)`, and `a` equals a copy of itself), symmetric, transitive.
2. **A hash that agrees.** `equals(a, b)` implies `hash(a) == hash(b)`.
3. **The same answer everywhere.** On the VM and on the web; whether or not the two arguments happen to be the same
   object; whatever class implements a list or a map.
4. **Never a wrong answer.** Input that is not supported throws; it does not return true or false.

These are not formalities. Without 1 and 2 a `HashSet` or a map loses values, `uniqueItems` misses duplicates, and
`if (next != previous) rebuild()` never settles.

What the caller promises in return:

- the `==` and `hashCode` of the values inside are themselves lawful;
- nothing changes during a comparison, or while a value is a key in a hash collection. The collections of a generated
  model are unmodifiable by their type (section 5), so for models this holds by itself.

## 2. What equal means

| # | Question | Decision | Why |
|---|---|---|---|
| D1 | Lists with the same items in another order: `[1, 2]` and `[2, 1]` | Not equal | A list is a sequence. A JSON array is ordered (RFC 8259) and JSON Schema compares arrays by position; so do Dart's `ListEquality`, Java's `List.equals`, Kotlin and Python. If order has no meaning, the type should say so (D10) or the list should be sorted where it is made |
| D2 | Maps with the same entries in another order | Equal | A JSON object is unordered; the order of a Dart map only records how it was built |
| D3 | `1` and `'1'`; `true` and `1`; `null`, `''`, `0`, `[]` and `{}` | Not equal: no conversion between types | Converting cannot be transitive (in JavaScript `'1' == 1` and `1 == '1.0'`, but `'1' != '1.0'`) and no hash can agree with it. In JSON Schema values of different types are never equal. Conversion belongs where a value is decoded |
| D4 | `1` and `1.0` | Equal: numbers compare by numerical value, exactly | JSON has one number type and JSON Schema compares numbers mathematically. On the web `1` and `1.0` are the same value, so any other choice differs per platform |
| D5 | `NaN` and `NaN` | Equal | See 2.2 |
| D6 | `0.0` and `-0.0` | Equal | The same number; `==` and `hashCode` already agree |
| D7 | `{'a': null}` and `{}` | Not equal | Absent and null are different facts: in a JSON Merge Patch (RFC 7396) one leaves a field alone and the other clears it |
| D8 | Strings that look the same: `'a'` and `'A'`, `'a'` and `'a '`, `é` as one code point and as `e` plus an accent | Not equal: code unit by code unit | As JSON Schema does. Case, whitespace and Unicode normalization are decided once, where text enters, as `Decimal` does for `1.50` and `1.5` |
| D9 | The same content in another container: `<int>[1]` and `<num>[1]`, a `Uint8List` and a `List<int>`, const, growable and unmodifiable, `{}` and a `SplayTreeMap`, a `HashSet` and a `SplayTreeSet` | Equal: content counts, not the class or its type arguments | The same data built in two ways is the same data. The kind does count: a list never equals a set, a queue or a map |
| D10 | Sets: `{1, 2}` and `{2, 1}` | Equal: the same items, in any order, each compared with this equality. Iterables that are no list or set, such as a `Queue`, use their own `==`, which is identity | See 2.3 |
| D11 | Map keys | Compared as scalars, by their own `==`; a list, map or set as key is found by identity | JSON keys are strings. A Dart map finds a list key by identity too |
| D12 | Maps with a key equality of their own: an identity map, a case-insensitive map, a `SplayTreeMap` with a comparator | Supported: compared as the bag of their entries under D11, ignoring the map's own rule | Follows from promise 3. It has a price, see 2.4 |
| D13 | Everything else: models, enums, `Decimal`, `LocalDate`, `LocalTime`, `LocalDateTime`, `OffsetDateTime`, `ZonedDateTime`, `Period`, records | Their own `==` and `hashCode` | A type defines its own value. Two traps, see 2.5 |
| D14 | Collections that contain themselves, and values nested deeper than the call stack goes | Supported: equal when no difference can be found in them, however deep one looks | See 2.6 |
| D15 | A `DateTime` in UTC and one in local time of the same moment | Equal: compared by the moment, as `isAtSameMomentAs` | See 2.5 |

### 2.1 Numbers, exactly (D4)

On the VM `int == double` converts the int to a double first, which rounds beyond 2^53. Measured:

| | VM | Web |
|---|---|---|
| `2^53 == 2^53.0` | true | true |
| `2^53 + 1 == 2^53.0` | **true** | true (the int is already rounded) |
| `2^53 == 2^53 + 1` | false | true |
| `(2^53 + 1).hashCode == (2^53.0).hashCode` | **false** | true |

So on the VM `==` is not transitive there, and two values that are `==` have different hashes: promises 1 and 2
both break, inherited from the platform. It takes an `Object?` field of free JSON holding such a number as an int
and as a double.

Decision: an int and a double are equal only when the double is a whole number that converts to exactly that int.
The check runs only after `==` already said true, so it costs unequal values nothing. On the web there is nothing to
check, and `Json.int64Value` already rejects the values that lost digits.

### 2.2 NaN (D5)

| | A. As `==` does | B. Reflexive (chosen) |
|---|---|---|
| `equals(NaN, NaN)` | false | true |
| Follows | IEEE 754, Dart's `==`, records, `package:collection` | Java's `Double.equals` and `Arrays.equals`, Kotlin data classes, C#'s `Double.Equals`, JavaScript's `Object.is`, `Map` and `Set` |
| Promise 1 | Broken: a value that holds NaN does not equal its copy | Kept |
| In a `HashSet` | Adding `[NaN]` three times gives three elements (measured); none can be found again | One element |
| Change detection | `next != previous` stays true forever | Settles |
| Cost | The identity shortcut is unsound, see below | `equals(NaN, NaN)` differs from `NaN == NaN`; the generated `==` of a `double` field has to call it too |

Under A the shortcut `identical(a, b) → true` gives a different answer than walking the values would. Measured in
the code before this decision, with `x = [NaN]`: `equals(x, x)` is true and `equals(x, [...x])` is false. The answer depends on
whether the caller happened to pass the same object, which breaks promise 3. Being consistent under A means giving up
the shortcut for every collection and every model, and that shortcut is the largest saving there is.

B keeps the shortcut sound. The hash of NaN then has to be one constant: on the VM NaNs with different bits have
different hash codes (measured). NaN is not a JSON value, so it only ever comes from a calculation in the client.

Platform note: `identical(NaN, NaN)` is true on the VM and false in JavaScript, so neither option may lean on it.

### 2.3 Sets (D10)

A set is a bag of items without order, so two sets are equal when their items pair off one to one. The items are
compared with this equality, not with the set's own: a set of two lists `[1]` holds two items (a set finds a list
by identity), and equals a set of `[1]` and `[1.0]`. Equal items can stand in for each other, so pairing needs no
search, only a count per item.

As with maps (D12), the lookup of a set is never used: a `SplayTreeSet` with a case-insensitive comparator or an
identity set would answer by its own rule. The steps are those of a map: the sets are walked side by side, and only
from the first pair that differs are the items of one counted in an index and taken out by those of the other
(section 3). The hash is the unordered sum of the hashes of the items.

The generator emits a `List` for `uniqueItems` and for `set<T>`, so no model holds a set today; a hand-written
set, or one that a later slice emits, compares by content.

### 2.4 Maps with a key equality of their own (D12)

A map literal and a decoded JSON object have unique keys under `==`. An identity map can hold two keys that are
`==`, and a case-insensitive map finds `'A'` when asked for `'a'`. Looking keys up in the other map
(`b.containsKey(k)`, `b[k]`) trusts that map's own rule, so it gives wrong answers for these; and there is no way to
ask a map which rule it uses.

Supporting them means never using the map's own lookup. Section 3 does that without paying for it in the common
case; the price that remains is in the measurements of section 4: a mismatch in the first entry, and equal maps in
another key order. Not supporting them makes those two cases as fast as a plain lookup, and leaves a documented
wrong answer for input no generated model produces. Chosen: supported.

### 2.5 Traps in a type's own `==` (D13)

- **`DateTime`** compares the instant *and* whether it is UTC: `DateTime.utc(2020, 1, 1, 12)` does not equal its own
  `toLocal()` (measured). Here they are equal (D15): one moment, as `Instant` has it, and the hash is that of
  `microsecondsSinceEpoch`. The check runs only after `==` said false, so it costs equal values nothing. No model
  holds a `DateTime`: an `instant` is an `Instant`, so `2026-10-31T09:30:00+01:00` and `2026-10-31T08:30:00Z`
  decode to equal values.
- **`OffsetDateTime` and `ZonedDateTime`** compare the clock, the offset and the zone, as `java.time` does: 09:30+01:00
  and 08:30Z are one moment, but not equal, because the offset is part of the value (K2.3). `isAtSameMomentAs` and
  `compareTo` compare the moment, as `minimumOf` and `maximumOf` do (D3.7).
- **Records** compare their fields with `==`, so `([1],) == ([1],)` is false, and stay so: a record has to bring a
  good `==` and `hashCode` of its own, and Dart cannot list the fields of any record (decision of the owner). A
  generated model holds no record.

### 2.6 Depth and collections that contain themselves (D14)

Two things overflowed the stack: a collection that contains itself, and a value nested deeper than the call stack
goes, which is sooner on the web. Neither throws now.

- **Up to 256 levels of collections** the comparison recurses, as before: no extra work for any real value.
- **Deeper, a worklist takes over**: the pairs still to compare go on a list instead of the call stack. Lists, and
  maps whose keys are equal in the same order and unique, add their items to it, so values a hundred thousand levels
  deep compare on the VM and on the web. Maps in another key order and sets are matched as in section 3, on the call
  stack: a thousand levels of those are tested.
- **A pair of collections met again is not compared again.** It is taken as equal: if it is not, some other pair
  shows that, and the answer is false anyway. So two values are equal when no difference can be found in them
  however deep one looks (bisimulation): `a = [a]` equals `b = [b]` and `c = [[c]]`, and `[1, ...]` that contains
  itself does not equal `[2, ...]` that contains itself. This is still an equivalence relation.
- **The hash looks 64 levels deep.** Below that a collection adds only its kind. Equal values are equal to every
  depth, so their hashes still agree, and the hash ends, also of a collection that contains itself.

The tracking costs nothing above 256 levels: it starts with the worklist. Throwing for a cycle instead was the other
option; equal-when-no-difference-is-found answers more, and keeps promise 4.

## 3. The steps

Cheapest and most decisive checks first; stop at the first difference; allocate nothing unless the fast path fails.

```
equals(a, b, depth = 0):
    if identical(a, b)      → true                  # O(1); sound only because equality is reflexive (D5)
    if a is a List          → b is a List and (depth < 256 ? listEquals(a, b, depth + 1) : worklist(a, b))
    if a is a Set           → b is a Set  and (depth < 256 ? setEquals(a, b, depth + 1)  : worklist(a, b))
    if a is a Map           → b is a Map  and (depth < 256 ? mapEquals(a, b, depth + 1)  : worklist(a, b))
    → scalarEquals(a, b)                            # null against a value, or a scalar against a collection: false

scalarEquals(a, b):
    if a == b:
        if one is an int and the other a double, on a platform with real ints:          # D4, the VM
            → the double is not 2^63 and double.toInt() == the int                     # toInt() saturates at 2^63
        → true
    if a is a double        → a is NaN and b is NaN                                     # D5
    → a and b are DateTimes of the same moment                                          # D15

listEquals(a, b, depth):
    n ← a.length
    if n ≠ b.length         → false                 # before looking at any element
    for i in 0 ..< n:
        if not equals(a[i], b[i], depth) → false
    → true

mapEquals(a, b, depth):
    n ← a.length
    if n ≠ b.length         → false
    if n = 0                → true
    # Phase 1: walk both maps in their own order, entry against entry. No hashing, no allocation per entry.
    for each position, with (keyA, valueA) from a and (keyB, valueB) from b:
        if not scalarEquals(keyA, keyB):
            → indexedEquals(the entries of a from here, the entries of b from here)     # another order, or other keys
        if not equals(valueA, valueB, depth):
            if no later key of a scalarEquals keyB → false       # always so for a map with unique keys
            → indexedEquals(all entries of a, all entries of b)  # only a map with a key equality of its own
    → true

indexedEquals(entriesA, entriesB):                  # as many entries on both sides
    index ← a hash map from key to a bag of values, with scalarEquals and scalarHash as its key rule
    for (key, value) in entriesB:
        add value to index[key]
    for (key, value) in entriesA:
        take out of index[key] one value w with equals(value, w); if there is none → false
    → true

setEquals(a, b, depth):
    if a.length ≠ b.length  → false
    # Phase 1, as for maps: item against item, in their own order.
    for each position, with itemA from a and itemB from b:
        if not equals(itemA, itemB, depth):
            → countedEquals(the items of a from here, the items of b from here)
    → true

countedEquals(itemsA, itemsB):                      # as many items on both sides; the first two differ
    counts ← a hash map from item to a count, with equals and hash as its key rule; never compares the first two
    for item in itemsB:     counts[item] += 1                        # one lookup per item
    for item in itemsA:     if counts[item] is 0 or absent → false; counts[item] -= 1
    → true

worklist(a, b):                                     # deeper than 256: no call stack, and each pair only once
    pending ← [(a, b)];  seen ← no pairs
    while pending has a pair (x, y):
        if identical(x, y)                          → next
        if the kinds or lengths differ              → false
        if (x, y) is in seen                        → next             # taken as equal (D14)
        add (x, y) to seen
        if x is a List                              → add every pair of items to pending
        if x is a Map with keys equal in the same order, unique in x
                                                    → add every pair of values to pending
        if x is a Map or a Set                      → mapEquals or setEquals, with (x, y) taken as equal while it runs
        if not scalarEquals(x, y)                   → false
    → true

hash(v, depth = 0):
    if v is a collection and depth ≥ 64 → a constant for its kind                    # D14
    if v is a List          → combine, in order, hash(e, depth + 1) of every element
    if v is a Set           → combine, without order, hash(e, depth + 1) of every element
    if v is a Map           → combine, without order, combine(scalarHash(key), hash(value, depth + 1)) of every entry
    → scalarHash(v)

scalarHash(v):
    if v is NaN             → one constant                                              # D5
    if v is a DateTime      → the hash of microsecondsSinceEpoch                        # D15
    → v.hashCode
```

Why this is right:

- **Phase 1 may pair entries off as it goes.** Two maps are equal when their entries can be matched one to one.
  Removing a matching pair from both sides does not change whether the rest can be matched, so every pair phase 1
  accepts is settled, and the index only needs the entries that are left.
- **A value mismatch under equal keys is not yet "not equal".** In an identity map another entry with an equal key may
  still match. Looking for such a key further on in `a` costs a scan but no allocation, and for every ordinary map it
  finds none and the answer is false.
- **The index uses the same key rule as phase 1**, so a NaN key or a large number as key gets the same answer on both
  paths. One entry per key is stored without a bag; a bag is only made for the second value under the same key.
- **A set needs a count, not a bag.** Equal items can stand in for each other, so it does not matter which item of
  b an item of a takes. Each item is looked up once, and the pair that phase 1 found to differ is not compared again:
  in sets nested within each other either would compare everything below twice per level, which doubles the work at
  every level.
- **The hash follows the same shape**: ordered where equality is ordered, a sum where it is not, and the hash of an
  element never depends on the class of its container (D9).

## 4. Performance

Rules, in order of what they save:

1. Identity first: unchanged parts of an immutable value are shared, so most comparisons in an app end here.
2. Length before content.
3. Return at the first difference.
4. No allocation and no hashing on the path that succeeds: index loops for lists, key and value iterators for maps
   (`entries` makes a `MapEntry` per step).
5. Extra checks go on the path where `==` already said true, never before it.
6. The generator knows the types: it calls `DeepEquality` only for collections, free JSON and `double` fields, and
   compares the cheap fields first (section 5).
7. A scalar is told from a collection in two type checks: `is Iterable`, then `is List` or `is Set`, else `is Map`.
   Checking `is Set` on its own for every scalar cost a list of strings a fifth of its time, and the hash of a list of
   ints a third.

Measured by `benchmark/equality_benchmark.dart`, in nanoseconds per call: Dart 3.12 compiled
ahead of time, macOS arm64. The object is a JSON object of 12 keys with a nested list and object. *Lookup* is the
first version of `DeepEquality`, which looked keys up in the other map: as fast as comparing gets, and wrong for D4,
D5 and D12. It is kept beside the benchmark as its yardstick (section 6).

| Case | Lookup | `DeepEquality` | Ratio | Budget |
|---|---|---|---|---|
| Object, equal, same key order | 355 | 369 | 1.04 | 1.25 |
| Object, equal, other key order | 366 | 682 | 1.86 | 2.30 |
| Object, last value differs | 363 | 384 | 1.06 | 1.25 |
| Object, first value differs | 31 | 119 | 3.80 | 4.50 |
| List of 50 objects, equal | 18,626 | 18,802 | 1.01 | 1.25 |
| `List<int>` of 1000, equal | 3,641 | 3,122 | 0.86 | 1.00 |
| `Uint8List` of 1000, equal | 3,487 | 2,915 | 0.84 | 1.00 |
| `List<String>` of 200, equal | 1,741 | 1,794 | 1.03 | 1.25 |
| Hash of the list of 50 objects | 16,404 | 13,578 | 0.83 | 1.05 |
| Hash of the object | 317 | 268 | 0.84 | 1.05 |
| Hash of the `List<int>` of 1000 | 7,198 | 3,836 | 0.53 | 0.70 |

The second and fourth rows are the price of D12: the index, and the scan for another equal key. Building the index
for every map, rather than only where the walk side by side stops, was measured as well: about 1.8 times slower for
equal maps in the same key order, which is what one serializer produces.

The hash walks a list by index and a map by its key and value iterators, and adds each value with one step of the
hash that `Object.hash` is made of. `Object.hash` itself finishes at every call: with it a list of 1000 ints took
1.27 times the yardstick, and now half.

The depth that every comparison and hash now counts, and the check for a set, are in these numbers. Sets and the
worklist have no case of their own: no generated model holds a set, and no real value is 256 levels deep.

Not done, and only worth doing with a measurement that asks for it: comparing typed data in words instead of
elements, caching the hash of a model, a loop per element type.

## 5. Generated code

- **Cheap fields first.** `==` of a model compares the fields that are one value first, in the order of the schema,
  and the collections last, so `Shipment` compares `lineCount` before it walks `lines`: the same answer, and a
  difference found sooner. `hashCode` takes the fields in the order of the schema.
- **`double` fields** go through `DeepEquality`, as a collection does: `weight == other.weight` is false for NaN,
  while `identical(this, other)` in the same `==` says true, the aliasing problem of 2.2. So a model with NaN in such
  a field equals its copy, and has its hash; `check/round_trip.dart` of the compile test of the generator checks it.
- **`other is Shipment` is symmetric** only because the models are `final`; keep it that way, or compare
  `runtimeType`.
- **Collections are unmodifiable, by their type.** A field holds a `FrozenList`, `FrozenMap`, `FrozenBytes` or
  `FrozenJson` of `fabrio_core`: extension types, so the list itself while the app runs, at no cost, and the
  constructor stays `const`. A plain `List` does not compile there, so whoever builds a model chooses:
  `FrozenList.of(lines)` copies, `FrozenList.constant([...])` keeps a `const` list, which cannot change, and
  `FrozenMap.json` and `FrozenJson.of` copy free JSON, also within. `decode` gives them unmodifiable already, without
  a copy. So changing the list a model was built with changes neither the model nor its hash, and a model in a
  `HashSet` stays findable. What the type cannot stop: `FrozenList.constant` outside a `const` context keeps a list
  that can change, and so does a cast; `prefer_const_constructors` catches the first when `const` was forgotten.
  Copying in the constructor instead was measured too, and rejected: it costs every `const`, in widgets, defaults and
  constants, and a copy at every construction. `check/round_trip.dart` checks both ways of building.

## 6. Testing

**Laws, as property tests** over generated values, on the VM and in Chrome, in the group *laws* of `test/deep_equality_test.dart`:

| Law | Check |
|---|---|
| Reflexive | `equals(a, a)`, and `equals(a, copy(a))` |
| Symmetric | `equals(a, b) == equals(b, a)` |
| Transitive | over every triple of a pool of scalars |
| Hash agrees | `equals(a, b)` implies `hash(a) == hash(b)` |
| No aliasing | the answer for `(a, a)` equals the answer for `(a, copy(a))` |
| No implementation | the answer survives another list class, another map class and another key order |

**A reference**, in the same group: section 2 written a second time as the simplest code that can be right. It is
recursive, pairs map entries and set items by trying each against each, and compares numbers through `BigInt`. The test compares
`DeepEquality.equals` with it on 30,000 random pairs from a seeded generator, of three kinds: two independent values;
a value and a copy in another shape (maps and sets shuffled, lists and sets in another class, `1` swapped for `1.0`,
a NaN for one with other bits, a `DateTime` in UTC or local time); and such a copy with one part replaced. Independent pairs alone are almost never equal, so they
would test only one answer.

**The pool of scalars** decides what the generator can find: `null`, `true`, `false`, `0`, `1`, `1.0`, `0.0`,
`-0.0`, `0.5`, NaN with two bit patterns, infinity, `''`, `'a'`, `'A'`, `'1'`, 2^53 and 2^53 + 1 as ints, 2^53 as a
double, the largest int, 2^63 as a double, a value with its own `==`, values whose hashes collide, a list, a map and
a set that both sides share as a key, and a `DateTime` in UTC, the same moment in local time, and another moment.
Maps: literals, identity maps with keys that are `==`, and a `SplayTreeMap` with a comparator. Sets: linked and hashed,
with items that can be equal to each other.

**One example per decision**, in the group *DeepEquality* of the same file, named after it, so that a failing test says which
decision broke. The group *map paths* has one for every branch of `mapEquals`, and the group *depth* the values deeper than
the call stack and those that contain themselves (D14), which the reference cannot compare: it recurses. The examples of D4 run on the VM only:
the web cannot represent 2^53 + 1. A NaN with other bits is built from its bytes: a constant NaN has the bits of
`double.nan`, and a hash that is combined only keeps the lowest bits of a hash code, where a negated NaN is the same.

### Speed

A change that makes `DeepEquality` slower fails `tool/ci.sh`, in two ways.

**Work, counted**, in the group *work* of `test/deep_equality_test.dart`: the calls of `==` and `hashCode` of the values, which are the
same on every machine and in every run. Equal maps in the same key order compare each key and each value once and
hash nothing; a map in another key order takes a few calls for each entry; a difference ends the walk. Sets
likewise: in the same order each item once, in another a few calls per item. A change that
makes the work grow fails here exactly, on the VM and in Chrome.

**Time, against a budget**, in `benchmark/equality_benchmark.dart`, which `tool/ci.sh` compiles and runs: the cases
of section 4. A time says more about the machine than about the code, so each case is measured twice on the same
values, with `DeepEquality` and with a yardstick, the *Lookup* version in `benchmark/src/lookup_equality.dart`. The
ratio of the two is compared with the budget of the case; a case over its budget in three measurements fails the
build. Whoever made it slower then chooses, and the choice is in the diff: make it as fast as it was, or raise the
budget and say in the commit what the change brings that is worth the time.

A budget is the ratio that was measured and a quarter on top, for what differs between machines and runs. So the
benchmark catches a case that became a quarter slower, not one that became a tenth slower without doing more work.
Lower a budget when a change makes its case faster: otherwise the next change can spend the gain unseen. The budgets
were measured on macOS arm64; a CI machine of another kind may measure other ratios, which then are the ones to set.

## 7. What is left

| Change | Why |
|---|---|
| A `Set` in the models, once the generator emits one for `uniqueItems` or `set<T>` | D10: the equality is ready; the generator emits a `List` |
| Deep matching without the call stack, for maps in another key order and sets | 2.6: only lists and maps in the same key order go on the worklist; a thousand levels of the others are tested, and no real value comes near |
