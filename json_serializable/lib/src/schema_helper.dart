// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart' hide FunctionType;
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import 'enum_utils.dart';
import 'field_helpers.dart';
import 'helper_core.dart';
import 'json_key_utils.dart';
import 'json_literal_generator.dart';
import 'shared_checkers.dart';
import 'type_helpers/config_types.dart';
import 'utils.dart';

mixin SchemaHelper implements HelperCore {
  Field createJsonSchema() {
    final generatedSchemas = <String, Map<String, dynamic>>{};
    final rootType = element.thisType.promoteNonNullable();
    final mainSchema = _generateSchemaForProperties(
      element,
      config,
      element.displayName,
      generatedSchemas,
      seenTypes: {rootType},
      rootType: rootType,
    );

    final schema = {
      r'$schema': 'https://json-schema.org/draft/2020-12/schema',
      ...mainSchema,
      if (generatedSchemas.isNotEmpty) r'$defs': generatedSchemas,
    };

    return Field(
      (f) => f
        ..name = '_\$${element.name}JsonSchema'
        ..modifier = FieldModifier.constant
        // TODO: use code_builder once it supports encoding keys correctly
        ..assignment = Code(jsonLiteralAsDart(schema)),
    );
  }
}

Iterable<_PropertyInfo> _propertiesFor(
  ClassElement element,
  ClassConfig config,
) {
  final sortedFields = createSortedFieldSet(
    element,
    keepObjectMemberOverride: hasJsonKeyAnnotation,
  );
  recordFieldOverrideChains(element, sortedFields);
  final accessibleFields = sortedFields.where((f) {
    final jsonKey = jsonKeyForField(f, config);

    if (!f.isPublic &&
        !jsonKey.explicitYesFromJson &&
        !jsonKey.explicitYesToJson) {
      return false;
    }

    if (jsonKey.explicitNoToJson) {
      return false;
    }

    // Fields without a getter are not included.
    if (f.getter == null) {
      return false;
    }

    // Writable fields are included.
    if (f.setter != null ||
        element.lookUpSetter(name: f.name!, library: element.library) != null) {
      return true;
    }

    // Getter-only fields are included if explicitly annotated for `toJson`...
    if (jsonKey.includeToJson == true) {
      return true;
    }

    // ...or if they are a constructor parameter.
    return config.ctorParams.any((p) => p.name == f.name);
  });

  return accessibleFields.map((FieldElement field) {
    final jsonKey = jsonKeyForField(field, config);
    final name = jsonKey.name;
    final annotations = jsonKeyAnnotation(field);

    // Default Value validation logic...
    DartObject? defaultValueObj;
    if (!annotations.isNull) {
      final ignore = annotations.read('ignore').literalValue as bool? ?? false;
      if (ignore) return null;

      final defaultValueField = annotations.read('defaultValue');
      if (!defaultValueField.isNull) {
        defaultValueObj = defaultValueField.objectValue;
      }
    }

    // Constructor param default
    final param = config.ctorParams
        .where((p) => p.name == field.name)
        .singleOrNull;

    if (defaultValueObj == null && param != null && param.hasDefaultValue) {
      defaultValueObj = param.computeConstantValue();
    }

    // A property declared with accessors has no doc comment on its field.
    final description = _docCommentText(
      field.documentationComment ??
          field.getter?.documentationComment ??
          field.setter?.documentationComment,
    );

    bool calculateIsRequired() {
      if (jsonKey.required) return true;
      if (defaultValueObj != null) return false;
      if (param != null) {
        if (param.hasDefaultValue) return false;
        return param.isRequiredPositional || param.isRequiredNamed;
      }
      if (field.hasInitializer) return false;
      return field.type.nullabilitySuffix == NullabilitySuffix.none;
    }

    return _PropertyInfo(
      name,
      field.type,
      isRequired: calculateIsRequired(),
      disallowNullValue: jsonKey.disallowNullValue,
      defaultValue: defaultValueObj,
      description: description,
    );
  }).whereType<_PropertyInfo>();
}

/// Returns the text of the doc [comment] without its `///` or `/** */`
/// delimiters.
String? _docCommentText(String? comment) {
  if (comment == null) return null;

  var text = comment.trim();
  final isBlock = text.startsWith('/**');
  if (isBlock) {
    text = text.substring(3);
    if (text.endsWith('*/')) {
      text = text.substring(0, text.length - 2);
    }
  }

  // Only a block comment has a leading `*` on continuation lines. In a `///`
  // comment a leading `*` is a Markdown list marker.
  final linePrefix = isBlock ? '*' : '///';
  return text
      .split('\n')
      .indexed
      .map((entry) {
        final (index, rawLine) = entry;
        var line = rawLine.trim();
        if ((!isBlock || index > 0) && line.startsWith(linePrefix)) {
          line = line.substring(linePrefix.length);
          if (line.startsWith(' ')) {
            line = line.substring(1);
          }
        }
        return line;
      })
      .join('\n')
      .trim();
}

Map<String, dynamic> _generateSchemaForProperties(
  ClassElement element,
  ClassConfig config,
  String typeName,
  Map<String, Map<String, dynamic>> generatedSchemas, {
  required Set<DartType> seenTypes,
  required DartType rootType,
}) {
  final schemaProperties = <String, dynamic>{};
  final required = <String>[];

  final properties = _propertiesFor(element, config);

  for (final property in properties) {
    final propertySchema = _getPropertySchema(
      property.type,
      generatedSchemas,
      seenTypes: seenTypes,
      rootType: rootType,
      allowNull: !property.disallowNullValue,
    );

    if (property.description != null) {
      propertySchema['description'] = property.description;
    }

    // Default value handling
    if (property.defaultValue != null) {
      final defaultValue = _defaultValue(property.defaultValue!, property.type);
      if (defaultValue != _noMatch) {
        propertySchema['default'] = defaultValue;
      }
    }

    schemaProperties[property.name] = propertySchema;

    if (property.isRequired) {
      required.add(property.name);
    }
  }

  return {
    'type': 'object',
    'properties': schemaProperties,
    if (required.isNotEmpty) 'required': required,
  };
}

/// Returns the schema for [rawType].
///
/// A nullable [rawType] also accepts `null`, unless [allowNull] is `false`.
/// Fields with `JsonKey.disallowNullValue` pass `false`: `null` is rejected
/// by `fromJson` and left out by `toJson`.
Map<String, dynamic> _getPropertySchema(
  DartType rawType,
  Map<String, Map<String, dynamic>> generatedSchemas, {
  Set<DartType> seenTypes = const {},
  required DartType rootType,
  bool allowNull = true,
}) {
  final schema = _getNonNullableSchema(
    rawType.promoteNonNullable(),
    generatedSchemas,
    seenTypes: seenTypes,
    rootType: rootType,
  );
  return allowNull && rawType.isNullableType ? _allowNull(schema) : schema;
}

/// Returns [schema] modified to also accept `null`.
Map<String, dynamic> _allowNull(Map<String, dynamic> schema) {
  if (schema['type'] case final String type) {
    return {
      ...schema,
      'type': [type, 'null'],
    };
  }
  if (schema['enum'] case final List<Object?> values) {
    return values.contains(null)
        ? schema
        : {
            ...schema,
            'enum': [...values, null],
          };
  }
  return {
    'anyOf': [
      schema,
      {'type': 'null'},
    ],
  };
}

Map<String, dynamic> _getNonNullableSchema(
  DartType type,
  Map<String, Map<String, dynamic>> generatedSchemas, {
  required Set<DartType> seenTypes,
  required DartType rootType,
}) {
  if (seenTypes.contains(type)) {
    if (type == rootType) {
      return {r'$ref': '#'};
    }
    final element = type.element;
    if (element != null) {
      return {r'$ref': '#/\$defs/${element.displayName}'};
    }
  }

  final isCollection =
      coreIterableTypeChecker.isAssignableFromType(type) ||
      coreMapTypeChecker.isAssignableFromType(type);

  final newSeenTypes = isCollection ? seenTypes : {...seenTypes, type};

  if (coreStringTypeChecker.isExactlyType(type)) {
    return {'type': 'string'};
  }
  if (type.isDartCoreInt || coreBigIntTypeChecker.isAssignableFromType(type)) {
    return {'type': 'integer'};
  }
  if (type.isDartCoreDouble || type.isDartCoreNum) {
    return {'type': 'number'};
  }
  if (type.isDartCoreBool) {
    return {'type': 'boolean'};
  }
  if (coreDateTimeTypeChecker.isExactlyType(type)) {
    return {'type': 'string', 'format': 'date-time'};
  }
  if (coreUriTypeChecker.isExactlyType(type)) {
    return {'type': 'string', 'format': 'uri'};
  }

  if (coreIterableTypeChecker.isAssignableFromType(type)) {
    return {
      'type': 'array',
      'items': _getPropertySchema(
        coreIterableGenericType(type),
        generatedSchemas,
        seenTypes: newSeenTypes,
        rootType: rootType,
      ),
    };
  }
  if (coreMapTypeChecker.isAssignableFromType(type)) {
    final typeArgs = type.typeArgumentsOf(coreMapTypeChecker);
    assert(typeArgs != null);
    assert(typeArgs!.length == 2);
    return {
      'type': 'object',
      'additionalProperties': _getPropertySchema(
        typeArgs![1],
        generatedSchemas,
        seenTypes: newSeenTypes,
        rootType: rootType,
      ),
    };
  }

  final enumValues = enumEncodedValues(type);
  if (enumValues != null) {
    return {'enum': enumValues};
  }

  if (type is InterfaceType && !type.isDartCoreObject) {
    return _generateComplexTypeSchema(
      type,
      generatedSchemas,
      newSeenTypes,
      rootType,
    );
  }

  return {'type': 'object'};
}

Map<String, dynamic> _generateComplexTypeSchema(
  InterfaceType type,
  Map<String, Map<String, dynamic>> generatedSchemas,
  Set<DartType> seenTypes,
  DartType rootType,
) {
  final element = type.element;
  final typeName = element.displayName;

  if (generatedSchemas.containsKey(typeName)) {
    return {r'$ref': '#/\$defs/$typeName'};
  }

  final classElement = element;
  if (classElement is! ClassElement) {
    return {'type': 'object'};
  }

  // Create a simplified schema for nested objects
  final annotation = jsonSerializableChecker.firstAnnotationOfExact(
    classElement,
    throwOnUnresolved: false,
  );

  // TODO(kevmoo): make this use the generator settings
  // - need to make all of the functions "instance"
  // - need to expose the config via `HelperCore`
  // - test the generator with a custom, global config!
  var config = ClassConfig.defaults;
  if (annotation != null) {
    config = mergeConfig(
      config,
      ConstantReader(annotation),
      classElement: classElement,
    );
  } else {
    // TODO(kevmoo): test for nested types that are NOT annotated!

    // Try to find default constructor parameters even if not annotated
    final ctor = classElement.unnamedConstructor;
    if (ctor != null) {
      // Create a copy of defaults with ctorParams
      config = config.copyWith(ctorParams: [...ctor.formalParameters]);
    }
  }

  final schema = _generateSchemaForProperties(
    classElement,
    config,
    typeName,
    generatedSchemas,
    seenTypes: seenTypes,
    rootType: rootType,
  );
  generatedSchemas[typeName] = schema;
  return {r'$ref': '#/\$defs/$typeName'};
}

Object? _defaultValue(DartObject defaultValue, DartType type) {
  if (defaultValue.isNull) {
    return null;
  }
  if (defaultValue.type is FunctionType ||
      defaultValue.toFunctionValue() != null) {
    return _noMatch;
  }
  final effectiveType =
      (type is DynamicType || type.isDartCoreObject) &&
          defaultValue.type != null
      ? defaultValue.type!
      : type;
  return switch (effectiveType) {
    _ when coreStringTypeChecker.isAssignableFromType(effectiveType) =>
      defaultValue.toStringValue() ?? _noMatch,
    _ when effectiveType.isDartCoreInt => defaultValue.toIntValue() ?? _noMatch,
    _ when effectiveType.isDartCoreDouble =>
      defaultValue.toDoubleValue() ?? defaultValue.toIntValue() ?? _noMatch,
    _ when effectiveType.isDartCoreNum =>
      defaultValue.toIntValue() ?? defaultValue.toDoubleValue() ?? _noMatch,
    _ when effectiveType.isDartCoreBool =>
      defaultValue.toBoolValue() ?? _noMatch,
    _ when coreIterableTypeChecker.isAssignableFromType(effectiveType) =>
      _iterableDefaultValue(defaultValue, effectiveType),
    _ when coreMapTypeChecker.isAssignableFromType(effectiveType) =>
      _mapDefaultValue(defaultValue, effectiveType),
    _ when effectiveType.isEnum => _enumDefaultValue(
      defaultValue,
      effectiveType,
    ),
    _ => _noMatch,
  };
}

Object? _iterableDefaultValue(DartObject defaultValue, DartType type) {
  final items =
      defaultValue.toListValue() ?? defaultValue.toSetValue()?.toList();
  if (items == null) return _noMatch;
  final itemType = coreIterableGenericType(type);
  final result = <Object?>[];
  for (final item in items) {
    final converted = _defaultValue(item, itemType);
    if (converted == _noMatch) return _noMatch;
    result.add(converted);
  }
  return result;
}

Object? _mapDefaultValue(DartObject defaultValue, DartType type) {
  final map = defaultValue.toMapValue();
  if (map == null) return _noMatch;
  final typeArgs = type.typeArgumentsOf(coreMapTypeChecker);
  final keyType = typeArgs != null && typeArgs.length == 2 ? typeArgs[0] : null;
  final valueType = typeArgs != null && typeArgs.length == 2
      ? typeArgs[1]
      : null;
  final result = <String, Object?>{};
  for (final MapEntry(:key, :value) in map.entries) {
    if (key == null || value == null) return _noMatch;
    final convertedKey =
        key.toStringValue() ??
        (keyType == null ? _noMatch : _defaultValue(key, keyType));
    if (convertedKey == _noMatch || convertedKey == null) return _noMatch;
    final convertedValue = _defaultValue(value, valueType ?? value.type!);
    if (convertedValue == _noMatch) return _noMatch;
    result['$convertedKey'] = convertedValue;
  }
  return result;
}

Object? _enumDefaultValue(DartObject defaultValue, DartType type) {
  if (defaultValue.getField('index')?.toIntValue() == null) return _noMatch;
  final values = enumEncodedValues(type);
  if (values == null) return _noMatch;
  return enumValueForDartObject<Object?>(defaultValue, values, (v) => '$v');
}

/// Sentinel value used to indicate that no default value could be determined.
final _noMatch = Object();

/// Property information used to generate the JSON Schema.
class _PropertyInfo {
  final String name;
  final DartType type;
  final bool isRequired;
  final bool disallowNullValue;
  final DartObject? defaultValue;
  final String? description;

  const _PropertyInfo(
    this.name,
    this.type, {
    required this.isRequired,
    required this.disallowNullValue,
    this.defaultValue,
    this.description,
  });
}
