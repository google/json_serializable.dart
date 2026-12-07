// Copyright (c) 2018, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:build/build.dart';
import 'package:code_builder/code_builder.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import 'helper_core.dart';
import 'type_helpers/generic_factory_helper.dart';
import 'type_helpers/patch_tri_state_helper.dart';
import 'unsupported_type_error.dart';
import 'utils.dart';

class CreateFactoryResult {
  final Method method;
  final Set<String> usedFields;

  CreateFactoryResult(this.method, this.usedFields);
}

mixin DecodeHelper implements HelperCore {
  CreateFactoryResult createFactory(
    Map<String, FieldElement> accessibleFields,
    Map<String, String> unavailableReasons, {
    Iterable<FieldElement> explicitToJsonFields = const [],
  }) {
    assert(config.createFactory);

    final jsonParam =
        jsonAnnotationRuntimeSymbols.any(
          (symbol) => jsonAnnotationPrefix(element.library, symbol) == 'json',
        )
        ? r'$json'
        : 'json';

    Expression? lambdaExpr;
    final fromJsonLines = <Code>[];

    Expression deserializeFun(
      String paramOrFieldName, {
      FormalParameterElement? ctorParam,
    }) => _deserializeForField(
      accessibleFields[paramOrFieldName]!,
      ctorParam: ctorParam,
      jsonParam: jsonParam,
    );

    final data = _writeConstructorInvocation(
      element,
      config.constructor,
      accessibleFields.keys,
      accessibleFields.values
          .where(
            (fe) =>
                element.lookUpSetter(
                  name: fe.name!,
                  library: element.library,
                ) !=
                null,
          )
          .map((fe) => fe.name!)
          .toList(),
      unavailableReasons,
      deserializeFun,
    );

    final checks = _checkKeys(
      accessibleFields.values.where(
        (fe) => data.usedCtorParamsAndFields.contains(fe.name),
      ),
      explicitToJsonFields: explicitToJsonFields,
      jsonParam: jsonParam,
    ).toList();

    if (config.checked) {
      final fieldKeyMap = Map.fromEntries(
        data.usedCtorParamsAndFields
            .map((k) => MapEntry(k, nameAccess(accessibleFields[k]!)))
            .where((me) => me.key != me.value),
      );

      final closureBody = Block(
        (b) => b
          ..statements.addAll(checks)
          ..statements.add(declareFinal('val').assign(data.content).statement)
          ..statements.addAll(
            data.fieldsToSet.map((fieldName) {
              final fieldValue = accessibleFields[fieldName]!;
              final safeName = safeNameAccess(fieldValue);
              final readValueFunc = jsonKeyFor(
                fieldValue,
              ).readValueFunctionName;
              final deserializeCall = _deserializeForField(
                fieldValue,
                checkedProperty: true,
                jsonParam: jsonParam,
              );

              return refer(r'$checkedConvert')
                  .call(
                    [
                      CodeExpression(Code(safeName)),
                      Method(
                        (m) => m
                          ..requiredParameters.add(
                            Parameter((p) => p..name = 'v'),
                          )
                          ..lambda = true
                          ..body = refer(
                            'val',
                          ).property(fieldName).assign(deserializeCall).code,
                      ).closure,
                    ],
                    {
                      if (readValueFunc != null)
                        'readValue': refer(readValueFunc),
                    },
                  )
                  .statement;
            }),
          )
          ..statements.add(refer('val').returned.statement),
      );

      final checkedCreateCall =
          referJsonAnnotation(
            element.library,
            r'$checkedCreate',
            element: element,
          ).call(
            [
              escapedStringLiteral(element.name!),
              refer(jsonParam),
              Method(
                (m) => m
                  ..requiredParameters.add(
                    Parameter((p) => p..name = r'$checkedConvert'),
                  )
                  ..body = closureBody,
              ).closure,
            ],
            {
              if (fieldKeyMap.isNotEmpty)
                'fieldKeyMap': literalConstMap({
                  for (final MapEntry(:key, :value) in fieldKeyMap.entries)
                    escapedStringLiteral(key): escapedStringLiteral(value),
                }),
            },
          );

      lambdaExpr = checkedCreateCall;
    } else {
      if (data.fieldsToSet.isEmpty) {
        if (checks.isEmpty) {
          lambdaExpr = data.content;
        } else {
          fromJsonLines
            ..addAll(checks)
            ..add(data.content.returned.statement);
        }
      } else {
        // TODO: https://github.com/dart-lang/tools/issues/2524 - trailing
        // space prevents `?..` collision in code_builder cascade emission.
        final expr = data.fieldsToSet.fold<Expression>(
          data.content,
          (current, field) => current
              .cascade(field)
              .assign(
                CodeExpression(Code('${toCodeString(deserializeFun(field))} ')),
              ),
        );

        if (checks.isEmpty) {
          lambdaExpr = expr;
        } else {
          fromJsonLines
            ..addAll(checks)
            ..add(expr.returned.statement);
        }
      }
    }

    final method = Method((m) {
      m
        ..name = '${prefix}FromJson'
        ..returns = refer(targetClassReference)
        ..types.addAll(genericClassTypeParameters)
        ..requiredParameters.add(
          Parameter(
            (p) => p
              ..name = jsonParam
              ..type = refer(config.anyMap ? 'Map' : 'Map<String, dynamic>'),
          ),
        );

      if (config.genericArgumentFactories) {
        for (var arg in element.typeParameters) {
          final helperName = fromJsonForType(
            arg.instantiate(nullabilitySuffix: NullabilitySuffix.none),
          );
          m.requiredParameters.add(
            Parameter(
              (p) => p
                ..name = helperName
                ..type = refer('${arg.name} Function(Object? json)'),
            ),
          );
        }
      }

      if (lambdaExpr != null) {
        m
          ..lambda = true
          ..body = lambdaExpr.statement;
      } else {
        m.body = Block((b) => b.statements.addAll(fromJsonLines));
      }
    });

    return CreateFactoryResult(method, data.usedCtorParamsAndFields);
  }

  Iterable<Code> _checkKeys(
    Iterable<FieldElement> accessibleFields, {
    Iterable<FieldElement> explicitToJsonFields = const [],
    required String jsonParam,
  }) sync* {
    final args = <String, Expression>{};

    Expression constantList(Iterable<FieldElement> things) => literalConstList(
      things.map((fe) => CodeExpression(Code(safeNameAccess(fe)))).toList(),
    );

    if (config.disallowUnrecognizedKeys) {
      final allowedFields = [
        ...accessibleFields,
        ...explicitToJsonFields.where((fe) => !accessibleFields.contains(fe)),
      ];
      args['allowedKeys'] = constantList(allowedFields);
    }

    final requiredKeys = accessibleFields
        .where((fe) => jsonKeyFor(fe).required)
        .toList();
    if (requiredKeys.isNotEmpty) {
      args['requiredKeys'] = constantList(requiredKeys);
    }

    final disallowNullKeys = accessibleFields
        .where((fe) => jsonKeyFor(fe).disallowNullValue)
        .toList();
    if (disallowNullKeys.isNotEmpty) {
      args['disallowNullValues'] = constantList(disallowNullKeys);
    }

    if (args.isNotEmpty) {
      yield referJsonAnnotation(
        element.library,
        r'$checkKeys',
        element: element,
      ).call([refer(jsonParam)], args).statement;
    }
  }

  /// If [checkedProperty] is `true`, we're using this function to write to a
  /// setter.
  Expression _deserializeForField(
    FieldElement field, {
    FormalParameterElement? ctorParam,
    bool checkedProperty = false,
    required String jsonParam,
  }) {
    final jsonKeyName = CodeExpression(Code(safeNameAccess(field)));
    final targetType = ctorParam?.type ?? field.type;
    final contextHelper = getHelperContext(field);
    final jsonKey = jsonKeyFor(field);
    final defaultValue = jsonKey.defaultValue;
    final readValueFunc = jsonKey.readValueFunctionName;
    final patchTriState = usesExplicitJsonNullWhenNonNullField(jsonKey);

    Expression deserialize(
      Expression expression, {
      bool patchPresentValue = false,
    }) => patchPresentValue
        ? contextHelper.deserializePresentJsonValue(
            targetType,
            expression,
            defaultValue: defaultValue,
          )
        : contextHelper.deserialize(
            targetType,
            expression,
            defaultValue: defaultValue,
          );

    Expression value;
    try {
      if (config.checked) {
        final deserializeV = deserialize(refer('v'));
        if (patchTriState) {
          validateExplicitJsonNullDeserialize(field, contextHelper, targetType);
          value = wrapPatchTriStateCheckedConvert(
            mapExpression: refer(jsonParam),
            jsonKeyName: jsonKeyName,
            absentExpression: literalNull,
            presentExpression: deserialize(refer('v'), patchPresentValue: true),
          );
        } else {
          value = deserializeV;
        }
        if (!checkedProperty) {
          value = refer(r'$checkedConvert').call(
            [
              jsonKeyName,
              Method(
                (m) => m
                  ..requiredParameters.add(Parameter((p) => p..name = 'v'))
                  ..lambda = true
                  ..body = value.code,
              ).closure,
            ],
            {if (readValueFunc != null) 'readValue': refer(readValueFunc)},
          );
        }
      } else {
        assert(
          !checkedProperty,
          'should only be true if `_generator.checked` is true.',
        );

        final jsonValueExpression = readValueFunc == null
            ? refer(jsonParam).index(jsonKeyName)
            : refer(readValueFunc).call([refer(jsonParam), jsonKeyName]);

        final deserializeValue = deserialize(
          jsonValueExpression,
          patchPresentValue: patchTriState,
        );

        if (patchTriState) {
          validateExplicitJsonNullDeserialize(field, contextHelper, targetType);
          value = wrapPatchTriStateFromJson(
            mapExpression: refer(jsonParam),
            jsonKeyName: jsonKeyName,
            absentExpression: literalNull,
            presentExpression: deserializeValue,
          );
        } else {
          value = deserializeValue;
        }
      }
    } on UnsupportedTypeError catch (e) // ignore: avoid_catching_errors
    {
      throw createInvalidGenerationError('fromJson', field, e);
    }

    if (defaultValue != null) {
      if (jsonKey.disallowNullValue && jsonKey.required) {
        log.warning(
          'The `defaultValue` on field `${field.name}` will have no '
          'effect because both `disallowNullValue` and `required` are set to '
          '`true`.',
        );
      }
    }
    return value;
  }
}

/// [availableConstructorParameters] is checked to see if it is available. If
/// [availableConstructorParameters] does not contain the parameter name of a
/// required or positional parameter, an [InvalidGenerationSourceError] is
/// thrown. Unmatched optional named parameters are skipped.
///
/// To improve the error details, [unavailableReasons] is checked for the
/// unavailable constructor parameter. If the value is not `null`, it is
/// included in the [InvalidGenerationSourceError] message; otherwise a default
/// explanation is provided.
///
/// [writableFields] are also populated, but only if they have not already
/// been defined by a constructor parameter with the same name.
_ConstructorData _writeConstructorInvocation(
  ClassElement classElement,
  String constructorName,
  Iterable<String> availableConstructorParameters,
  Iterable<String> writableFields,
  Map<String, String> unavailableReasons,
  Expression Function(
    String paramOrFieldName, {
    FormalParameterElement ctorParam,
  })
  deserializeForField,
) {
  final className = classElement.name;

  final ctor = constructorByName(classElement, constructorName);

  final plan = planConstruction(ctor, availableConstructorParameters.toSet());

  // Unmatched optional named parameters are skipped. An unmatched positional
  // parameter cannot be skipped: it would shift every later positional
  // argument into its slot.
  final unpopulated = plan.unmatched
      .where((arg) => arg.isRequired || arg.isPositional)
      .firstOrNull;
  if (unpopulated != null) {
    var msg =
        'Cannot populate the required constructor '
        'argument: ${unpopulated.name}.';

    final additionalInfo =
        unavailableReasons[unpopulated.name] ??
        'It does not correspond to any field or getter on the class.';
    msg = '$msg $additionalInfo';

    throw InvalidGenerationSourceError(msg, element: ctor);
  }

  final positionalArgs = [
    for (final arg in plan.positional)
      deserializeForField(arg.name!, ctorParam: arg),
  ];
  final namedArgs = {
    for (final arg in plan.named)
      arg.name!: deserializeForField(arg.name!, ctorParam: arg),
  };

  final remainingFieldsForInvocationBody = writableFields.toSet().difference(
    plan.consumedNames,
  );

  final typeArguments = classElement.typeParameters
      .map((t) => refer(t.name!))
      .toList();

  Expression constructorInvocation;
  if (constructorName.isEmpty) {
    constructorInvocation = refer(
      className!,
    ).newInstance(positionalArgs, namedArgs, typeArguments);
  } else {
    constructorInvocation = refer(className!).newInstanceNamed(
      constructorName,
      positionalArgs,
      namedArgs,
      typeArguments,
    );
  }

  return _ConstructorData(
    constructorInvocation,
    remainingFieldsForInvocationBody,
    {...plan.consumedNames, ...remainingFieldsForInvocationBody},
  );
}

class _ConstructorData {
  final Expression content;
  final Set<String> fieldsToSet;
  final Set<String> usedCtorParamsAndFields;

  _ConstructorData(
    this.content,
    this.fieldsToSet,
    this.usedCtorParamsAndFields,
  );
}
