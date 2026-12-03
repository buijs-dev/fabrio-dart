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

import 'package:rialto_generator/rialto_generator.dart';

/// The document in [file], or in [text] under that name; a fixture that cannot be read fails the test.
LocatedDocument document(String file, {String? text}) => switch (readDocument(file, text: text)) {
  ReadDocument(:final document) => document,
  final UnreadableDocument fault => throw StateError('$fault'),
};
