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

/// The client generator of Fabrio: a Rialto contract to the Dart code of a client ([FabrioGenerator]).
///
/// [ContractFrontend] reads a contract into the [ClientIR]; [ContractRenderer] renders it, and [GeneratedFormatter]
/// formats the result. Slice 1 generates the models of each OpenAPI source; the profiles add to the IR and to the
/// renderers one slice each.
library;

export 'src/contract/contract_frontend.dart';
export 'src/contract/ir.dart';
export 'src/generator.dart';
export 'src/problems.dart';
export 'src/render/contract_renderer.dart';
export 'src/render/generated_file.dart';
