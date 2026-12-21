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

import '../contract/client_ir.dart';
import '../contract/contract_terms.dart';
import '../emit/dart_naming.dart';
import '../emit/generated_file.dart';
import 'model_types.dart';
import 'property_ir.dart';
import 'schema_ir.dart';
import 'type_ir.dart';

/// Renders the files of one schema of a source: `models/<schema>.g.dart` and `validation/<schema>.g.dart`, which
/// `ContractRenderer` places and exports.
abstract final class ModelRenderer {
  /// The OpenAPI formats a client checks, and their `UiFieldFormat`.
  static const _formats = {
    'uuid': 'uuid',
    'date': 'date',
    'date-time': 'dateTime',
    'email': 'email',
    'uri': 'uri',
    'password': 'password',
  };

  /// The parameter of `decode`.
  static const _decodeParameter = 'json';

  /// What `toString` shows instead of a secret.
  static const _hidden = '***';

  static String _header(String source) => '$generatedHeader\n// Source: $source\n';

  static String _imports(ModelTypes types) {
    final sdk = types.libraries.toList()..sort();
    return [
      if (sdk.isNotEmpty) '${sdk.map((library) => "import '$library';").join('\n')}\n',
      "import 'package:fabrio_core/fabrio_core.dart';\n",
      if (types.referenced.isNotEmpty) "import '../models.g.dart';\n",
    ].join('\n');
  }

  // Models

  /// The file of [schema] of [api]: a class, enum or union, with its codecs in straight lines.
  static String model(ApiIR api, SchemaIR schema) {
    final types = ModelTypes(api.schemas);
    final body = switch (schema) {
      SchemaObjectIR() => _object(schema, types),
      SchemaEnumIR(extensible: false) => _enum(schema),
      SchemaEnumIR() => _extensibleEnum(schema),
      SchemaUnionIR() => _union(schema, types),
    };
    // A model that refers to itself needs no import.
    types.referenced.remove(schema.key);
    return '${_header('${api.source}#${schema.pointer}')}\n${_imports(types)}\n$body';
  }

  static String _enum(SchemaEnumIR schema) {
    final name = schema.dartName;
    final b = StringBuffer();
    DartNaming.docLines(schema.description).forEach(b.writeln);
    b.writeln('enum $name {');
    for (final value in schema.values) {
      b.writeln('  ${value.dartName}(${DartNaming.stringLiteral(value.wire)}),');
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
      ..writeln('  static $name decode(Object? $_decodeParameter) => switch ($_decodeParameter) {');
    for (final value in schema.values) {
      // `json` is also the parameter: only the enum names the value then.
      final member = value.dartName == _decodeParameter ? '$name.${value.dartName}' : value.dartName;
      b.writeln('    ${DartNaming.stringLiteral(value.wire)} => $member,');
    }

    b
      ..writeln("    _ => throw JsonDecodeException('$name', json),")
      ..writeln('  };')
      ..writeln('}');
    return b.toString();
  }

  /// An extensible enum keeps a value that is not a member, and tells it apart from the members (K2.7).
  static String _extensibleEnum(SchemaEnumIR schema) {
    final name = schema.dartName;
    final b = StringBuffer();
    DartNaming.docLines(schema.description).forEach(b.writeln);
    if (schema.description != null) {
      b.writeln('///');
    }

    b
      ..writeln('/// Extensible: a value added later is kept as it is ([isKnown] is false), not rejected.')
      ..writeln('final class $name {')
      ..writeln('  const $name._(this.wire);')
      ..writeln();
    for (final value in schema.values) {
      b.writeln('  static const ${value.dartName} = $name._(${DartNaming.stringLiteral(value.wire)});');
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
  static String _union(SchemaUnionIR schema, ModelTypes types) {
    final name = schema.dartName;
    final key = DartNaming.stringLiteral(schema.discriminator);
    final b = StringBuffer();
    DartNaming.docLines(schema.description).forEach(b.writeln);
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
      final model = types.type(TypeRefIR(variant.schema));
      final wire = DartNaming.stringLiteral(variant.wire);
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
      final model = types.type(TypeRefIR(variant.schema));
      b.writeln('      ${DartNaming.stringLiteral(variant.wire)} => ${variant.dartName}($model.decode(j)),');
    }

    b
      ..writeln("      final other => throw JsonDecodeException('$name', other),")
      ..writeln('    };')
      ..writeln('  }')
      ..writeln('}');
    for (final variant in schema.variants) {
      final model = types.type(TypeRefIR(variant.schema));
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

  static String _object(SchemaObjectIR schema, ModelTypes types) {
    final name = schema.dartName;
    final properties = schema.properties;
    final b = StringBuffer();
    DartNaming.docLines(schema.description).forEach(b.writeln);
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
      for (final line in DartNaming.docLines(property.description)) {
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
      for (final property in properties)
        '${_inLiteral(property.wireName)}: ${_isSecret(property) ? _hidden : _interpolate(property.dartName)}',
    ];
    b
      ..writeln()
      ..writeln('  @override')
      ..writeln("  String toString() => '$name(${fields.join(', ')})';")
      ..writeln('}');
    return b.toString();
  }

  /// What a request sends. A read-only property is never sent.
  static void _encode(StringBuffer b, SchemaObjectIR schema, ModelTypes types) {
    b
      ..writeln()
      ..writeln('  static Map<String, Object?> encode(${schema.dartName} v) => {');
    for (final property in schema.properties.where((property) => !property.readOnly)) {
      b.writeln('    ${_encodeProperty(property, types)},');
    }

    b.writeln('  };');
  }

  static String _encodeProperty(PropertyIR property, ModelTypes types) {
    final key = DartNaming.stringLiteral(property.wireName);
    final field = 'v.${property.dartName}';
    final name = property.dartName;
    final encoded = types.encode(property.type, 'x', name);
    final plain = encoded == 'x';
    final mandatory = property.required && !property.nullable;
    final optional = plain ? '$key: ?$field' : 'if ($field case final x?) $key: $encoded';
    if (mandatory && !property.writeOnly) {
      return '$key: ${types.encode(property.type, field, name)}';
    }

    // A write-only property is nullable in the model, which a response fills too; a request that leaves out one that
    // is required and not nullable fails here, rather than reaching the server without it.
    if (mandatory) {
      final missing = 'throw ArgumentError.notNull(${DartNaming.stringLiteral(property.dartName)})';
      return '$key: switch ($field) { final x? => $encoded, null => $missing }';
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
  static void _decode(StringBuffer b, SchemaObjectIR schema, ModelTypes types) {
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

  /// `==` compares the fields that are one value first, and the collections last, so that it finds a difference sooner;
  /// the hash takes them in the order of the schema.
  static void _equality(StringBuffer b, SchemaObjectIR schema, ModelTypes types) {
    final name = schema.dartName;
    final properties = schema.properties;
    final compared = [
      ...properties.where((property) => !types.isCollection(property.type)),
      ...properties.where((property) => types.isCollection(property.type)),
    ];
    b
      ..writeln()
      ..writeln('  @override')
      ..write('  bool operator ==(Object other) => identical(this, other) || other is $name');
    for (final property in compared) {
      final name = property.dartName;
      // A field `other` is hidden by the parameter: only `this` reaches it then.
      final field = name == 'other' ? 'this.$name' : name;
      b.write(
        types.usesDeepEquality(property.type)
            ? ' && DeepEquality.equals($field, other.$name)'
            : ' && $field == other.$name',
      );
    }

    b
      ..writeln(';')
      ..writeln()
      ..writeln('  @override');
    final parts = [
      for (final property in properties)
        types.usesDeepEquality(property.type) ? 'DeepEquality.hash(${property.dartName})' : property.dartName,
    ];
    b.writeln(switch (parts) {
      [] => '  int get hashCode => ($name).hashCode;',
      [final part] => '  int get hashCode => Object.hash($name, $part);',
      _ => '  int get hashCode => Object.hashAll([$name, ${parts.join(', ')}]);',
    });
  }

  /// Whether [property] holds what no log should show: a password, or what only a request sends, such as a token.
  static bool _isSecret(PropertyIR property) =>
      property.writeOnly || property.constraints.format == OpenApiValue.password;

  /// [text] as it reads inside a single-quoted string literal: a quote, a backslash or a dollar sign is escaped, and so
  /// is a line break, which would end the line of the literal.
  static String _inLiteral(String text) => text
      .replaceAllMapped(RegExp(r"['\\$]"), (match) => '\\${match[0]}')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r');

  static String _interpolate(String identifier) => identifier.contains(r'$') ? '\${$identifier}' : '\$$identifier';

  // Validation

  /// The constraints of the contract on [schema] of [api], as `UiFieldValidation`.
  static String validation(ApiIR api, SchemaObjectIR schema) {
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
      if (property.type case TypeListIR(unique: true)) 'uniqueItems: true',
      if (c.minimum != null) 'minimum: ${c.minimum}',
      if (c.maximum != null) 'maximum: ${c.maximum}',
      // An exclusive flag of OpenAPI 3.0 without its bound bounds nothing.
      if (c.exclusiveMinimum && c.minimum != null) 'exclusiveMinimum: true',
      if (c.exclusiveMaximum && c.maximum != null) 'exclusiveMaximum: true',
      if ((c.precision, c.scale) case (final precision?, final scale?)) ...['precision: $precision', 'scale: $scale'],
      if (c.pattern != null) 'pattern: ${DartNaming.stringLiteral(c.pattern!)}',
      if (_formats[c.format] case final format?) 'format: UiFieldFormat.$format',
    ];
  }
}
