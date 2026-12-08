// Copyright (c) 2018, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import '../constants.dart';
import '../default_container.dart';
import '../enum_utils.dart';
import '../json_key_utils.dart';
import '../type_helper.dart';
import '../utils.dart';

final simpleExpression = RegExp(r'^[a-zA-Z_]+$');

class EnumHelper extends TypeHelper<TypeHelperContextWithConfig> {
  const EnumHelper();

  @override
  Expression? serialize(
    DartType targetType,
    Expression expression,
    TypeHelperContextWithConfig context,
  ) {
    final memberContent = enumValueMapFromType(targetType);

    if (memberContent == null) {
      return null;
    }

    context.addMember(memberContent);

    final map = refer(constMapName(targetType)).index(expression);

    if (targetType.isNullableType ||
        enumFieldWithNullInEncodeMap(targetType) == true) {
      return map;
    } else {
      return optionalNullCheck(map);
    }
  }

  @override
  Expression? deserialize(
    DartType targetType,
    Expression expression,
    TypeHelperContextWithConfig context,
    bool defaultProvided,
  ) {
    final memberContent = enumValueMapFromType(targetType);

    if (memberContent == null) {
      return null;
    }

    final exprStr = toCodeString(expression);
    final isMapKey = exprStr == keyParam;
    final jsonKey = jsonKeyForField(context.fieldElement, context.config);
    final unknownEnumValue = isMapKey ? null : jsonKey.unknownEnumValue;

    if (!targetType.isNullableType &&
        unknownEnumValue == jsonKeyNullForUndefinedEnumValueFieldName) {
      // If the target is not nullable,
      throw InvalidGenerationSourceError(
        '`$jsonKeyNullForUndefinedEnumValueFieldName` cannot be used with '
        '`JsonKey.unknownEnumValue` unless the field is nullable.',
        element: context.fieldElement,
      );
    }

    var expr = expression;
    if (isMapKey) {
      final encodedValues = enumEncodedValues(targetType);
      if (encodedValues != null && encodedValues.any((v) => v is int)) {
        final keyString = context.config.anyMap
            ? castExpression(expr, 'String')
            : expr;
        if (encodedValues.every((v) => v is int || v == null)) {
          expr = refer('int.parse').call([keyString]);
        } else {
          expr = refer('int.tryParse').call([keyString]).ifNullThen(keyString);
        }
      }
    }

    final nullEnumValue = enumValueForNull(targetType);
    final needsNarrowing = enumMapNeedsNarrowing(targetType);

    final functionName =
        (targetType.isNullableType || defaultProvided || nullEnumValue != null)
        ? r'$enumDecodeNullable'
        : r'$enumDecode';

    context.addMember(memberContent);

    final mapName = constMapName(targetType);
    final nonNullTypeCode = typeToCode(targetType.promoteNonNullable());
    final mapExpression = needsNarrowing
        ? CodeExpression(
            Code(
              '{for (final \$entry in $mapName.entries) '
              'if (\$entry.key is $nonNullTypeCode) '
              '\$entry.key as $nonNullTypeCode: \$entry.value}',
            ),
          )
        : refer(mapName);

    final namedArgs = <String, Expression>{
      if (unknownEnumValue != null)
        'unknownValue': CodeExpression(Code(unknownEnumValue)),
    };

    final decoded = refer(functionName).call([mapExpression, expr], namedArgs);
    if (!targetType.isNullableType && nullEnumValue != null) {
      final nullFallback = nullEnumValue.isExactSubtype
          ? refer(nullEnumValue.code)
          : CodeExpression(
              Code(
                '(${nullEnumValue.code} is $nonNullTypeCode '
                '? ${nullEnumValue.code} as $nonNullTypeCode '
                ": throw ArgumentError('A value must be provided.'))",
              ),
            );
      final withNullEnum = decoded.ifNullThen(nullFallback);
      if (defaultProvided) {
        return DefaultContainer(expr, withNullEnum, checkKeyPresence: true);
      }
      return withNullEnum;
    }
    return decoded;
  }
}
