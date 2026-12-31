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

import 'package:test/test.dart';
import 'package:fabrio_generator/src/emit/dart_enum_naming.dart';

void main() {
  test('value takes the last segment of a URI, and never the name of a member of an enum', () {
    expect(DartEnumNaming.value('https://errors.example.invalid/not-found/'), 'notFound');
    expect(DartEnumNaming.value('https://example.invalid'), 'httpsExampleInvalid');
    expect(DartEnumNaming.value('IN_TRANSIT'), 'inTransit');
    expect(DartEnumNaming.value('values'), r'values$');
    expect(DartEnumNaming.value('new'), r'new$');
    // An extensible enum is a class with isKnown; a closed one has no such member.
    expect(DartEnumNaming.value('isKnown'), 'isKnown');
    expect(DartEnumNaming.value('is_known', extensible: true), r'isKnown$');
    expect(DartEnumNaming.value('values', extensible: true), r'values$');
    expect(DartEnumNaming.value('known', extensible: true), 'known');
  });
}
