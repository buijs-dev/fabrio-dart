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

import '../contract/ir.dart';
import '../naming.dart';
import 'dart_types.dart';
import 'generated_file.dart';

/// Renders the client of a contract under `contract/`:
///
/// - per source, under `contract/<source>/`: `models/<schema>.g.dart`, a class, enum or union per schema with its
///   codecs in straight lines; and `validation/<schema>.g.dart`, the constraints of the contract as
///   `UiFieldValidation`; all exported by `contract/<source>.g.dart`;
/// - `contract/contract.g.dart`, which exports every source.
///
/// The files are not formatted yet: [GeneratedFormatter] does that.
final class ContractRenderer {
  /// The OpenAPI formats a client checks, and their `UiFormat`.
  static const _formats = {
    'uuid': 'uuid',
    'date': 'date',
    'date-time': 'dateTime',
    'email': 'email',
    'uri': 'uri',
    'password': 'password',
  };

  final ClientIR client;

  const ContractRenderer(this.client);

  List<GeneratedFile> render() {
    final files = <GeneratedFile>[];
    final exports = <String>[];
    for (final api in client.apis) {
      final directory = Naming.snake(api.source);
      final models = <String>[];
      final validations = <String>[];
      for (final schema in api.schemas.values) {
        final model = 'models/${Naming.snake(schema.key)}.g.dart';
        models.add(model);
        files.add(GeneratedFile('contract/$directory/$model', _model(api, schema)));
        if (schema is ObjectSchemaIR && schema.properties.isNotEmpty) {
          final validation = 'validation/${Naming.snake(schema.key)}.g.dart';
          validations.add(validation);
          files.add(GeneratedFile('contract/$directory/$validation', _validation(api, schema)));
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

  static String _header(String source) => '$generatedHeader\n// Source: $source\n';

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

  static String _imports(DartTypes types) {
    final sdk = types.libraries.toList()..sort();
    return [
      if (sdk.isNotEmpty) '${sdk.map((library) => "import '$library';").join('\n')}\n',
      "import 'package:fabrio_core/fabrio_core.dart';\n",
      if (types.referenced.isNotEmpty) "import '../models.g.dart';\n",
    ].join('\n');
  }

  // Models

  String _model(ApiIR api, SchemaIR schema) {
    final types = DartTypes(api.schemas);
    final body = switch (schema) {
      ObjectSchemaIR() => _object(schema, types),
      EnumSchemaIR(extensible: false) => _enum(schema),
      EnumSchemaIR() => _extensibleEnum(schema),
      UnionSchemaIR() => _union(schema, types),
    };
    // A model that refers to itself needs no import.
    types.referenced.remove(schema.key);
    return '${_header('${api.source}#${schema.pointer}')}\n${_imports(types)}\n$body';
  }

  static String _enum(EnumSchemaIR schema) {
    final name = schema.dartName;
    final b = StringBuffer();
    Naming.docLines(schema.description).forEach(b.writeln);
    b.writeln('enum $name {');
    for (final value in schema.values) {
      b.writeln('  ${value.dartName}(${Naming.stringLiteral(value.wire)}),');
    }

    b
      ..writeln(';')
      ..writeln()
      ..writeln('  const $name(this.wire);')
      ..writeln()
      ..writeln('  /// The value on the wire.')
      ..writeln('  final String wire;')
      ..writeln()
      ..writeln('  /// A value that is not a member fails: the enum is closed (K2.7).')
      ..writeln('  static $name decode(Object? json) => switch (json) {');
    for (final value in schema.values) {
      b.writeln('    ${Naming.stringLiteral(value.wire)} => ${value.dartName},');
    }

    b
      ..writeln("    _ => throw JsonDecodeException('$name', json),")
      ..writeln('  };')
      ..writeln('}');
    return b.toString();
  }

  /// An extensible enum keeps a value that is not a member, and tells it apart from the members (K2.7).
  static String _extensibleEnum(EnumSchemaIR schema) {
    final name = schema.dartName;
    final b = StringBuffer();
    Naming.docLines(schema.description).forEach(b.writeln);
    if (schema.description != null) {
      b.writeln('///');
    }

    b
      ..writeln('/// Extensible: a value added later is kept as it is ([isKnown] is false), not rejected.')
      ..writeln('final class $name {')
      ..writeln('  const $name._(this.wire);')
      ..writeln();
    for (final value in schema.values) {
      b.writeln('  static const ${value.dartName} = $name._(${Naming.stringLiteral(value.wire)});');
    }

    b
      ..writeln()
      ..writeln('  /// The members this client knows.')
      ..writeln('  static const values = [${schema.values.map((value) => value.dartName).join(', ')}];')
      ..writeln()
      ..writeln('  /// The value on the wire.')
      ..writeln('  final String wire;')
      ..writeln()
      ..writeln('  bool get isKnown => values.contains(this);')
      ..writeln()
      ..writeln('  static $name decode(Object? json) => switch (json) {')
      ..writeln('    final String wire => values.firstWhere((v) => v.wire == wire, orElse: () => $name._(wire)),')
      ..writeln("    _ => throw JsonDecodeException('$name', json),")
      ..writeln('  };')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  bool operator ==(Object other) => other is $name && other.wire == wire;')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  int get hashCode => wire.hashCode;')
      ..writeln()
      ..writeln('  @override')
      ..writeln('  String toString() => wire;')
      ..writeln('}');
    return b.toString();
  }

  /// A sealed class with a case per variant; the discriminator decides which one decodes (K2.8).
  static String _union(UnionSchemaIR schema, DartTypes types) {
    final name = schema.dartName;
    final key = Naming.stringLiteral(schema.discriminator);
    final b = StringBuffer();
    Naming.docLines(schema.description).forEach(b.writeln);
    if (schema.description != null) {
      b.writeln('///');
    }

    final cases = schema.variants.map((variant) => '[${variant.dartName}]').join(', ');
    b
      ..writeln('/// One of $cases, by `${schema.discriminator}`.')
      ..writeln('sealed class $name {')
      ..writeln('  const $name();')
      ..writeln()
      ..writeln('  static Map<String, Object?> encode($name v) => switch (v) {');
    for (final variant in schema.variants) {
      final model = types.type(RefTypeIR(variant.schema));
      final wire = Naming.stringLiteral(variant.wire);
      b.writeln('    ${variant.dartName}(:final value) => {...$model.encode(value), $key: $wire},');
    }

    b
      ..writeln('  };')
      ..writeln()
      ..writeln('  /// An unknown discriminator value fails (K2.8).')
      ..writeln('  static $name decode(Object? json) {')
      ..writeln('    final j = Json.object(json);')
      ..writeln('    return switch (j[$key]) {');
    for (final variant in schema.variants) {
      final model = types.type(RefTypeIR(variant.schema));
      b.writeln('      ${Naming.stringLiteral(variant.wire)} => ${variant.dartName}($model.decode(j)),');
    }

    b
      ..writeln("      final other => throw JsonDecodeException('$name', other),")
      ..writeln('    };')
      ..writeln('  }')
      ..writeln('}');
    for (final variant in schema.variants) {
      final model = types.type(RefTypeIR(variant.schema));
      final self = variant.dartName;
      b
        ..writeln()
        ..writeln('/// A [$name] that is a [$model] (`${schema.discriminator}: ${variant.wire}`).')
        ..writeln('final class $self extends $name {')
        ..writeln('  const $self(this.value);')
        ..writeln()
        ..writeln('  final $model value;')
        ..writeln()
        ..writeln('  @override')
        ..writeln(
          '  bool operator ==(Object other) => identical(this, other) || other is $self && value == other.value;',
        )
        ..writeln()
        ..writeln('  @override')
        ..writeln('  int get hashCode => Object.hash($self, value);')
        ..writeln()
        ..writeln('  @override')
        ..writeln("  String toString() => '$self(\$value)';")
        ..writeln('}');
    }

    return b.toString();
  }

  static String _object(ObjectSchemaIR schema, DartTypes types) {
    final name = schema.dartName;
    final properties = schema.properties;
    final b = StringBuffer();
    Naming.docLines(schema.description).forEach(b.writeln);
    b.writeln('final class $name {');
    if (properties.isEmpty) {
      b.writeln('  const $name();');
    } else {
      b.writeln('  const $name({');
      for (final property in properties) {
        // Required but nullable: null is sent explicitly, and the caller decides.
        final required = property.required && !property.writeOnly;
        b.writeln(required ? '    required this.${property.dartName},' : '    this.${property.dartName},');
      }

      b.writeln('  });');
    }

    for (final property in properties) {
      b.writeln();
      for (final line in Naming.docLines(property.description)) {
        b.writeln('  $line');
      }

      if (property.readOnly) {
        b.writeln('  /// Only in responses (`readOnly`): never sent.');
      }

      if (property.writeOnly) {
        b.writeln('  /// Only in requests (`writeOnly`): never received.');
      }

      b.writeln('  final ${types.propertyType(property)} ${property.dartName};');
    }

    _encode(b, schema, types);
    _decode(b, schema, types);
    _equality(b, schema, types);
    final fields = [
      for (final property in properties) '${_inLiteral(property.wireName)}: ${_interpolate(property.dartName)}',
    ];
    b
      ..writeln()
      ..writeln('  @override')
      ..writeln("  String toString() => '$name(${fields.join(', ')})';")
      ..writeln('}');
    return b.toString();
  }

  /// What a request sends. A read-only property is never sent.
  static void _encode(StringBuffer b, ObjectSchemaIR schema, DartTypes types) {
    b
      ..writeln()
      ..writeln('  static Map<String, Object?> encode(${schema.dartName} v) => {');
    for (final property in schema.properties.where((property) => !property.readOnly)) {
      b.writeln('    ${_encodeProperty(property, types)},');
    }

    b.writeln('  };');
  }

  static String _encodeProperty(PropertyIR property, DartTypes types) {
    final key = Naming.stringLiteral(property.wireName);
    final field = 'v.${property.dartName}';
    final encoded = types.encode(property.type, 'x');
    final plain = encoded == 'x';
    final mandatory = property.required && !property.nullable;
    final optional = plain ? '$key: ?$field' : 'if ($field case final x?) $key: $encoded';
    if (mandatory && !property.writeOnly) {
      return '$key: ${types.encode(property.type, field)}';
    }

    // A write-only property that is not nullable is sent when the request has it.
    if (property.writeOnly && !property.nullable) {
      return optional;
    }

    // A required nullable property is always sent, null included.
    if (property.required) {
      return '$key: ${plain ? field : 'switch ($field) { final x? => $encoded, null => null }'}';
    }

    return optional;
  }

  /// What a response holds. A write-only property is never received.
  static void _decode(StringBuffer b, ObjectSchemaIR schema, DartTypes types) {
    final name = schema.dartName;
    final properties = schema.properties;
    b
      ..writeln()
      ..writeln('  static $name decode(Object? json) {');
    if (properties.isEmpty) {
      b
        ..writeln('    Json.object(json);')
        ..writeln('    return const $name();')
        ..writeln('  }');
      return;
    }

    b
      ..writeln('    final j = Json.object(json);')
      ..writeln('    return $name(');
    for (final property in properties) {
      final value = property.writeOnly ? 'null' : types.decodeProperty(property);
      b.writeln('      ${property.dartName}: $value,');
    }

    b
      ..writeln('    );')
      ..writeln('  }');
  }

  static void _equality(StringBuffer b, ObjectSchemaIR schema, DartTypes types) {
    final name = schema.dartName;
    final properties = schema.properties;
    b
      ..writeln()
      ..writeln('  @override')
      ..write('  bool operator ==(Object other) => identical(this, other) || other is $name');
    for (final property in properties) {
      final field = property.dartName;
      b.write(
        types.isCollection(property.type)
            ? ' && DeepEquality.equals($field, other.$field)'
            : ' && $field == other.$field',
      );
    }

    b
      ..writeln(';')
      ..writeln()
      ..writeln('  @override');
    final parts = [
      for (final property in properties)
        types.isCollection(property.type) ? 'DeepEquality.hash(${property.dartName})' : property.dartName,
    ];
    b.writeln(switch (parts) {
      [] => '  int get hashCode => ($name).hashCode;',
      [final part] => '  int get hashCode => Object.hash($name, $part);',
      _ => '  int get hashCode => Object.hashAll([$name, ${parts.join(', ')}]);',
    });
  }

  /// [text] as it reads inside a single-quoted string literal: a quote, a backslash or a dollar sign is escaped, and so
  /// is a line break, which would end the line of the literal.
  static String _inLiteral(String text) => text
      .replaceAllMapped(RegExp(r"['\\$]"), (match) => '\\${match[0]}')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');

  static String _interpolate(String identifier) => identifier.contains(r'$') ? '\${$identifier}' : '\$$identifier';

  // Validation

  static String _validation(ApiIR api, ObjectSchemaIR schema) {
    final b = StringBuffer()
      ..write(_header('${api.source}#${schema.pointer}'))
      ..writeln()
      ..writeln("import 'package:fabrio_core/fabrio_core.dart';")
      ..writeln()
      ..writeln(
        '/// The constraints of `${schema.dartName}` from the contract, for forms; the server checks them again (C4.2).',
      )
      ..writeln('abstract final class ${schema.dartName}Validation {');
    for (final (index, property) in schema.properties.indexed) {
      if (index > 0) {
        b.writeln();
      }

      final rules = _rules(property);
      b.writeln(
        rules.isEmpty
            ? '  static const ${property.dartName} = UiFieldValidation();'
            : '  static const ${property.dartName} = UiFieldValidation(${rules.join(', ')});',
      );
    }

    b.writeln('}');
    return b.toString();
  }

  static List<String> _rules(PropertyIR property) {
    final c = property.constraints;
    return [
      if (property.required && !property.nullable) 'required: true',
      if (c.minLength != null) 'minLength: ${c.minLength}',
      if (c.maxLength != null) 'maxLength: ${c.maxLength}',
      if (c.minItems != null) 'minItems: ${c.minItems}',
      if (c.maxItems != null) 'maxItems: ${c.maxItems}',
      if (property.type case ListTypeIR(unique: true)) 'uniqueItems: true',
      if (c.minimum != null) 'minimum: ${c.minimum}',
      if (c.maximum != null) 'maximum: ${c.maximum}',
      if (c.exclusiveMinimum) 'exclusiveMinimum: true',
      if (c.exclusiveMaximum) 'exclusiveMaximum: true',
      if ((c.precision, c.scale) case (final precision?, final scale?)) ...['precision: $precision', 'scale: $scale'],
      if (c.pattern != null) 'pattern: ${Naming.stringLiteral(c.pattern!)}',
      if (_formats[c.format] case final format?) 'format: UiFormat.$format',
    ];
  }
}
