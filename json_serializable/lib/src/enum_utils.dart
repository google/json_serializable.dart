// Copyright (c) 2021, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import 'json_literal_generator.dart';
import 'utils.dart';

String constMapName(DartType targetType) =>
    '_\$${targetType.element!.name}EnumMap';

String constKeyMapName(DartType targetType) =>
    '_\$${targetType.element!.name}EnumKeyMap';

/// If [targetType] is not an enum, return `null`.
///
/// Otherwise, returns `true` if [targetType] is nullable OR if one of the
/// encoded values of the enum is `null`.
bool? enumFieldWithNullInEncodeMap(DartType targetType) {
  final enumMap = _enumMap(targetType);

  if (enumMap == null) return null;

  if (targetType.isNullableType) {
    return true;
  }

  return enumMap.values.contains(null);
}

String? enumValueMapFromType(
  DartType targetType, {
  bool nullWithNoAnnotation = false,
}) {
  final enumMap = _enumMap(
    targetType,
    nullWithNoAnnotation: nullWithNoAnnotation,
  );

  if (enumMap == null) return null;

  return _renderEnumMap(
    constMapName(targetType),
    targetType.element!.name!,
    enumMap,
  );
}

/// Validates that [targetType] can be used as a JSON `Map` key and returns the
/// map name and generated constant member to use for encoding/decoding keys.
///
/// Returns `null` if [targetType] is not an enum.
///
/// Throws [InvalidGenerationSourceError] if any enum constant encodes to `null`
/// or if two enum constants encode to the same JSON key string.
///
/// When all encoded values are `String`, returns the standard enum map
/// ([constMapName]) so no extra constant map is generated. When any encoded
/// value is an `int`, returns a dedicated string-valued map
/// ([constKeyMapName]).
({String mapName, String memberContent, bool usesStringifiedKeyMap})?
enumKeyMapInfo(DartType targetType, Element errorElement) {
  final enumMap = _enumMap(targetType);
  if (enumMap == null) return null;

  final enumName = targetType.element!.name!;
  final seenKeys = <String, FieldElement>{};
  final stringMap = <FieldElement, String>{};
  var hasInt = false;

  for (final entry in enumMap.entries) {
    final value = entry.value;
    if (value == null) {
      throw InvalidGenerationSourceError(
        'Enum `$enumName` cannot be used as a `Map` key because '
        '`$enumName.${entry.key.name}` encodes to `null`.',
        element: errorElement,
      );
    }
    if (value is int) {
      hasInt = true;
    }
    final stringKey = value.toString();
    final previous = seenKeys[stringKey];
    if (previous != null) {
      throw InvalidGenerationSourceError(
        'Enum `$enumName` cannot be used as a `Map` key because '
        '`$enumName.${previous.name}` and `$enumName.${entry.key.name}` '
        'both encode to the JSON key ${jsonLiteralAsDart(stringKey)}.',
        element: errorElement,
      );
    }
    seenKeys[stringKey] = entry.key;
    stringMap[entry.key] = stringKey;
  }

  if (!hasInt) {
    final mapName = constMapName(targetType);
    return (
      mapName: mapName,
      memberContent: _renderEnumMap(mapName, enumName, enumMap),
      usesStringifiedKeyMap: false,
    );
  }

  final keyMapName = constKeyMapName(targetType);
  return (
    mapName: keyMapName,
    memberContent: _renderEnumMap(keyMapName, enumName, stringMap),
    usesStringifiedKeyMap: true,
  );
}

String _renderEnumMap(
  String mapName,
  String enumName,
  Map<FieldElement, Object?> enumMap,
) {
  final items = enumMap.entries
      .map((e) => '  $enumName.${e.key.name}: ${jsonLiteralAsDart(e.value)},')
      .join();

  return 'const $mapName = {\n$items\n};';
}

/// If [targetType] is an enum, returns the values used to encode its constants
/// in JSON, in declaration order.
///
/// Otherwise, `null`.
List<Object?>? enumEncodedValues(DartType targetType) {
  final enumMap = _enumMap(targetType);
  if (enumMap == null) return null;
  return enumMap.values.toList(growable: false);
}

/// If [targetType] is an enum with a constant that encodes to `null`, returns
/// the qualified code for that constant (e.g. `'MyEnum.nullValue'`).
///
/// Otherwise, returns `null`.
String? enumValueForNull(DartType targetType) {
  final enumMap = _enumMap(targetType);
  if (enumMap == null) return null;
  for (final entry in enumMap.entries) {
    if (entry.value == null) {
      return '${targetType.element!.name}.${entry.key.name}';
    }
  }
  return null;
}

Map<FieldElement, Object?>? _enumMap(
  DartType targetType, {
  bool nullWithNoAnnotation = false,
}) {
  final targetTypeElement = targetType.element;
  if (targetTypeElement == null) return null;
  final annotation = _jsonEnumChecker.firstAnnotationOf(targetTypeElement);
  final jsonEnum = _fromAnnotation(annotation);

  final enumFields = iterateEnumFields(targetType);

  if (enumFields == null || (nullWithNoAnnotation && !jsonEnum.alwaysCreate)) {
    return null;
  }

  return {
    for (var field in enumFields)
      field: _generateEntry(
        field: field,
        jsonEnum: jsonEnum,
        targetType: targetType,
      ),
  };
}

Object? _generateEntry({
  required FieldElement field,
  required JsonEnum jsonEnum,
  required DartType targetType,
}) {
  final annotation = const TypeChecker.typeNamed(
    JsonValue,
    inPackage: 'json_annotation',
  ).firstAnnotationOfExact(field);

  if (annotation == null) {
    final valueField = jsonEnum.valueField;
    if (valueField != null) {
      // TODO: fieldRename is pointless here!!! At least log a warning!

      final fieldElementType = field.type.element as EnumElement;

      final e = fieldElementType.getField(valueField);

      if (e == null && valueField == 'index') {
        return fieldElementType.fields
            .where((element) => element.isEnumConstant)
            .toList(growable: false)
            .indexOf(field);
      }

      if (e == null && valueField == 'name') {
        return field.name!;
      }

      if (e == null || e.isStatic || e.isOriginGetterSetter) {
        throw InvalidGenerationSourceError(
          '`JsonEnum.valueField` was set to "$valueField", but '
          'that is not a valid, instance field on '
          '`${typeToCode(targetType)}`.',
          element: targetType.element,
        );
      }

      final reader = ConstantReader(field.computeConstantValue());
      final valueReader = reader.read(valueField);
      if (valueReader.validValueType) {
        return valueReader.literalValue;
      } else {
        throw InvalidGenerationSourceError(
          '`JsonEnum.valueField` was set to "$valueField", but '
          'that field does not have a type of String, int, or null.',
          element: targetType.element,
        );
      }
    } else {
      return encodedFieldName(jsonEnum.fieldRename, field.name!);
    }
  } else {
    final reader = ConstantReader(annotation);

    final valueReader = reader.read('value');

    if (valueReader.validValueType) {
      return valueReader.literalValue;
    } else {
      final targetTypeCode = typeToCode(targetType);
      throw InvalidGenerationSourceError(
        'The `JsonValue` annotation on `$targetTypeCode.${field.name}` does '
        'not have a value of type String, int, or null.',
        element: field,
      );
    }
  }
}

const _jsonEnumChecker = TypeChecker.typeNamed(
  JsonEnum,
  inPackage: 'json_annotation',
);

JsonEnum _fromAnnotation(DartObject? dartObject) {
  if (dartObject == null) {
    return const JsonEnum();
  }
  final reader = ConstantReader(dartObject);
  return JsonEnum(
    alwaysCreate: reader.read('alwaysCreate').literalValue as bool,
    fieldRename: readEnum(reader.read('fieldRename'), FieldRename.values)!,
    valueField: reader.read('valueField').literalValue as String?,
  );
}

extension on ConstantReader {
  bool get validValueType => isString || isNull || isInt;
}
