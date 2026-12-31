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

import 'dart_naming.dart';

/// Turns the wire values of an enum into Dart identifiers.
abstract final class DartEnumNaming {
  /// The members that every generated enum already has.
  static const _enumMembers = {'values', 'index', 'name', 'wire'};

  /// The member that an extensible enum has besides, which is a class: whether a value is one this client knows.
  static const _extensibleMembers = {'isKnown'};

  /// The name of an enum value from its wire value; a URI gives its last path segment
  /// (`https://errors.example.invalid/not-found` gives `notFound`). An [extensible] enum also has `isKnown`.
  static String value(
    String wire, {
    bool extensible = false,
  }) {
    final uri = Uri.tryParse(wire);
    final segments = uri != null && uri.hasScheme ? uri.pathSegments.where((s) => s.isNotEmpty) : const <String>[];
    final name = DartNaming.member(segments.isEmpty ? wire : segments.last);
    final taken = _enumMembers.contains(name) || (extensible && _extensibleMembers.contains(name));
    return taken ? '$name\$' : name;
  }
}
