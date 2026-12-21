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

import '../emit/dart_naming.dart';
import '../emit/generated_file.dart';
import '../models/model_renderer.dart';
import '../models/schema_ir.dart';
import 'client_ir.dart';

/// Renders the client of a contract under `contract/`:
///
/// - per source, under `contract/<source>/`: `models/<schema>.g.dart`, a class, enum or union per schema with its
///   codecs in straight lines; and `validation/<schema>.g.dart`, the constraints of the contract as
///   `UiFieldValidation`; all exported by `contract/<source>.g.dart`;
/// - `contract/contract.g.dart`, which exports every source.
///
/// The files are not formatted yet: [GeneratedFormatter] does that.
final class ContractRenderer {
  final ClientIR client;

  const ContractRenderer(this.client);

  List<GeneratedFile> render() {
    final files = <GeneratedFile>[];
    final exports = <String>[];
    for (final api in client.apis) {
      final directory = DartNaming.snake(api.source);
      final models = <String>[];
      final validations = <String>[];
      for (final schema in api.schemas.values) {
        final model = 'models/${DartNaming.snake(schema.key)}.g.dart';
        models.add(model);
        files.add(GeneratedFile('contract/$directory/$model', ModelRenderer.model(api, schema)));
        if (schema is SchemaObjectIR && schema.properties.isNotEmpty) {
          final validation = 'validation/${DartNaming.snake(schema.key)}.g.dart';
          validations.add(validation);
          files.add(GeneratedFile('contract/$directory/$validation', ModelRenderer.validation(api, schema)));
        }
      }

      files
        ..add(
          GeneratedFile('contract/$directory/models.g.dart', _barrel('The models of source `${api.source}`.', models)),
        )
        ..add(
          GeneratedFile(
            'contract/$directory.g.dart',
            _barrel('The client of source `${api.source}`.', [
              '$directory/models.g.dart',
              for (final validation in validations) '$directory/$validation',
            ]),
          ),
        );
      exports.add('$directory.g.dart');
    }

    files.add(
      GeneratedFile('contract/contract.g.dart', _barrel('The client of contract `${client.name}`.', exports)),
    );
    return files;
  }

  static String _barrel(String doc, List<String> exports) {
    final b = StringBuffer()
      ..writeln(generatedHeader)
      ..writeln()
      ..writeln('/// $doc')
      ..writeln('library;')
      ..writeln();
    for (final export in exports) {
      b.writeln("export '$export';");
    }

    return b.toString();
  }
}
