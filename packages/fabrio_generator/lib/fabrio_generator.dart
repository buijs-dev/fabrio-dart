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

/// The client generator of Fabrio: a Rialto contract and the documents of its sources to Dart.
library;

export 'src/emit/generated_file.dart' show GeneratedFile, GeneratedFormatter;
export 'src/pipeline/generator.dart' show FabrioGenerator;
export 'src/pipeline/problem.dart' show Problem, ProblemSeverity, Problems;
