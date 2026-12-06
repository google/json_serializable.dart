// Copyright (c) 2018, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart'
    hide Enum, FunctionType, RecordType;
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import 'default_container.dart';
import 'helper_core.dart';
import 'json_key_utils.dart';
import 'type_helper.dart';
import 'type_helpers/config_types.dart';
import 'type_helpers/convert_helper.dart';
import 'type_helpers/patch_tri_state_helper.dart';
import 'unsupported_type_error.dart';
import 'utils.dart';

TypeHelperCtx typeHelperContext(
  HelperCore helperCore,
  FieldElement fieldElement,
) => TypeHelperCtx._(helperCore, fieldElement);

class TypeHelperCtx
    implements TypeHelperContextWithConfig, TypeHelperContextWithConvert {
  final HelperCore _helperCore;

  @override
  final FieldElement fieldElement;

  @override
  ClassElement get classElement => _helperCore.element;

  @override
  ClassConfig get config => _helperCore.config;

  @override
  ConvertData? get serializeConvertData => _pairFromContext.toJson;

  @override
  ConvertData? get deserializeConvertData => _pairFromContext.fromJson;

  late final _pairFromContext = _ConvertPair(fieldElement, config);
  int _runDepth = 0;

  TypeHelperCtx._(this._helperCore, this.fieldElement);

  @override
  void addMember(String memberContent) {
    _helperCore.addMember(memberContent);
  }

  @override
  Expression? serialize(DartType targetType, Expression expression) => _run(
    targetType,
    expression,
    (TypeHelper th) => th.serialize(targetType, expression, this),
  );

  @override
  Expression deserialize(
    DartType targetType,
    Expression expression, {
    String? defaultValue,
  }) {
    if (_runDepth == 0 &&
        usesExplicitJsonNullWhenNonNullField(
          jsonKeyForField(fieldElement, config),
        )) {
      return deserializePresentJsonValue(
        targetType,
        expression,
        defaultValue: defaultValue,
      );
    }

    var value = _run(
      targetType,
      expression,
      (TypeHelper th) =>
          th.deserialize(targetType, expression, this, defaultValue != null),
    );

    final fromJsonData = deserializeConvertData;
    if (fromJsonData != null) {
      if (defaultValue != null &&
          !targetType.isNullableType &&
          fromJsonData.returnType.isNullableType) {
        return expression
            .equalTo(literalNull)
            .conditional(
              CodeExpression(Code(defaultValue)),
              value.ifNullThen(
                CodeExpression(
                  Code(DefaultContainer.wrapDefaultValue(defaultValue)),
                ),
              ),
            );
      }
      if (defaultValue == null &&
          targetType.isNullableType &&
          !fromJsonData.paramType.isNullableType) {
        value = DefaultContainer(expression, value);
      }
    }

    return DefaultContainer.deserialize(
      value,
      nullable: targetType.isNullableType,
      defaultValue: defaultValue,
    );
  }

  /// Like [deserialize], but does not apply nullable short-circuiting for
  /// [targetType] when [targetType] deserializes explicit `null` through a
  /// `fromJson` constructor, converter, or generic argument factory.
  ///
  /// Used when a JSON key is present (including when its value is JSON `null`)
  /// for PATCH tri-state fields, so explicit `null` is passed to `fromJson`.
  Expression deserializePresentJsonValue(
    DartType targetType,
    Expression expression, {
    String? defaultValue,
  }) {
    final effectiveTargetType =
        config.genericArgumentFactories && targetType is TypeParameterType
        ? targetType.promoteNonNullable()
        : targetType;
    final value = _run(
      effectiveTargetType,
      expression,
      (TypeHelper th) => th.deserialize(
        effectiveTargetType,
        expression,
        this,
        defaultValue != null,
      ),
    );

    return DefaultContainer.deserialize(
      value,
      nullable:
          targetType.isNullableType &&
          !passesExplicitNullToFromJson(this, targetType),
      defaultValue: defaultValue,
    );
  }

  Expression _run(
    DartType targetType,
    Expression expression,
    Expression? Function(TypeHelper) invoke,
  ) {
    _runDepth++;
    try {
      return _helperCore.allTypeHelpers
              .map(invoke)
              .firstWhere(
                (r) => r != null,
                orElse: () => throw UnsupportedTypeError(
                  targetType,
                  toCodeString(expression),
                ),
              )
          as Expression;
    } finally {
      _runDepth--;
    }
  }
}

class _ConvertPair {
  static final _expando = Expando<Map<ClassConfig, _ConvertPair>>();

  final ConvertData? fromJson, toJson;

  _ConvertPair._(this.fromJson, this.toJson);

  factory _ConvertPair(FieldElement element, ClassConfig config) {
    final map = _expando[element] ??= <ClassConfig, _ConvertPair>{};
    var pair = map[config];

    if (pair == null) {
      final ctorParam = config.ctorParams
          .where((e) => e.name == element.name)
          .singleOrNull;
      final obj = jsonKeyAnnotation(element);
      final ctorObj = ctorParam == null
          ? ConstantReader(null)
          : jsonKeyAnnotationForCtorParam(ctorParam);
      if (obj.isNull && ctorObj.isNull) {
        pair = _ConvertPair._(null, null);
      } else {
        final toJson = _convertData(obj, ctorObj, ctorParam, element, false);
        final fromJson = _convertData(obj, ctorObj, ctorParam, element, true);
        pair = _ConvertPair._(fromJson, toJson);
      }
      map[config] = pair;
    }
    return pair;
  }
}

ConstantReader _fallbackRead(
  ConstantReader obj,
  ConstantReader ctorObj,
  String field,
) {
  if (!ctorObj.isNull) {
    final reader = ctorObj.read(field);
    if (!reader.isNull) return reader;
  }
  if (!obj.isNull) {
    return obj.read(field);
  }
  return ConstantReader(null);
}

ConvertData? _convertData(
  ConstantReader obj,
  ConstantReader ctorObj,
  FormalParameterElement? ctorParam,
  FieldElement element,
  bool isFrom,
) {
  final paramName = isFrom ? 'fromJson' : 'toJson';
  final objectValue = _fallbackRead(obj, ctorObj, paramName);

  if (objectValue.isNull) {
    return null;
  }

  final executableElement = objectValue.objectValue.toFunctionValue()!;

  if (executableElement.formalParameters.isEmpty ||
      executableElement.formalParameters.first.isNamed ||
      executableElement.formalParameters.where((pe) => !pe.isOptional).length >
          1) {
    throwUnsupported(
      element,
      'The `$paramName` function `${executableElement.name}` must have one '
      'positional parameter.',
    );
  }

  final functionType = objectValue.objectValue.type as FunctionType;
  // `DartType.isAssignableTo` from `source_helper` only checks an
  // `InterfaceType` receiver, so a record, function or type parameter type
  // would pass unchecked.
  final typeSystem = element.library.typeSystem;
  var returnType = functionType.returnType;
  var argType = functionType.formalParameters.first.type;
  String? instantiationError;

  if (functionType.typeParameters.isNotEmpty) {
    final (instantiated, error) = _instantiateGenericFunction(
      functionType,
      element.type,
      element.library,
      isFrom: isFrom,
    );
    if (instantiated != null) {
      returnType = instantiated.returnType;
      argType = instantiated.formalParameters.first.type;
    } else {
      instantiationError = error;
    }
  }

  final detail = instantiationError == null ? '' : ' ($instantiationError)';
  if (isFrom) {
    final hasDefaultValue =
        !_fallbackRead(obj, ctorObj, 'defaultValue').isNull ||
        ctorParam?.defaultValueCode != null;
    if (instantiationError != null ||
        (!typeSystem.isAssignableTo(returnType, element.type) &&
            !(hasDefaultValue &&
                typeSystem.isAssignableTo(
                  returnType.promoteNonNullable(),
                  element.type,
                )))) {
      throwUnsupported(
        element,
        'The `$paramName` function `${executableElement.name}` return type '
        '`${typeToCode(returnType)}` is not compatible with field type '
        '`${typeToCode(element.type)}`$detail.',
      );
    }
  } else if (instantiationError != null ||
      !typeSystem.isAssignableTo(element.type, argType)) {
    throwUnsupported(
      element,
      'The `$paramName` function `${executableElement.name}` argument type '
      '`${typeToCode(argType)}` is not compatible with field type '
      '`${typeToCode(element.type)}`$detail.',
    );
  }

  return ConvertData(executableElement.qualifiedName, argType, returnType);
}

(FunctionType?, String?) _instantiateGenericFunction(
  FunctionType functionType,
  DartType fieldType,
  LibraryElement library, {
  required bool isFrom,
}) {
  final typeSystem = library.typeSystem;
  final typeProvider = library.typeProvider;
  final fnParams = functionType.typeParameters;
  final fnParamSet = fnParams.toSet();
  final lowerBounds = <TypeParameterElement, List<DartType>>{};
  final upperBounds = <TypeParameterElement, List<DartType>>{};

  bool hasFnParam(DartType t) => switch (t) {
    final TypeParameterType tp => fnParamSet.contains(tp.element),
    final InterfaceType i => i.typeArguments.any(hasFnParam),
    final RecordType r =>
      r.positionalFields.any((f) => hasFnParam(f.type)) ||
          r.namedFields.any((f) => hasFnParam(f.type)),
    final FunctionType f =>
      hasFnParam(f.returnType) ||
          f.formalParameters.any((p) => hasFnParam(p.type)) ||
          f.typeParameters.any(
            (tp) => tp.bound != null && hasFnParam(tp.bound!),
          ),
    _ => false,
  };

  DartType substitute(
    DartType t,
    Map<TypeParameterElement, DartType> subs,
  ) => switch (t) {
    final TypeParameterType tp => switch (subs[tp.element]) {
      final rep? =>
        tp.nullabilitySuffix == NullabilitySuffix.question
            ? typeSystem.leastUpperBound(rep, typeProvider.nullType)
            : rep,
      null => tp,
    },
    final InterfaceType i when i.typeArguments.isNotEmpty =>
      i.element.instantiate(
        typeArguments: [for (final a in i.typeArguments) substitute(a, subs)],
        nullabilitySuffix: i.nullabilitySuffix,
      ),
    final RecordType r => RecordType(
      positional: [
        for (final f in r.positionalFields) substitute(f.type, subs),
      ],
      named: {for (final f in r.namedFields) f.name: substitute(f.type, subs)},
      nullabilitySuffix: r.nullabilitySuffix,
    ),
    _ => t,
  };

  InterfaceType? asOf(DartType t, InterfaceElement e) =>
      t is InterfaceType && t.element == e
      ? t
      : t.promoteNonNullable().asInstanceOf(e);

  void collect(DartType p, DartType a, {required bool sub}) {
    if (p is TypeParameterType && fnParamSet.contains(p.element)) {
      final matched = p.nullabilitySuffix == NullabilitySuffix.question
          ? a.promoteNonNullable()
          : a;
      ((sub ? upperBounds : lowerBounds)[p.element] ??= []).add(matched);
      return;
    }
    final (futureOr, other) = sub ? (a, p) : (p, a);
    if (futureOr.isDartAsyncFutureOr && !other.isDartAsyncFutureOr) {
      final arg = (futureOr as InterfaceType).typeArguments.single;
      final inner = other.isDartAsyncFuture && !arg.isDartAsyncFuture
          ? (other as InterfaceType).typeArguments.single
          : other;
      collect(sub ? inner : arg, sub ? arg : inner, sub: sub);
      return;
    }
    if (p is InterfaceType) {
      final lhs = sub ? (a is InterfaceType ? asOf(p, a.element) : null) : p;
      final rhs = sub ? (a is InterfaceType ? a : null) : asOf(a, p.element);
      if (lhs != null && rhs != null) {
        for (var i = 0; i < lhs.typeArguments.length; i++) {
          collect(lhs.typeArguments[i], rhs.typeArguments[i], sub: sub);
        }
      }
      return;
    }
    if (!sub &&
        a is TypeParameterType &&
        (p is RecordType || p is FunctionType)) {
      collect(p, a.bound, sub: false);
      return;
    }
    if (p is RecordType &&
        a is RecordType &&
        p.positionalFields.length == a.positionalFields.length &&
        p.namedFields.length == a.namedFields.length) {
      for (var i = 0; i < p.positionalFields.length; i++) {
        collect(
          p.positionalFields[i].type,
          a.positionalFields[i].type,
          sub: sub,
        );
      }
      final aNamed = {for (final f in a.namedFields) f.name: f.type};
      for (final f in p.namedFields) {
        if (aNamed[f.name] case final t?) {
          collect(f.type, t, sub: sub);
        }
      }
      return;
    }
    // Only recurse into non-generic FunctionTypes so inner binders can't leak.
    if (p is FunctionType &&
        a is FunctionType &&
        p.typeParameters.isEmpty &&
        a.typeParameters.isEmpty) {
      collect(p.returnType, a.returnType, sub: sub);
      final pPos = p.formalParameters.where((e) => e.isPositional).toList();
      final aPos = a.formalParameters.where((e) => e.isPositional).toList();
      for (var i = 0; i < pPos.length && i < aPos.length; i++) {
        collect(pPos[i].type, aPos[i].type, sub: !sub);
      }
      for (final e in p.namedParameterTypes.entries) {
        if (a.namedParameterTypes[e.key] case final t?) {
          collect(e.value, t, sub: !sub);
        }
      }
    }
  }

  collect(
    isFrom ? functionType.returnType : functionType.formalParameters.first.type,
    fieldType,
    sub: isFrom,
  );

  bool isStrictNever(DartType t) =>
      t is NeverType && t.nullabilitySuffix == NullabilitySuffix.none;

  (FunctionType?, String?) uninferable(TypeParameterElement p) => (
    null,
    'could not infer a valid type argument for type parameter `${p.name}`',
  );

  final resolved = <TypeParameterElement, DartType>{};
  final unconstrained = <TypeParameterElement>[];
  for (final param in fnParams) {
    final lowers = lowerBounds[param] ?? const [];
    final uppers = upperBounds[param] ?? const [];
    final DartType? candidate;
    if (lowers.isNotEmpty) {
      candidate = lowers.reduce(typeSystem.leastUpperBound);
      if (uppers.isNotEmpty &&
          !uppers.every((u) => typeSystem.isSubtypeOf(candidate!, u))) {
        return uninferable(param);
      }
    } else if (uppers.isNotEmpty) {
      candidate = uppers.reduce(typeSystem.greatestLowerBound);
      if (isStrictNever(candidate) && !uppers.any(isStrictNever)) {
        return uninferable(param);
      }
    } else {
      candidate = null;
    }
    if (candidate == null ||
        (candidate is DynamicType && param.bound != null)) {
      unconstrained.add(param);
    } else {
      resolved[param] = candidate;
    }
  }

  // Alternate resolving unconstrained bounds and narrowing purely upper-bounded
  // arguments (e.g. `Object` or `int?` against `T extends num`) until fixpoint.
  for (var pass = 0; pass <= fnParams.length; pass++) {
    unconstrained.forEach(resolved.remove);
    for (var i = 0; i < unconstrained.length; i++) {
      for (final p in unconstrained) {
        if (resolved.containsKey(p)) continue;
        final next = p.bound == null
            ? typeProvider.dynamicType
            : substitute(p.bound!, resolved);
        if (!hasFnParam(next)) resolved[p] = next;
      }
    }
    for (final p in unconstrained) {
      if (!resolved.containsKey(p)) return uninferable(p);
    }

    var changed = false;
    for (final param in fnParams) {
      final rawBound = param.bound;
      final uppers = upperBounds[param] ?? const [];
      if (rawBound == null ||
          (lowerBounds[param]?.isNotEmpty ?? false) ||
          uppers.isEmpty) {
        continue;
      }
      final bound = substitute(rawBound, resolved);
      if (hasFnParam(bound)) continue;
      final current = resolved[param]!;
      if (typeSystem.isSubtypeOf(current, bound)) continue;

      bool fits(DartType c) {
        final nextBound = substitute(rawBound, {...resolved, param: c});
        return !hasFnParam(nextBound) &&
            typeSystem.isSubtypeOf(c, nextBound) &&
            uppers.every((u) => typeSystem.isSubtypeOf(c, u));
      }

      if (current.isNullableType && fits(current.promoteNonNullable())) {
        resolved[param] = current.promoteNonNullable();
        changed = true;
      } else if (typeSystem.isSubtypeOf(bound, current) && fits(bound)) {
        resolved[param] = bound;
        changed = true;
      }
    }
    if (!changed) break;
  }

  for (final param in fnParams) {
    final rawBound = param.bound;
    if (rawBound == null) continue;
    final bound = substitute(rawBound, resolved);
    final arg = resolved[param]!;
    if (hasFnParam(arg) || hasFnParam(bound)) return uninferable(param);
    if (!typeSystem.isSubtypeOf(arg, bound)) {
      return (
        null,
        'type argument `${typeToCode(arg)}` does not satisfy bound '
            '`${typeToCode(bound)}` of type parameter `${param.name}`',
      );
    }
  }

  return (
    functionType.instantiate([for (final p in fnParams) resolved[p]!]),
    null,
  );
}
