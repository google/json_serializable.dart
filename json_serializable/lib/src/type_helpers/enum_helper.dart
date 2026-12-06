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
    if (!targetType.isEnum) {
      return null;
    }

    if (toCodeString(expression) == keyParam) {
      final keyMapInfo = enumKeyMapInfo(targetType, context.fieldElement)!;

      context.addMember(keyMapInfo.memberContent);

      return refer(keyMapInfo.mapName).index(expression).nullChecked;
    }

    final memberContent = enumValueMapFromType(targetType)!;

    context.addMember(memberContent);

    final map = refer(constMapName(targetType)).index(expression);

    if (targetType.isNullableType ||
        enumFieldWithNullInEncodeMap(targetType) == true) {
      return map;
    } else {
      return map.nullChecked;
    }
  }

  @override
  Expression? deserialize(
    DartType targetType,
    Expression expression,
    TypeHelperContextWithConfig context,
    bool defaultProvided,
  ) {
    if (!targetType.isEnum) {
      return null;
    }

    if (toCodeString(expression) == keyParam) {
      final keyMapInfo = enumKeyMapInfo(targetType, context.fieldElement)!;

      context.addMember(keyMapInfo.memberContent);

      var expr = expression;
      if (keyMapInfo.usesStringifiedKeyMap && context.config.anyMap) {
        expr = expr
            .isA(refer('int'))
            .conditional(expr.property('toString').call([]), expr);
      }

      return refer(r'$enumDecode').call([refer(keyMapInfo.mapName), expr]);
    }

    final memberContent = enumValueMapFromType(targetType)!;

    final jsonKey = jsonKeyForField(context.fieldElement, context.config);
    final unknownEnumValue = jsonKey.unknownEnumValue;

    if (!targetType.isNullableType &&
        unknownEnumValue == jsonKeyNullForUndefinedEnumValueFieldName) {
      // If the target is not nullable,
      throw InvalidGenerationSourceError(
        '`$jsonKeyNullForUndefinedEnumValueFieldName` cannot be used with '
        '`JsonKey.unknownEnumValue` unless the field is nullable.',
        element: context.fieldElement,
      );
    }

    final nullEnumValue = enumValueForNull(targetType);

    final functionName =
        (targetType.isNullableType || defaultProvided || nullEnumValue != null)
        ? r'$enumDecodeNullable'
        : r'$enumDecode';

    context.addMember(memberContent);

    final namedArgs = <String, Expression>{
      if (unknownEnumValue != null)
        'unknownValue': CodeExpression(Code(unknownEnumValue)),
    };

    final decoded = refer(
      functionName,
    ).call([refer(constMapName(targetType)), expression], namedArgs);
    if (!targetType.isNullableType && nullEnumValue != null) {
      final withNullEnum = decoded.ifNullThen(refer(nullEnumValue));
      if (defaultProvided) {
        return DefaultContainer(
          expression,
          withNullEnum,
          checkKeyPresence: true,
        );
      }
      return withNullEnum;
    }
    return decoded;
  }
}
