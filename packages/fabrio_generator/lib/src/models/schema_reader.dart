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

import '../emit/dart_enum_naming.dart';
import '../emit/dart_naming.dart';
import '../pipeline/problem.dart';
import '../contract/contract_terms.dart';
import '../contract/contract_typing.dart';
import 'schema_ir.dart';
import 'property_ir.dart';
import 'property_naming.dart';
import 'type_ir.dart';

/// A schema node of the document and where it is.
typedef _Node = ({Map<String, Object?> node, String pointer});

/// Reads the schemas of one OpenAPI 3.0 or 3.1 document that become models.
///
/// Each schema that [component] is given becomes one, and so does each schema it refers to. A schema under
/// `components/schemas` is named after its key; an inline schema after where it is, such as `DecideShipmentDecision`
/// for the property `decision` of `DecideShipment`. An alias, such as `ShipmentId` (a uuid), becomes no model: a
/// property that refers to it takes its type and its constraints.
final class SchemaReader {
  static const _unionIsOneOf = 'a union must be a oneOf with a discriminator';

  /// The OpenAPI types of a scalar.
  static const _scalarTypes = {
    OpenApiValue.string,
    OpenApiValue.integer,
    OpenApiValue.number,
    OpenApiValue.boolean,
  };

  /// The keywords that decide the type of a schema, rather than describe or bound it.
  static const _typeKeys = [
    OpenApiKey.ref,
    OpenApiKey.type,
    OpenApiKey.nullable,
    OpenApiKey.format,
    OpenApiKey.enumValues,
    OpenApiKey.properties,
    OpenApiKey.items,
    OpenApiKey.additionalProperties,
    OpenApiKey.allOf,
    OpenApiKey.oneOf,
    OpenApiKey.anyOf,
    OpenApiKey.discriminator,
  ];

  /// The kind of each contract scalar that decides it, where OpenAPI may say less.
  static const _contractKinds = {
    ContractScalar.int32: TypeScalarKind.int32,
    ContractScalar.int64: TypeScalarKind.int64,
    ContractScalar.decimal: TypeScalarKind.decimal,
    ContractScalar.float64: TypeScalarKind.float64,
    ContractScalar.date: TypeScalarKind.date,
    ContractScalar.localTime: TypeScalarKind.localTime,
    ContractScalar.instant: TypeScalarKind.dateTime,
    ContractScalar.offsetDateTime: TypeScalarKind.offsetDateTime,
    ContractScalar.zonedDateTime: TypeScalarKind.zonedDateTime,
    ContractScalar.localDateTime: TypeScalarKind.localDateTime,
    ContractScalar.duration: TypeScalarKind.duration,
    ContractScalar.period: TypeScalarKind.period,
    ContractScalar.json: TypeScalarKind.json,
    ContractScalar.uuid: TypeScalarKind.uuid,
    ContractScalar.bytes: TypeScalarKind.bytes,
  };

  /// The name under `sources`.
  final String source;
  final Map<String, Object?> root;

  /// Appended to every model name.
  final String suffix;
  final ContractTyping typing;

  /// The Dart names of the properties.
  final PropertyNames names;
  final Problems problems;

  final Map<String, SchemaIR> _schemas = {};

  /// What each Dart name is given to, a schema or a case of a union, so that two of them never get one name.
  final Map<String, String> _dartNames = {};

  /// Where the schema of each key is; filled before a schema is read, so that a schema that refers to itself is read
  /// once, and so that an inline schema and a component schema never share a key.
  final Map<String, String> _pointers = {};

  /// The aliases being resolved now, outer first: one that is reached again contains itself.
  final List<String> _resolving = [];

  /// The schemas whose `pattern` is checked, by pointer: an alias is read again for each property that refers to it.
  final Set<String> _patternsChecked = {};

  /// The keys of the schemas that no Dart name can be made of, each reported once.
  final Set<String> _unnamed = {};

  SchemaReader({
    required this.source,
    required this.root,
    required this.suffix,
    required this.typing,
    required this.names,
    required this.problems,
  });

  /// The schemas read, in the order of their keys.
  Map<String, SchemaIR> get schemas => {for (final key in _schemas.keys.toList()..sort()) key: _schemas[key]!};

  /// Reads the schema [key] under `components/schemas` as a model, and each schema it refers to; an alias, or a key
  /// without a schema, gives none.
  void component(String key) {
    final node = _map(_map(_map(root[OpenApiKey.components])[OpenApiKey.schemas])[key]);
    if (_isNamed(node)) {
      _component(key);
    }
  }

  /// Whether the schema [node] becomes a Dart type of its own.
  static bool _isNamed(Map<String, Object?> node) =>
      node.containsKey(OpenApiKey.enumValues) ||
      node.containsKey(OpenApiKey.properties) ||
      node.containsKey(OpenApiKey.allOf) ||
      _isUnion(node);

  static bool _isUnion(Map<String, Object?> node) =>
      node.containsKey(OpenApiKey.discriminator) && _alternatives(node) != null;

  /// The `oneOf` of [node], else its `anyOf`, else null.
  static List<Object?>? _alternatives(Map<String, Object?> node) => switch ((
    node[OpenApiKey.oneOf],
    node[OpenApiKey.anyOf],
  )) {
    (final List<Object?> oneOf, _) => oneOf,
    (_, final List<Object?> anyOf) => anyOf,
    _ => null,
  };

  void _component(String key) {
    final node = _map(_map(_map(root[OpenApiKey.components])[OpenApiKey.schemas])[key]);
    final pointer = '${OpenApiValue.schemaPointer}${_escape(key)}';
    final base = DartNaming.typeName(key);
    if (base.isEmpty) {
      // Reported once, also when it is referred to again.
      if (_unnamed.add(key)) {
        problems.error(
          message: 'the schema key "$key" has no letter or digit to name a model after',
          source: source,
          pointer: pointer,
        );
      }

      return;
    }

    _named(node, pointer, key: key, base: base, component: true);
  }

  /// Reads [node] as the model [key], named [base] and the suffix, unless it is read already. Only a component schema
  /// maps with the contract: an inline one has no mapping of its own.
  void _named(
    Map<String, Object?> node,
    String pointer, {
    required String key,
    required String base,
    required bool component,
  }) {
    if (_pointers[key] case final existing?) {
      if (existing != pointer) {
        problems.error(
          message: 'the schemas at $existing and at $pointer would both be the model $key',
          source: source,
          pointer: pointer,
        );
      }

      return;
    }

    _pointers[key] = pointer;
    final dartName = '$base$suffix';
    if (_taken(dartName, 'schema "$key"', pointer)) {
      return;
    }

    final description = (component ? typing.typeDescription(key) : null) ?? _string(node, OpenApiKey.description);
    // A model ends a chain of aliases: an alias may hold itself through one, as a list of models that hold the list.
    final outer = [..._resolving];
    _resolving.clear();
    try {
      _schemas[key] = _read(
        node,
        pointer,
        key: key,
        dartName: dartName,
        base: base,
        component: component,
        description: description,
      );
    } finally {
      _resolving
        ..clear()
        ..addAll(outer);
    }
  }

  SchemaIR _read(
    Map<String, Object?> node,
    String pointer, {
    required String key,
    required String dartName,
    required String base,
    required bool component,
    required String? description,
  }) {
    if (node.containsKey(OpenApiKey.enumValues)) {
      return _enum(
        node,
        pointer,
        key: key,
        dartName: dartName,
        description: description,
        extensible: component && typing.extensibleEnum(key),
      );
    }

    if (_isUnion(node)) {
      return _union(node, pointer, key: key, dartName: dartName, base: base, description: description);
    }

    return _object(
      node,
      pointer,
      key: key,
      dartName: dartName,
      base: base,
      component: component,
      description: description,
    );
  }

  SchemaObjectIR _object(
    Map<String, Object?> node,
    String pointer, {
    required String key,
    required String dartName,
    required String base,
    required bool component,
    required String? description,
  }) {
    final collected = <String, List<_Node>>{};
    final required = <String>{};
    _collect((node: node, pointer: pointer), collected, required, {});

    final properties = <PropertyIR>[];
    final used = <String>{};
    for (final MapEntry(key: wire, value: declarations) in collected.entries) {
      final value = _merged(declarations);
      final typed = _type(
        value,
        '$base${names.typePart(wire)}',
        contractType: component ? typing.propertyType(key, wire) : null,
      );
      final field = names.field(wire);
      if (field == null) {
        problems.error(
          message: 'the property "$wire" gives no name in Dart',
          source: source,
          pointer: declarations.last.pointer,
          hint:
              'name it in the option ${GeneratorOption.nameMappings(source)}, or choose another ${GeneratorOption.propertyNaming(source)}',
        );
      }

      var name = field ?? DartNaming.member(wire);
      while (!used.add(name)) {
        name = '$name\$';
      }

      properties.add(
        PropertyIR(
          wireName: wire,
          dartName: name,
          type: typed.type,
          required: required.contains(wire),
          // OpenAPI 3.0 writes `nullable: true` next to a `$ref` too.
          nullable: typed.nullable || value.node[OpenApiKey.nullable] == true,
          readOnly: typed.readOnly,
          writeOnly: typed.writeOnly,
          constraints: typed.constraints,
          description: (component ? typing.propertyDescription(key, wire) : null) ?? typed.description,
        ),
      );
    }

    return SchemaObjectIR(
      key: key,
      dartName: dartName,
      pointer: pointer,
      properties: properties,
      description: description,
    );
  }

  /// Gathers the `properties` and `required` of [schema] and of the parts of its `allOf`, also those a `$ref` points
  /// at, into one list, with each declaration of a property in order; a part that [visited] already holds is gathered
  /// once.
  void _collect(_Node schema, Map<String, List<_Node>> properties, Set<String> required, Set<String> visited) {
    if (schema.node[OpenApiKey.ref] case final String ref) {
      final target = _resolve(ref, schema.pointer);
      if (target != null && visited.add(target.pointer)) {
        _collect(target, properties, required, visited);
      }

      return;
    }

    if (schema.node[OpenApiKey.allOf] case final List<Object?> parts) {
      for (final (index, part) in parts.indexed) {
        _collect(
          (node: _map(part), pointer: '${schema.pointer}/${OpenApiKey.allOf}/$index'),
          properties,
          required,
          visited,
        );
      }
    }

    for (final MapEntry(:key, :value) in _map(schema.node[OpenApiKey.properties]).entries) {
      (properties[key] ??= []).add((
        node: _map(value),
        pointer: '${schema.pointer}/${OpenApiKey.properties}/${_escape(key)}',
      ));
    }

    if (schema.node[OpenApiKey.required] case final List<Object?> names) {
      required.addAll(names.map((name) => '$name'));
    }
  }

  /// One property that several parts of an `allOf` declare: a later part may add to what an earlier one says, such
  /// as a description or a bound, but it may not change its type or loosen a bound: the stricter bound of the parts
  /// holds (M2.8), and two different patterns or types fail.
  _Node _merged(List<_Node> declarations) {
    if (declarations case [final single]) {
      return single;
    }

    final typing = declarations.firstWhere(_hasType, orElse: () => declarations.last);
    final merged = <String, Object?>{};
    String? patternPointer;
    for (final declaration in declarations) {
      if (_hasType(declaration) && !identical(declaration, typing) && !_sameType(declaration.node, typing.node)) {
        problems.error(
          message: 'the parts of allOf give this property another type than ${typing.pointer} does',
          source: source,
          pointer: declaration.pointer,
          hint: 'declare its type in one part, and only a description or bounds in the others',
        );
        continue;
      }

      patternPointer = _mergeDeclaration(merged, declaration, patternPointer);
    }

    // At the declaration with the type, which a problem of the type points at.
    return (node: merged, pointer: typing.pointer);
  }

  /// Merges [declaration] into [merged], keeping the stricter bound of both and reporting a second, different pattern.
  String? _mergeDeclaration(Map<String, Object?> merged, _Node declaration, String? patternPointer) {
    final node = declaration.node;
    final minLength = _maxInt(_int(merged, OpenApiKey.minLength), _int(node, OpenApiKey.minLength));
    final maxLength = _minInt(_int(merged, OpenApiKey.maxLength), _int(node, OpenApiKey.maxLength));
    final minItems = _maxInt(_int(merged, OpenApiKey.minItems), _int(node, OpenApiKey.minItems));
    final maxItems = _minInt(_int(merged, OpenApiKey.maxItems), _int(node, OpenApiKey.maxItems));
    final lower = _strictestLower(
      _bound(merged, OpenApiKey.minimum, OpenApiKey.exclusiveMinimum),
      _bound(node, OpenApiKey.minimum, OpenApiKey.exclusiveMinimum),
    );
    final upper = _strictestUpper(
      _bound(merged, OpenApiKey.maximum, OpenApiKey.exclusiveMaximum),
      _bound(node, OpenApiKey.maximum, OpenApiKey.exclusiveMaximum),
    );
    final existingPattern = _string(merged, OpenApiKey.pattern);
    final nextPattern = _string(node, OpenApiKey.pattern);

    merged.addAll(node);
    if (minLength != null) {
      merged[OpenApiKey.minLength] = minLength;
    }

    if (maxLength != null) {
      merged[OpenApiKey.maxLength] = maxLength;
    }

    if (minItems != null) {
      merged[OpenApiKey.minItems] = minItems;
    }

    if (maxItems != null) {
      merged[OpenApiKey.maxItems] = maxItems;
    }

    _putBound(merged, OpenApiKey.minimum, OpenApiKey.exclusiveMinimum, lower);
    _putBound(merged, OpenApiKey.maximum, OpenApiKey.exclusiveMaximum, upper);
    return _mergePattern(merged, existingPattern, nextPattern, declaration.pointer, patternPointer);
  }

  String? _mergePattern(
    Map<String, Object?> merged,
    String? existing,
    String? next,
    String pointer,
    String? existingPointer,
  ) {
    if (existing != null && next != null && existing != next) {
      problems.error(
        message: 'the parts of allOf give this property another pattern than $existingPointer does',
        source: source,
        pointer: pointer,
        hint: 'combine the patterns into one regular expression',
      );
      merged[OpenApiKey.pattern] = existing;
      return existingPointer;
    }

    if (existing == null && next != null) {
      return pointer;
    }

    if (existing != null) {
      merged[OpenApiKey.pattern] = existing;
    }

    return existingPointer;
  }

  static int? _maxInt(int? a, int? b) => switch ((a, b)) {
    (final x?, final y?) => x >= y ? x : y,
    _ => a ?? b,
  };

  static int? _minInt(int? a, int? b) => switch ((a, b)) {
    (final x?, final y?) => x <= y ? x : y,
    _ => a ?? b,
  };

  static (num?, bool) _strictestLower((num?, bool) a, (num?, bool) b) => switch ((a.$1, b.$1)) {
    (null, null) => (null, a.$2 || b.$2),
    (final x?, null) => (x, a.$2 || b.$2),
    (null, final y?) => (y, a.$2 || b.$2),
    (final x?, final y?) when x > y => (x, a.$2),
    (final x?, final y?) when y > x => (y, b.$2),
    (final x?, _) => (x, a.$2 || b.$2),
  };

  static (num?, bool) _strictestUpper((num?, bool) a, (num?, bool) b) => switch ((a.$1, b.$1)) {
    (null, null) => (null, a.$2 || b.$2),
    (final x?, null) => (x, a.$2 || b.$2),
    (null, final y?) => (y, a.$2 || b.$2),
    (final x?, final y?) when x < y => (x, a.$2),
    (final x?, final y?) when y < x => (y, b.$2),
    (final x?, _) => (x, a.$2 || b.$2),
  };

  static void _putBound(Map<String, Object?> merged, String key, String exclusiveKey, (num?, bool) bound) {
    merged
      ..remove(key)
      ..remove(exclusiveKey);
    switch (bound) {
      case (final value?, true):
        merged[exclusiveKey] = value;
      case (final value?, false):
        merged[key] = value;
      case (null, true):
        merged[exclusiveKey] = true;
      case (null, false):
        break;
    }
  }

  static bool _hasType(_Node declaration) => _typeKeys.any(declaration.node.containsKey);

  static bool _sameType(Map<String, Object?> a, Map<String, Object?> b) =>
      _equalJson(_types(a), _types(b)) &&
      _typeKeys.where((key) => key != OpenApiKey.type).every((key) => _equalJson(a[key], b[key]));

  static bool _equalJson(Object? a, Object? b) => switch ((a, b)) {
    (final List<Object?> x, final List<Object?> y) =>
      x.length == y.length && [for (var i = 0; i < x.length; i++) i].every((i) => _equalJson(x[i], y[i])),
    (final Map<Object?, Object?> x, final Map<Object?, Object?> y) =>
      x.length == y.length && x.keys.every((key) => y.containsKey(key) && _equalJson(x[key], y[key])),
    _ => a == b,
  };

  SchemaEnumIR _enum(
    Map<String, Object?> node,
    String pointer, {
    required String key,
    required String dartName,
    required String? description,
    required bool extensible,
  }) {
    final values = <SchemaEnumValueIR>[];
    final used = <String>{};
    final wires = <String>{};
    var invalid = false;
    if (node[OpenApiKey.enumValues] is! List) {
      problems.error(message: 'enum must be a list of values', source: source, pointer: pointer);
      invalid = true;
    }

    // A nullable enum lists null among its values: `enum: [a, b, null]`.
    for (final value in _list(node, OpenApiKey.enumValues).nonNulls) {
      if (value is! String) {
        problems.error(message: 'only string enums are supported, found $value', source: source, pointer: pointer);
        invalid = true;
        continue;
      }

      // JSON Schema asks for unique values, but does not demand them: a value listed again adds nothing.
      if (!wires.add(value)) {
        problems.warning(
          message: 'the value "$value" is listed twice; the enum has it once',
          source: source,
          pointer: pointer,
        );
        continue;
      }

      final base = DartEnumNaming.value(value, extensible: extensible);
      var name = base;
      for (var i = 2; !used.add(name); i++) {
        name = '$base$i';
      }

      values.add(SchemaEnumValueIR(value, name));
    }

    // Dart has no enum without values; one that is reported already needs no second error.
    if (values.isEmpty && !invalid) {
      problems.error(message: 'an enum needs at least one string value', source: source, pointer: pointer);
    }

    return SchemaEnumIR(
      key: key,
      dartName: dartName,
      pointer: pointer,
      values: values,
      extensible: extensible,
      description: description,
    );
  }

  /// A `oneOf` with a discriminator (K2.8): each variant is a `$ref` to an object schema, with its value from
  /// `discriminator.mapping`, else the name of the schema, as OpenAPI defines.
  SchemaUnionIR _union(
    Map<String, Object?> node,
    String pointer, {
    required String key,
    required String dartName,
    required String base,
    required String? description,
  }) {
    final variants = <SchemaUnionVariantIR>[];
    // An anyOf lets more than one variant match, a discriminator picks one: K2.8 is a oneOf, inline or not.
    final alternatives = node[OpenApiKey.oneOf];
    if (alternatives is! List<Object?>) {
      problems.error(message: _unionIsOneOf, source: source, pointer: pointer);
      return SchemaUnionIR(key: key, dartName: dartName, pointer: pointer, discriminator: '', variants: variants);
    }

    const keyword = OpenApiKey.oneOf;
    final discriminator = _map(node[OpenApiKey.discriminator]);
    final property = discriminator[OpenApiKey.propertyName];
    if (property is! String) {
      problems.error(
        message: 'the discriminator of a $keyword needs a propertyName',
        source: source,
        pointer: '$pointer/${OpenApiKey.discriminator}',
      );
      return SchemaUnionIR(key: key, dartName: dartName, pointer: pointer, discriminator: '', variants: variants);
    }

    if (alternatives.isEmpty) {
      problems.error(message: 'a union needs at least one variant', source: source, pointer: pointer);
    }

    final mappingPointer = '$pointer/${OpenApiKey.discriminator}/${OpenApiKey.mapping}';
    final wires = <String, String>{};
    for (final MapEntry(:key, :value) in _map(discriminator[OpenApiKey.mapping]).entries) {
      // A variant decodes from one discriminator value: a second would fail every value it is sent with.
      if (wires['$value'] case final first?) {
        problems.error(
          message: 'the discriminator values "$first" and "$key" both map to $value; a variant has one value',
          source: source,
          pointer: mappingPointer,
        );
        continue;
      }

      wires['$value'] = key;
    }

    // The discriminator value of each variant so far, so that two never share one.
    final seen = <String, String>{};
    for (final (index, option) in alternatives.indexed) {
      final at = '$pointer/$keyword/$index';
      final ref = _map(option)[OpenApiKey.ref];
      if (ref is! String) {
        problems.error(
          message: 'every alternative of a $keyword with a discriminator must be a \$ref to an object schema',
          source: source,
          pointer: at,
        );
        continue;
      }

      final resolved = _resolve(ref, at);
      final variant = resolved?.pointer;
      final variantKey = variant == null ? null : _componentKey(variant);
      if (variantKey == null) {
        if (variant != null) {
          problems.error(
            message: 'every alternative of a $keyword with a discriminator must be a schema of components/schemas',
            source: source,
            pointer: at,
          );
        }

        continue;
      }

      if (_notAnObject(resolved!, {resolved.pointer}) case final what?) {
        problems.error(
          message:
              'every alternative of a $keyword with a discriminator must be a \$ref to an object schema; '
              '"$variantKey" is $what',
          source: source,
          pointer: at,
        );
        continue;
      }

      _component(variantKey);
      final wire = wires[ref] ?? wires[variantKey] ?? variantKey;
      if (seen[wire] case final other?) {
        problems.error(
          message: 'the variants "$other" and "$variantKey" both have the discriminator value "$wire"',
          source: source,
          pointer: at,
        );
        continue;
      }

      seen[wire] = variantKey;
      final caseName = '$base${DartNaming.pascal(variantKey)}$suffix';
      if (_taken(caseName, 'case "$variantKey" of "$key"', at)) {
        continue;
      }

      variants.add(
        SchemaUnionVariantIR(
          wire: wire,
          schema: variantKey,
          dartName: caseName,
        ),
      );
    }

    return SchemaUnionIR(
      key: key,
      dartName: dartName,
      pointer: pointer,
      discriminator: property,
      variants: variants,
      description: description,
    );
  }

  /// What [schema] is when it is no object schema, such as `an enum`; null when it is one: a schema with `properties`
  /// or `allOf`, or of type `object` without a schema of its values, which a variant without properties is. A `$ref`
  /// is what it points at; [visited] holds the pointers on the way, so that a cycle ends.
  String? _notAnObject(_Node schema, Set<String> visited) {
    final node = schema.node;
    if (node[OpenApiKey.ref] case final String ref) {
      final target = _resolve(ref, schema.pointer);
      if (target == null) {
        return 'a reference that cannot be resolved';
      }

      return visited.add(target.pointer) ? _notAnObject(target, visited) : 'a cycle of references';
    }

    if (node.containsKey(OpenApiKey.enumValues)) {
      return 'an enum';
    }

    if (_isUnion(node)) {
      return 'a union';
    }

    if (node.containsKey(OpenApiKey.properties) || node.containsKey(OpenApiKey.allOf)) {
      return null;
    }

    final types = _types(node);
    if (types.contains(OpenApiValue.object)) {
      return node[OpenApiKey.additionalProperties] is Map ? 'a map' : null;
    }

    return switch (types.where((type) => type != OpenApiValue.nullType).toList()) {
      [] => 'a schema without a type',
      [final type] => '${RegExp('^[aeiou]').hasMatch(type) ? 'an' : 'a'} $type',
      final several => 'a schema of the types $several',
    };
  }

  /// The type of the schema [schema]; an inline schema that becomes a model is named [nameHint]. [contractType], the
  /// type the contract gives the property, makes a scalar more precise where OpenAPI is less so.
  _Typed _type(_Node schema, String nameHint, {TypeExpression? contractType}) {
    final node = schema.node;
    final description = _string(node, OpenApiKey.description);
    if (node[OpenApiKey.ref] case final String ref) {
      return _reference(schema, ref, nameHint, contractType: contractType);
    }

    if (_isUnion(node)) {
      if (node[OpenApiKey.oneOf] == null) {
        problems.error(message: _unionIsOneOf, source: source, pointer: schema.pointer);
        return const _Typed(TypeScalarIR(TypeScalarKind.json));
      }

      return _Typed(
        _inline(schema, nameHint),
        description: description,
        readOnly: _readOnly(node),
        writeOnly: _writeOnly(node),
      );
    }

    if (_alternatives(node) != null) {
      return _orNull(schema, nameHint, contractType: contractType);
    }

    final types = _types(node);
    final nullable = _nullable(node);
    final named = types.where((type) => type != OpenApiValue.nullType).toList();
    final typed = _Typed.of(
      nullable: nullable,
      constraints: _constraints(schema),
      description: description,
      readOnly: _readOnly(node),
      writeOnly: _writeOnly(node),
    );
    if (named.length > 1) {
      problems.error(
        message: 'a schema with several types $types is not supported',
        source: source,
        pointer: schema.pointer,
      );
      return typed(const TypeScalarIR(TypeScalarKind.json));
    }

    if (_isNamed(node)) {
      return _namedInline(schema, nameHint, typed, contractType: contractType);
    }

    return _typeOf(schema, named.firstOrNull, nameHint, typed, contractType: contractType);
  }

  /// A `$ref`: to a schema that becomes a model, or to an alias, whose type and constraints the property takes, its
  /// own constraints winning.
  _Typed _reference(_Node schema, String ref, String nameHint, {TypeExpression? contractType}) {
    final description = _string(schema.node, OpenApiKey.description);
    final target = _resolve(ref, schema.pointer);
    if (target == null) {
      return const _Typed(TypeScalarIR(TypeScalarKind.json));
    }

    final key = _componentKey(target.pointer);
    if (key != null && _isNamed(target.node)) {
      _component(key);
      // The model is not nullable, nor only in a request or a response: the schema it is made of may be, and so is
      // each property that refers to it.
      return _Typed(
        TypeRefIR(key),
        nullable: _nullable(target.node),
        description: description ?? _string(target.node, OpenApiKey.description),
        readOnly: _readOnly(schema.node) || _readOnly(target.node),
        writeOnly: _writeOnly(schema.node) || _writeOnly(target.node),
      );
    }

    if (_resolving.indexOf(target.pointer) case final start when start >= 0) {
      final names = [
        for (final pointer in [..._resolving.sublist(start), target.pointer]) _aliasName(pointer),
      ];
      problems.error(
        message:
            'the alias "${names.first}" contains itself (${names.join(' → ')}); only a schema with properties can, '
            'as a model',
        source: source,
        pointer: schema.pointer,
      );
      return const _Typed(TypeScalarIR(TypeScalarKind.json));
    }

    _resolving.add(target.pointer);
    final _Typed inner;
    try {
      inner = _type(target, key == null ? nameHint : DartNaming.typeName(key), contractType: contractType);
    } finally {
      _resolving.removeLast();
    }

    return _Typed(
      inner.type,
      nullable: inner.nullable,
      constraints: inner.constraints.mergedWith(_constraints(schema)),
      description: description ?? inner.description,
      readOnly: inner.readOnly || _readOnly(schema.node),
      writeOnly: inner.writeOnly || _writeOnly(schema.node),
    );
  }

  /// The key of the alias at [pointer] under `components/schemas`, else the pointer itself.
  static String _aliasName(String pointer) => _componentKey(pointer) ?? pointer;

  /// `anyOf`, else `oneOf`, without a discriminator: only as "a schema or null".
  _Typed _orNull(_Node schema, String nameHint, {TypeExpression? contractType}) {
    final keyword = schema.node[OpenApiKey.anyOf] is List ? OpenApiKey.anyOf : OpenApiKey.oneOf;
    final alternatives = schema.node[keyword] as List<Object?>;
    final nonNull = [
      for (final (index, option) in alternatives.indexed)
        if (!_isNull(_map(option))) (node: _map(option), pointer: '${schema.pointer}/$keyword/$index'),
    ];
    if (alternatives.length != 2 || nonNull.length != 1) {
      problems.error(
        message: '$keyword is only supported as "<schema> or null", or as a union with a discriminator',
        source: source,
        pointer: schema.pointer,
      );
      return const _Typed(TypeScalarIR(TypeScalarKind.json));
    }

    final inner = _type(nonNull.single, nameHint, contractType: contractType);
    return _Typed(
      inner.type,
      nullable: true,
      constraints: inner.constraints.mergedWith(_constraints(schema)),
      description: _string(schema.node, OpenApiKey.description) ?? inner.description,
      readOnly: inner.readOnly || _readOnly(schema.node),
      writeOnly: inner.writeOnly || _writeOnly(schema.node),
    );
  }

  /// An inline schema that becomes a model, or an `allOf` of one part, which is that part.
  _Typed _namedInline(
    _Node schema,
    String nameHint,
    _Typed Function(TypeIR type) typed, {
    TypeExpression? contractType,
  }) {
    final node = schema.node;
    if (node[OpenApiKey.allOf] case [final Object? part] when !node.containsKey(OpenApiKey.properties)) {
      final inner = _type(
        (node: _map(part), pointer: '${schema.pointer}/${OpenApiKey.allOf}/0'),
        nameHint,
        contractType: contractType,
      );
      // What the wrapper says wins, as next to a $ref: OpenAPI 3.0 writes a description or a bound next to a reference so.
      final outer = typed(inner.type);
      return _Typed(
        inner.type,
        nullable: outer.nullable || inner.nullable,
        constraints: inner.constraints.mergedWith(outer.constraints),
        description: outer.description ?? inner.description,
        readOnly: outer.readOnly || inner.readOnly,
        writeOnly: outer.writeOnly || inner.writeOnly,
      );
    }

    return typed(_inline(schema, nameHint));
  }

  /// Whether [dartName] is given already, which is an error at [pointer]; if not, it is given to [what] now.
  bool _taken(String dartName, String what, String pointer) {
    if (_dartNames[dartName] case final existing?) {
      problems.error(message: '$existing and $what both map to $dartName', source: source, pointer: pointer);
      return true;
    }

    _dartNames[dartName] = what;
    return false;
  }

  /// A reference to the inline schema [schema] as the model [nameHint], which is read the first time.
  TypeRefIR _inline(_Node schema, String nameHint) {
    _named(schema.node, schema.pointer, key: nameHint, base: nameHint, component: false);
    return TypeRefIR(nameHint);
  }

  /// The type of a schema of the OpenAPI type [type]: a map, a list or a scalar.
  _Typed _typeOf(
    _Node schema,
    String? type,
    String nameHint,
    _Typed Function(TypeIR type) typed, {
    TypeExpression? contractType,
  }) {
    final node = schema.node;
    if (type == OpenApiValue.array) {
      final items = _type(
        (node: _map(node[OpenApiKey.items]), pointer: '${schema.pointer}/${OpenApiKey.items}'),
        '${nameHint}Item',
        contractType: _element(contractType),
      );
      if (items.nullable) {
        problems.error(
          message: 'nullable array items are not supported',
          source: source,
          pointer: '${schema.pointer}/${OpenApiKey.items}',
        );
      }

      return typed(TypeListIR(items.type, unique: node[OpenApiKey.uniqueItems] == true));
    }

    if (type == null || type == OpenApiValue.object) {
      return switch ((type, node[OpenApiKey.additionalProperties])) {
        (_, final Map<String, Object?> additional) => typed(
          TypeMapIR(_mapValue(schema, additional, nameHint, contractType: _value(contractType))),
        ),
        (null, null) => typed(const TypeScalarIR(TypeScalarKind.json)),
        _ => typed(const TypeMapIR(null)),
      };
    }

    return _scalar(schema, type, typed, contractType: contractType);
  }

  /// The type of the values of the map [schema], whose `additionalProperties` is [additional]. A value is never null:
  /// a map of the contract has no nullable values, as a list has no nullable elements.
  TypeIR _mapValue(
    _Node schema,
    Map<String, Object?> additional,
    String nameHint, {
    TypeExpression? contractType,
  }) {
    final pointer = '${schema.pointer}/${OpenApiKey.additionalProperties}';
    final value = _type((node: additional, pointer: pointer), '${nameHint}Value', contractType: contractType);
    if (value.nullable) {
      problems.error(message: 'nullable map values are not supported', source: source, pointer: pointer);
    }

    return value.type;
  }

  _Typed _scalar(_Node schema, String type, _Typed Function(TypeIR type) typed, {TypeExpression? contractType}) {
    final node = schema.node;
    if (!_scalarTypes.contains(type)) {
      problems.error(message: 'type "$type" is not supported', source: source, pointer: schema.pointer);
      return typed(const TypeScalarIR(TypeScalarKind.json));
    }

    final format =
        _string(node, OpenApiKey.format) ??
        (node.containsKey(OpenApiKey.contentMediaType) ? OpenApiValue.binary : null);
    final declared = contractType is TypeExpressionScalar ? contractType : null;
    if (_isBinary(format, declared)) {
      problems.error(
        message: 'binary content has no JSON representation (K2.11), so no model holds it',
        source: source,
        pointer: schema.pointer,
      );
      return typed(const TypeScalarIR(TypeScalarKind.json));
    }

    _checkLocal(declared, format, schema.pointer);
    final kind = _contractKinds[declared?.name] ?? _kind(type, format);
    final exact = kind == TypeScalarKind.int64 || kind == TypeScalarKind.decimal;
    final (precision, scale) = kind == TypeScalarKind.decimal ? (declared?.precision, declared?.scale) : (null, null);
    final scalar = typed(
      TypeScalarIR(
        kind,
        string: exact && type == OpenApiValue.string,
        precision: precision,
        scale: scale,
        secret: kind == TypeScalarKind.string && format == OpenApiValue.password,
      ),
    );
    if (precision == null || scale == null) {
      return scalar;
    }

    // dart:convert reads and writes a JSON number as a double: exact for up to 15 significant digits (K2.1).
    if (type == OpenApiValue.number && precision > 15) {
      problems.warning(
        message: 'a decimal($precision,$scale) sent as a JSON number is only exact up to 15 digits in this client',
        source: source,
        pointer: schema.pointer,
        hint: 'send it as a string (type: string) to keep every digit',
      );
    }

    return _Typed(
      scalar.type,
      nullable: scalar.nullable,
      constraints: scalar.constraints.mergedWith(PropertyConstraintIR(precision: precision, scale: scale)),
      description: scalar.description,
      readOnly: scalar.readOnly,
      writeOnly: scalar.writeOnly,
    );
  }

  /// A `localTime` or a `localDateTime` of the contract has no offset, and `format: time` and `format: date-time`
  /// always have one: no value is both (M3.13). Their formats are those of the OpenAPI registry without the offset.
  void _checkLocal(TypeExpressionScalar? declared, String? format, String pointer) {
    final (example, offsetFormat, localFormat) = switch (declared?.name) {
      ContractScalar.localTime => ('09:30:00', OpenApiValue.time, OpenApiValue.timeLocal),
      ContractScalar.localDateTime => ('2026-10-31T09:30:00', OpenApiValue.dateTime, OpenApiValue.dateTimeLocal),
      _ => (null, null, null),
    };
    if (example == null || format != offsetFormat) {
      return;
    }

    problems.error(
      message:
          'the contract type ${declared!.name} has no offset, such as $example, but format: $offsetFormat always has '
          'one, such as $example+01:00 (M3.13)',
      source: source,
      pointer: pointer,
      hint: 'use format: $localFormat, the format of the OpenAPI registry without an offset',
    );
  }

  static bool _isBinary(String? format, TypeExpressionScalar? declared) =>
      format == OpenApiValue.binary || declared?.name == ContractScalar.binary;

  /// The kind of an OpenAPI type and format. Without a format, an integer is an int64 and a number a decimal, so that
  /// no value passes through floating point unasked (K2.1).
  static TypeScalarKind _kind(String type, String? format) => switch ((type, format)) {
    (OpenApiValue.integer, OpenApiValue.int32) => TypeScalarKind.int32,
    (OpenApiValue.integer, _) => TypeScalarKind.int64,
    (OpenApiValue.number, OpenApiValue.float || OpenApiValue.double) => TypeScalarKind.float64,
    (OpenApiValue.number, _) => TypeScalarKind.decimal,
    (OpenApiValue.boolean, _) => TypeScalarKind.boolean,
    (_, OpenApiValue.uuid) => TypeScalarKind.uuid,
    (_, OpenApiValue.date) => TypeScalarKind.date,
    (_, OpenApiValue.timeLocal) => TypeScalarKind.localTime,
    (_, OpenApiValue.dateTime) => TypeScalarKind.dateTime,
    (_, OpenApiValue.dateTimeLocal) => TypeScalarKind.localDateTime,
    (_, OpenApiValue.duration) => TypeScalarKind.duration,
    (_, OpenApiValue.email) => TypeScalarKind.email,
    (_, OpenApiValue.uri || OpenApiValue.uriReference) => TypeScalarKind.uri,
    (_, OpenApiValue.byte) => TypeScalarKind.bytes,
    (_, OpenApiValue.int64) => TypeScalarKind.int64,
    (_, OpenApiValue.decimal) => TypeScalarKind.decimal,
    _ => TypeScalarKind.string,
  };

  /// The element of `list<T>` or `set<T>`, which makes the items of an array more precise.
  static TypeExpression? _element(TypeExpression? contractType) => switch (contractType) {
    TypeExpressionList(:final element) || TypeExpressionSet(:final element) => element,
    _ => null,
  };

  /// The value of `map<K, V>`, which makes the values of `additionalProperties` more precise.
  static TypeExpression? _value(TypeExpression? contractType) => switch (contractType) {
    TypeExpressionMap(:final value) => value,
    _ => null,
  };

  /// The constraints of [schema]. Its `pattern` is checked here, once: the client compiles it as `fabrio_core` does,
  /// and one that does not compile would fail every check of the field in the app.
  PropertyConstraintIR _constraints(_Node schema) {
    final node = schema.node;
    final pattern = _string(node, OpenApiKey.pattern);
    if (pattern != null && _patternsChecked.add(schema.pointer)) {
      try {
        RegExp(pattern, unicode: true);
      } on FormatException catch (e) {
        problems.error(
          message: 'the pattern "$pattern" is no regular expression this client can check: ${e.message}',
          source: source,
          pointer: schema.pointer,
        );
      }
    }

    // OpenAPI 3.0 makes exclusiveMinimum a flag; 3.1 makes it the bound itself.
    final (minimum, exclusiveMinimum) = _bound(node, OpenApiKey.minimum, OpenApiKey.exclusiveMinimum);
    final (maximum, exclusiveMaximum) = _bound(node, OpenApiKey.maximum, OpenApiKey.exclusiveMaximum);
    return PropertyConstraintIR(
      minLength: _int(node, OpenApiKey.minLength),
      maxLength: _int(node, OpenApiKey.maxLength),
      minItems: _int(node, OpenApiKey.minItems),
      maxItems: _int(node, OpenApiKey.maxItems),
      minimum: minimum,
      maximum: maximum,
      exclusiveMinimum: exclusiveMinimum,
      exclusiveMaximum: exclusiveMaximum,
      pattern: pattern,
      format: _string(node, OpenApiKey.format),
    );
  }

  static (num?, bool) _bound(Map<String, Object?> node, String key, String exclusiveKey) =>
      switch (node[exclusiveKey]) {
        final num bound => (bound, true),
        final exclusive => (node[key] is num ? node[key] as num : null, exclusive == true),
      };

  /// The schema that the local reference [ref] points at, as it is written; null when it points into another document
  /// or at nothing, which is reported.
  _Node? _resolve(String ref, String from) {
    if (!ref.startsWith('#/')) {
      problems.error(
        message: '\$ref "$ref" points into another document, which this generator does not read yet',
        source: source,
        pointer: from,
        hint: 'bundle the OpenAPI document into one file',
      );
      return null;
    }

    Object? node = root;
    for (final segment in ref.substring(2).split('/')) {
      node = _map(node)[_unescape(segment)];
    }

    if (node is! Map<String, Object?>) {
      problems.error(message: 'cannot resolve \$ref "$ref"', source: source, pointer: from);
      return null;
    }

    return (node: node, pointer: ref.substring(1));
  }

  /// The key of the schema at [pointer] when it is one under `components/schemas`, else null.
  static String? _componentKey(String pointer) {
    if (!pointer.startsWith(OpenApiValue.schemaPointer)) {
      return null;
    }

    final rest = pointer.substring(OpenApiValue.schemaPointer.length);
    return rest.contains('/') ? null : _unescape(rest);
  }

  static String _escape(String segment) => segment.replaceAll('~', '~0').replaceAll('/', '~1');

  static String _unescape(String segment) => segment.replaceAll('~1', '/').replaceAll('~0', '~');

  static Map<String, Object?> _map(Object? node) => node is Map<String, Object?> ? node : const {};

  static List<Object?> _list(Map<String, Object?> node, String key) => switch (node[key]) {
    final List<Object?> list => list,
    _ => const [],
  };

  static String? _string(Map<String, Object?> node, String key) => switch (node[key]) {
    final String text => text,
    _ => null,
  };

  /// OpenAPI 3.0 says `nullable: true`, 3.1 `type: [x, 'null']`; both mean the same.
  static bool _nullable(Map<String, Object?> node) =>
      node[OpenApiKey.nullable] == true || _types(node).contains(OpenApiValue.nullType);

  /// Whether [node] is a schema of null alone, `type: 'null'`.
  static bool _isNull(Map<String, Object?> node) =>
      node[OpenApiKey.type] is! List && _types(node).contains(OpenApiValue.nullType);

  /// The types that [node] names, none when it has no `type`. YAML reads `null` without quotes as no text, and it is
  /// the type `null` too (M2.8).
  static List<String> _types(Map<String, Object?> node) => switch (node[OpenApiKey.type]) {
    final String type => [type],
    final List<Object?> types => [for (final type in types) '$type'],
    null when node.containsKey(OpenApiKey.type) => const [OpenApiValue.nullType],
    _ => const [],
  };

  static bool _readOnly(Map<String, Object?> node) => node[OpenApiKey.readOnly] == true;

  static bool _writeOnly(Map<String, Object?> node) => node[OpenApiKey.writeOnly] == true;

  static int? _int(Map<String, Object?> node, String key) => switch (node[key]) {
    final int value => value,
    _ => null,
  };
}

/// The type of a schema, with whether it may be null, its constraints, its description, and whether it is only in
/// responses or only in requests. Each is the same through an alias, an `allOf` of one part, and "a schema or null".
final class _Typed {
  final TypeIR type;
  final bool nullable;
  final PropertyConstraintIR constraints;
  final String? description;
  final bool readOnly;
  final bool writeOnly;

  const _Typed(
    this.type, {
    this.nullable = false,
    this.constraints = PropertyConstraintIR.none,
    this.description,
    this.readOnly = false,
    this.writeOnly = false,
  });

  /// A function that gives a type the other parts.
  static _Typed Function(TypeIR type) of({
    required bool nullable,
    required PropertyConstraintIR constraints,
    required String? description,
    required bool readOnly,
    required bool writeOnly,
  }) =>
      (type) => _Typed(
        type,
        nullable: nullable,
        constraints: constraints,
        description: description,
        readOnly: readOnly,
        writeOnly: writeOnly,
      );
}
