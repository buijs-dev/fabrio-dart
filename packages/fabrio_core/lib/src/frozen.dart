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

import 'dart:typed_data';

import 'json.dart';

/// A list that cannot change, as the collections of a model are: its type says so, and costs nothing, as it is the
/// list itself while the app runs. So a model keeps a `const` constructor and still holds no list that someone else
/// can change.
///
/// [FrozenList.of] copies; [FrozenList.constant] does not, for a `const` list, which cannot change, or a list that
/// is unmodifiable already, such as one that [Json] decoded. Outside a `const` context `FrozenList.constant([1])`
/// keeps a list that can change: use [FrozenList.of] there.
extension type const FrozenList<E>._(List<E> _items) implements List<E> {
  /// [items] as they are, not copied: a `const` list, or one that is unmodifiable already.
  const FrozenList.constant(List<E> items) : this._(items);

  /// An unmodifiable copy of [items].
  FrozenList.of(Iterable<E> items) : this._(List<E>.unmodifiable(items));
}

/// A map that cannot change, as [FrozenList] is a list that cannot change; [FrozenMap.json] for a free JSON object,
/// unmodifiable also within.
extension type const FrozenMap<K, V>._(Map<K, V> _entries) implements Map<K, V> {
  /// [entries] as they are, not copied: a `const` map, or one that is unmodifiable already.
  const FrozenMap.constant(Map<K, V> entries) : this._(entries);

  /// An unmodifiable copy of [entries]. A value that is a list or a map stays as it is: give it a type of its own,
  /// as `FrozenMap<String, FrozenList<int>>`, or use [FrozenMap.json].
  FrozenMap.of(Map<K, V> entries) : this._(Map<K, V>.unmodifiable(entries));

  /// An unmodifiable copy of the free JSON object [object], also within, as [Json.objectValue] decodes one.
  static FrozenMap<String, Object?> json(Map<String, Object?> object) => Json.objectValue(object);
}

/// Bytes that cannot change, as [FrozenList] is a list that cannot change.
extension type const FrozenBytes._(Uint8List _bytes) implements Uint8List {
  /// [bytes] as they are, not copied: bytes that are unmodifiable already, such as a view from
  /// [Uint8List.asUnmodifiableView].
  const FrozenBytes.constant(Uint8List bytes) : this._(bytes);

  /// An unmodifiable copy of [bytes].
  FrozenBytes.of(List<int> bytes) : this._(Uint8List.fromList(bytes).asUnmodifiableView());
}

/// Any JSON value that cannot change, also within: the value of a schema without a type. It may be null, as null is a
/// JSON value. [value] is the value itself.
extension type const FrozenJson._(Object? value) {
  /// [value] as it is, not copied: a `const` value, or one that is unmodifiable already, also within.
  const FrozenJson.constant(Object? value) : this._(value);

  /// An unmodifiable copy of [value], also within, as [Json.anyValue] decodes one.
  factory FrozenJson.of(Object? value) => Json.anyValue(value);
}
