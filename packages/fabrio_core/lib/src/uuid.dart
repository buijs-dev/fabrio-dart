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

/// A UUID, the Dart type of the contract scalar `uuid`: a lower-case [String] that is checked when it is parsed.
///
/// Parse text from outside with [Uuid.parse] or [Uuid.tryParse]. [Uuid.trusted] does not check, and is meant for
/// literals, such as those of tests.
extension type const Uuid.trusted(String value) implements Object {
  static final _pattern = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  /// Throws a [FormatException] for text that is no UUID.
  factory Uuid.parse(String source) => tryParse(source) ?? (throw FormatException('Invalid UUID', source));

  /// Null for text that is no UUID; upper-case digits become lower-case.
  static Uuid? tryParse(String source) {
    final normalized = source.toLowerCase();
    return _pattern.hasMatch(normalized) ? Uuid.trusted(normalized) : null;
  }
}
