// Copyright (c) 2018, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:analyzer/dart/analysis/utilities.dart' show parseString;
import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:code_builder/code_builder.dart' hide FunctionType, RecordType;
import 'package:json_annotation/json_annotation.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import '../field_helpers.dart';
import '../lambda_result.dart';
import '../shared_checkers.dart';
import '../type_helper.dart';
import '../utils.dart';

/// A [TypeHelper] that supports classes annotated with implementations of
/// [JsonConverter].
class JsonConverterHelper extends TypeHelper<TypeHelperContextWithConfig> {
  final bool forMapKey;

  const JsonConverterHelper({this.forMapKey = false});

  @override
  Expression? serialize(
    DartType targetType,
    Expression expression,
    TypeHelperContextWithConfig context,
  ) {
    final converter = _typeConverter(targetType, context);

    if (converter == null) {
      return null;
    }

    if (forMapKey &&
        (!coreStringTypeChecker.isExactlyType(converter.jsonType) ||
            converter.jsonType.isNullableType)) {
      return null;
    }

    converter.checkPrefixes(toJsonLocalNames, context.fieldElement);

    if (!converter.fieldType.isNullableType && targetType.isNullableType) {
      const converterToJsonName = r'_$JsonConverterToJson';
      context.addMember('''
Json? $converterToJsonName<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => ${ifNullOrElse('value', 'null', 'toJson(value)')};
''');

      return _nullableJsonConverterLambdaResult(
        converter,
        name: converterToJsonName,
        targetType: targetType,
        expression: expression,
        callback: '${converter.accessString}.toJson',
      );
    }

    return LambdaResult(expression, '${converter.accessString}.toJson');
  }

  @override
  Expression? deserialize(
    DartType targetType,
    Expression expression,
    TypeHelperContextWithConfig context,
    bool defaultProvided,
  ) {
    final converter = _typeConverter(targetType, context);
    if (converter == null) {
      return null;
    }

    if (forMapKey &&
        (!coreStringTypeChecker.isExactlyType(converter.jsonType) ||
            converter.jsonType.isNullableType)) {
      return null;
    }

    converter.checkPrefixes(
      fromJsonLocalNames(context.config),
      context.fieldElement,
    );

    if (!converter.jsonType.isNullableType && targetType.isNullableType) {
      const converterFromJsonName = r'_$JsonConverterFromJson';
      context.addMember('''
Value? $converterFromJsonName<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => ${ifNullOrElse('json', 'null', 'fromJson(json as Json)')};
''');

      return _nullableJsonConverterLambdaResult(
        converter,
        name: converterFromJsonName,
        targetType: targetType,
        expression: converter.jsonType.isDartCoreDouble
            ? expression
                  .asA(refer('num?'))
                  .nullSafeProperty('toDouble')
                  .call([])
            : expression,
        callback: '${converter.accessString}.fromJson',
      );
    }

    return LambdaResult(
      expression,
      '${converter.accessString}.fromJson',
      asContent: converter.jsonType,
    );
  }
}

Expression _nullableJsonConverterLambdaResult(
  _JsonConvertData converter, {
  required String name,
  required DartType targetType,
  required Expression expression,
  required String callback,
}) {
  final jsonDisplayString = typeToCode(converter.jsonType);
  final fieldTypeDisplayString = converter.isGeneric
      ? typeToCode(targetType.promoteNonNullable())
      : typeToCode(converter.fieldType.promoteNonNullable());

  return refer(name).call(
    [expression, refer(callback)],
    {},
    [refer(jsonDisplayString), refer(fieldTypeDisplayString)],
  );
}

class _JsonConvertData {
  final String accessString;
  final DartType jsonType;
  final DartType fieldType;
  final bool isGeneric;
  final Set<String> references;

  _JsonConvertData(
    this.accessString,
    this.jsonType,
    this.fieldType, {
    this.isGeneric = false,
    this.references = const {},
  });

  void checkPrefixes(Set<String> localNames, FieldElement field) {
    checkPrefixNotHidden(accessString, localNames, field);
    for (final name in references) {
      checkPrefixNotHidden(name, localNames, field);
    }
  }
}

/// If there is no converter for the params, return `null`.
///
/// Otherwise, returns `true` if the converter has a null return value.
///
/// Used to make sure we create a smart encoding function.
bool? hasConverterNullEncode(
  DartType targetType,
  TypeHelperContextWithConfig ctx, {
  bool forNullCheck = false,
}) {
  final data = _typeConverter(targetType, ctx);

  if (data == null) {
    return null;
  }

  return data.jsonType.isNullableType ||
      (forNullCheck &&
          !data.fieldType.isNullableType &&
          targetType.isNullableType);
}

_JsonConvertData? _typeConverter(
  DartType targetType,
  TypeHelperContextWithConfig ctx,
) {
  List<_ConverterMatch> converterMatches(List<ElementAnnotation> items) => items
      .map(
        (annotation) => _compatibleMatch(
          targetType,
          annotation,
          annotation.computeConstantValue()!,
        ),
      )
      .whereType<_ConverterMatch>()
      .toList();

  for (final field in fieldHierarchyFor(ctx.fieldElement)) {
    for (final element in [field.getter, field].nonNulls) {
      final matches = converterMatches(element.metadata.annotations);
      if (matches.isNotEmpty) {
        return _typeConverterFrom(matches, targetType, element);
      }
    }
  }

  var matches = converterMatches(ctx.classElement.metadata.annotations);
  if (matches.isEmpty) {
    matches = ctx.config.converters
        .map((e) => _compatibleMatch(targetType, null, e))
        .whereType<_ConverterMatch>()
        .toList();
  }
  return _typeConverterFrom(matches, targetType, ctx.classElement);
}

_JsonConvertData? _typeConverterFrom(
  List<_ConverterMatch> matchingAnnotations,
  DartType targetType,
  Element annotatedElement,
) {
  if (matchingAnnotations.isEmpty) {
    return null;
  }

  if (matchingAnnotations.length > 1) {
    final exactMatches = matchingAnnotations
        .where((e) => e.fieldType.isNullableType == targetType.isNullableType)
        .toList();
    if (exactMatches.isNotEmpty) {
      matchingAnnotations = exactMatches;
    }

    if (matchingAnnotations.length > 1) {
      final targetTypeCode = typeToCode(targetType, allowUnresolvable: true);
      throw InvalidGenerationSourceError(
        'Found more than one matching converter for `$targetTypeCode`.',
        element: matchingAnnotations[1].elementAnnotation?.element,
      );
    }
  }

  final match = matchingAnnotations.single;

  final annotationElement = match.elementAnnotation?.element;
  if (annotationElement is PropertyAccessorElement &&
      match.genericTypeArg == null) {
    final enclosing = annotationElement.enclosingElement;

    var accessString = annotationElement.name;

    if (enclosing is ClassElement) {
      accessString = '${enclosing.name}.$accessString';
    }

    return _JsonConvertData(
      tryElementToCode(annotationElement) ?? accessString!,
      match.jsonType,
      match.fieldType,
    );
  }

  final builder = _ConverterExpression(annotatedElement);
  final converter = builder.instance(match.annotation, match.genericTypeArg);
  return _JsonConvertData(
    toCodeString(converter),
    match.jsonType,
    match.fieldType,
    isGeneric: match.genericTypeArg != null,
    references: builder.references,
  );
}

/// Rebuilds the converter and its arguments in the importing library's scope.
class _ConverterExpression {
  final Element element;
  final references = <String>{};

  _ConverterExpression(this.element);

  // A prefix can be hidden even when it only occurs inside a nested argument.
  Reference _reference(String name) {
    if (name.contains('.')) references.add(name);
    return refer(name);
  }

  Reference? _preset(DartObject object) {
    if (object.variable case PropertyInducingElement(getter: final getter?)) {
      if (tryElementToCode(getter) case final name?) return _reference(name);
    }
    return null;
  }

  Expression instance(DartObject object, [String? genericTypeArg]) {
    if (genericTypeArg == null) {
      if (_preset(object) case final name?) return name;
    }
    final revived = ConstantReader(object).revive();

    // A preset already names the complete object. A generic converter using
    // a model type parameter still needs a fresh, non-const instance.
    if (revived.source.fragment.isEmpty && genericTypeArg == null) {
      final library = (object.type! as InterfaceType).element.library;
      final getter = switch (revived.accessor.split('.')) {
        [final name] => library.getGetter(name),
        [final owner, final name] => library.getClass(owner)?.getGetter(name),
        _ => null,
      };
      if (getter != null) {
        if (tryElementToCode(getter) case final name?) return _reference(name);
      }
    }

    final invocation = object.constructorInvocation;
    if (invocation == null) _unsupported(object);
    // A redirecting factory can return a private implementation class.
    // Use the constructor's declared type to keep the factory visible.
    final type = invocation.constructor.returnType;
    final name = invocation.constructor.name!;
    final positional = invocation.positionalArguments.map(_argument);
    final named = invocation.namedArguments.map(
      (key, value) => MapEntry(key, _argument(value)),
    );
    if (genericTypeArg != null) {
      final converter = TypeReference(
        (b) => b
          ..symbol = tryElementToCode(type.element) ?? type.element.name!
          ..types.add(refer(genericTypeArg)),
      );
      return name == 'new'
          ? converter.newInstance(positional, named)
          : converter.newInstanceNamed(name, positional, named);
    }
    final converter = _reference(typeToCode(type));
    return name == 'new'
        ? converter.constInstance(positional, named)
        : converter.constInstanceNamed(name, positional, named);
  }

  Expression _argument(DartObject? value) {
    if (value == null || value.isNull) return literalNull;
    if (_preset(value) case final name?) return name;
    if (value.toStringValue() case final text?) {
      return escapedStringLiteral(text);
    }
    if (value.toBoolValue() case final flag?) return literalBool(flag);
    if (value.toIntValue() case final number?) return literalNum(number);
    if (value.toDoubleValue() case final number?) {
      if (number.isFinite) return literalNum(number);
      return refer('double').property(
        number.isNaN
            ? 'nan'
            : number.isNegative
            ? 'negativeInfinity'
            : 'infinity',
      );
    }
    if (value.toTypeValue() case final type?) {
      return _reference(typeToCode(type));
    }
    if (value.toFunctionValue() case final function?) {
      final name = tryElementToCode(function);
      if (name == null) _unsupported(value);
      if (function is ConstructorElement) {
        final type = (value.type! as FunctionType).returnType;
        return _reference(typeToCode(type)).property(function.name!);
      }
      // The analyzer exposes the declaration but not the type arguments of
      // an instantiated generic function. A named const is handled above.
      if (value.type case FunctionType(
        typeParameters: [],
      ) when function.typeParameters.isNotEmpty) {
        _unsupported(value);
      }
      return _reference(name);
    }
    if (value.toRecordValue() case final record?) {
      return literalConstRecord(
        record.positional.map(_argument).toList(),
        record.named.map((key, item) => MapEntry(key, _argument(item))),
      );
    }

    final type = value.type;
    if (type is! InterfaceType || value.toSymbolValue() != null) {
      _unsupported(value);
    }

    Reference arg(int index) =>
        _reference(typeToCode(type.typeArguments[index]));
    if (value.toListValue() case final items?) {
      return literalConstList(items.map(_argument).toList(), arg(0));
    }
    if (value.toSetValue() case final items?) {
      // Preserve the element type even for an empty set, where {} is a map.
      return literalConstSet(items.map(_argument).toSet(), arg(0));
    }
    if (value.toMapValue() case final items?) {
      return literalConstMap(
        items.map((key, item) => MapEntry(_argument(key), _argument(item))),
        arg(0),
        arg(1),
      );
    }
    if (type.element case final EnumElement enumeration) {
      final index = value.getField('index')!.toIntValue()!;
      return _reference(
        staticTargetTypeCode(type),
      ).property(enumeration.constants[index].name!);
    }
    if (value.constructorInvocation != null) return instance(value);
    _unsupported(value);
  }

  Never _unsupported(DartObject value) => throw InvalidGenerationSourceError(
    'Unsupported `JsonConverter` argument of type `${value.type}`.',
    element: element,
  );
}

class _ConverterMatch {
  final DartObject annotation;
  final DartType fieldType;
  final DartType jsonType;
  final ElementAnnotation? elementAnnotation;
  final String? genericTypeArg;

  _ConverterMatch(
    this.elementAnnotation,
    this.annotation,
    this.jsonType,
    this.genericTypeArg,
    this.fieldType,
  );
}

_ConverterMatch? _compatibleMatch(
  DartType targetType,
  ElementAnnotation? annotation,
  DartObject constantValue,
) {
  final constantType = constantValue.type;
  if (constantType is! InterfaceType) {
    return null;
  }
  final converterClassElement = constantType.element as ClassElement;

  final jsonConverterSuper = converterClassElement.allSupertypes
      .where((e) => _jsonConverterChecker.isExactly(e.element))
      .singleOrNull;

  if (jsonConverterSuper == null) {
    return null;
  }

  assert(jsonConverterSuper.element.typeParameters.length == 2);
  assert(jsonConverterSuper.typeArguments.length == 2);

  final fieldType = jsonConverterSuper.typeArguments[0];

  // Allow assigning T to T?
  if (fieldType == targetType || fieldType == targetType.promoteNonNullable()) {
    return _ConverterMatch(
      annotation,
      constantValue,
      jsonConverterSuper.typeArguments[1],
      null,
      fieldType,
    );
  }

  if (converterClassElement.typeParameters.isNotEmpty) {
    if (_useInstantiatedType(annotation, constantType)) {
      final instantiatedSuper = constantType.allSupertypes
          .where((e) => _jsonConverterChecker.isExactly(e.element))
          .singleOrNull;
      if (instantiatedSuper != null) {
        final instantiatedFieldType = instantiatedSuper.typeArguments[0];
        if (instantiatedFieldType == targetType ||
            instantiatedFieldType == targetType.promoteNonNullable()) {
          return _ConverterMatch(
            annotation,
            constantValue,
            instantiatedSuper.typeArguments[1],
            null,
            instantiatedFieldType,
          );
        }
      }
    }
  }

  final matchedTargetParam = _matchGenericTypeParam(fieldType, targetType);
  if (matchedTargetParam != null &&
      (!fieldType.isNullableType || targetType.isNullableType)) {
    assert(converterClassElement.typeParameters.isNotEmpty);
    if (converterClassElement.typeParameters.length > 1) {
      throw InvalidGenerationSourceError(
        '`JsonConverter` implementations can have no more than one type '
        'argument. `${converterClassElement.name}` has '
        '${converterClassElement.typeParameters.length}.',
        element: converterClassElement,
      );
    }

    final converterTypeParam = converterClassElement.typeParameters.single;
    final canBeNullable = converterTypeParam.bound?.isNullableType ?? true;
    final nullableSuffix =
        matchedTargetParam.isNullableType &&
            !fieldType.isNullableType &&
            canBeNullable
        ? '?'
        : '';

    final instantiatedConverter = converterClassElement.instantiate(
      typeArguments: [matchedTargetParam.promoteNonNullable()],
      nullabilitySuffix: constantType.nullabilitySuffix,
    );
    final instantiatedSuper = instantiatedConverter.allSupertypes
        .where((e) => _jsonConverterChecker.isExactly(e.element))
        .single;
    final substitutedFieldType = fieldType.isNullableType
        ? instantiatedSuper.typeArguments[0]
        : instantiatedSuper.typeArguments[0].promoteNonNullable();

    return _ConverterMatch(
      annotation,
      constantValue,
      instantiatedSuper.typeArguments[1],
      '${matchedTargetParam.element.name}$nullableSuffix',
      substitutedFieldType,
    );
  }

  return null;
}

bool _useInstantiatedType(ElementAnnotation? annotation, InterfaceType type) {
  final concrete = type.typeArguments.every((t) => t is! DynamicType);
  if (annotation == null || annotation.element is PropertyAccessorElement) {
    return concrete;
  }

  // ElementAnnotation doesn't expose its syntax tree. A '<' in an argument
  // (such as a string or a typed collection) is not a type argument.
  final unit = parseString(
    content: '${annotation.toSource()} class C {}',
    throwIfDiagnostics: false,
  ).unit;
  final node = unit.declarations.single.metadata.single;
  // Constructor arguments can infer a concrete type even without an explicit
  // type argument list. Preserve the existing fallback for bare converters.
  return node.typeArguments != null ||
      (concrete && (node.arguments?.arguments.isNotEmpty ?? false));
}

TypeParameterType? _matchGenericTypeParam(
  DartType rawFieldType,
  DartType targetType,
) {
  if (rawFieldType is TypeParameterType && targetType is TypeParameterType) {
    return targetType;
  }
  if (rawFieldType is InterfaceType &&
      targetType is InterfaceType &&
      rawFieldType.element == targetType.element &&
      rawFieldType.typeArguments.length == targetType.typeArguments.length) {
    TypeParameterType? found;
    for (var i = 0; i < rawFieldType.typeArguments.length; i++) {
      final rawArg = rawFieldType.typeArguments[i];
      final targetArg = targetType.typeArguments[i];
      if (rawArg == targetArg) continue;
      final sub = _matchGenericTypeParam(rawArg, targetArg);
      if (sub == null) return null;
      if (found != null && found.element != sub.element) return null;
      found = sub;
    }
    return found;
  }
  return null;
}

const _jsonConverterChecker = TypeChecker.typeNamed(
  JsonConverter,
  inPackage: 'json_annotation',
);
