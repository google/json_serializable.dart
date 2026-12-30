// Copyright (c) 2017, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:code_builder/code_builder.dart'
    hide Enum, FunctionType, RecordType;
import 'package:json_annotation/json_annotation.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';

import 'field_helpers.dart';
import 'shared_checkers.dart';
import 'type_helpers/config_types.dart';

export 'package:source_helper/source_helper.dart' show constructorByName;

const _jsonKeyChecker = TypeChecker.typeNamed(
  JsonKey,
  inPackage: 'json_annotation',
);

/// If an annotation exists on `element` the source is a 'real' field.
/// If the result is `null`, check the getter – it is a property.
// TODO: setters: github.com/google/json_serializable.dart/issues/24
DartObject? _jsonKeyAnnotation(FieldElement element) {
  for (final candidate in fieldHierarchyFor(element)) {
    final direct =
        _jsonKeyChecker.firstAnnotationOf(candidate) ??
        (candidate.getter == null
            ? null
            : _jsonKeyChecker.firstAnnotationOf(candidate.getter!));
    if (direct != null) {
      return direct;
    }
  }
  return null;
}

ConstantReader jsonKeyAnnotation(FieldElement element) =>
    ConstantReader(_jsonKeyAnnotation(element));

/// Returns `true` if [element] is annotated with [JsonKey].
bool hasJsonKeyAnnotation(FieldElement element) =>
    _jsonKeyAnnotation(element) != null;

ConstantReader jsonKeyAnnotationForCtorParam(FormalParameterElement element) =>
    ConstantReader(_jsonKeyChecker.firstAnnotationOf(element));

Never throwUnsupported(FieldElement element, String message) =>
    throw InvalidGenerationSourceError(
      'Error with `@JsonKey` on the `${element.name}` field. $message',
      element: element,
    );

T? readEnum<T extends Enum>(ConstantReader reader, List<T> values) =>
    reader.isNull
    ? null
    : enumValueForDartObject<T>(reader.objectValue, values, (f) => f.name);

T enumValueForDartObject<T>(
  DartObject source,
  List<T> items,
  String Function(T) name,
) => items[source.getField('index')!.toIntValue()!];

/// Return an instance of [JsonSerializable] corresponding to the provided
/// [reader].
// #CHANGE WHEN UPDATING json_annotation
JsonSerializable _valueForAnnotation(ConstantReader reader) => JsonSerializable(
  anyMap: reader.read('anyMap').literalValue as bool?,
  checked: reader.read('checked').literalValue as bool?,
  constructor: reader.read('constructor').literalValue as String?,
  createFactory: reader.read('createFactory').literalValue as bool?,
  createToJson: reader.read('createToJson').literalValue as bool?,
  createFieldMap: reader.read('createFieldMap').literalValue as bool?,
  createJsonKeys: reader.read('createJsonKeys').literalValue as bool?,
  createPerFieldToJson:
      reader.read('createPerFieldToJson').literalValue as bool?,
  dateTimeUtc: reader.read('dateTimeUtc').literalValue as bool?,
  disallowUnrecognizedKeys:
      reader.read('disallowUnrecognizedKeys').literalValue as bool?,
  explicitToJson: reader.read('explicitToJson').literalValue as bool?,
  fieldRename: readEnum(reader.read('fieldRename'), FieldRename.values),
  genericArgumentFactories:
      reader.read('genericArgumentFactories').literalValue as bool?,
  ignoreUnannotated: reader.read('ignoreUnannotated').literalValue as bool?,
  includeIfNull: reader.read('includeIfNull').literalValue as bool?,
  createJsonSchema: reader.read('createJsonSchema').literalValue as bool?,
);

/// Returns a [ClassConfig] with values from the [JsonSerializable]
/// instance represented by [reader].
///
/// For fields that are not defined in [JsonSerializable] or `null` in [reader],
/// use the values in [config].
///
/// Note: if [JsonSerializable.genericArgumentFactories] is `false` for [reader]
/// and `true` for [config], the corresponding field in the return value will
/// only be `true` if [classElement] has type parameters.
ClassConfig mergeConfig(
  ClassConfig config,
  ConstantReader reader, {
  required ClassElement classElement,
}) {
  final annotation = _valueForAnnotation(reader);
  assert(config.ctorParams.isEmpty);

  final constructor = annotation.constructor ?? config.constructor;
  final constructorInstance = _constructorByNameOrNull(
    classElement,
    constructor,
  );

  final ctorParams = <FormalParameterElement>[
    ...?constructorInstance?.formalParameters,
  ];

  final converters = reader.read('converters');

  return ClassConfig(
    anyMap: annotation.anyMap ?? config.anyMap,
    checked: annotation.checked ?? config.checked,
    constructor: constructor,
    createFactory: annotation.createFactory ?? config.createFactory,
    createToJson: annotation.createToJson ?? config.createToJson,
    createFieldMap: annotation.createFieldMap ?? config.createFieldMap,
    createJsonKeys: annotation.createJsonKeys ?? config.createJsonKeys,
    createPerFieldToJson:
        annotation.createPerFieldToJson ?? config.createPerFieldToJson,
    disallowUnrecognizedKeys:
        annotation.disallowUnrecognizedKeys ?? config.disallowUnrecognizedKeys,
    explicitToJson: annotation.explicitToJson ?? config.explicitToJson,
    fieldRename: annotation.fieldRename ?? config.fieldRename,
    genericArgumentFactories:
        annotation.genericArgumentFactories ??
        (classElement.typeParameters.isNotEmpty &&
            config.genericArgumentFactories),
    ignoreUnannotated: annotation.ignoreUnannotated ?? config.ignoreUnannotated,
    includeIfNull: annotation.includeIfNull ?? config.includeIfNull,
    ctorParams: ctorParams,
    converters: converters.isNull ? const [] : converters.listValue,
    createJsonSchema: annotation.createJsonSchema ?? config.createJsonSchema,
    dateTimeUtc: annotation.dateTimeUtc ?? config.dateTimeUtc,
  );
}

ConstructorElement? _constructorByNameOrNull(
  ClassElement classElement,
  String name,
) {
  try {
    return constructorByName(classElement, name);
  } on InvalidGenerationSourceError {
    return null;
  }
}

/// If [targetType] is an enum, returns the [FieldElement] instances associated
/// with its values.
///
/// Otherwise, `null`.
Iterable<FieldElement>? iterateEnumFields(DartType targetType) =>
    targetType.isEnum ? targetType.enumConstants : null;

extension DartTypeExtension on DartType {
  DartType promoteNonNullable() => switch (this) {
    final TypeParameterType t => t.element.instantiate(
      nullabilitySuffix: NullabilitySuffix.none,
    ),
    final RecordType r when _typeSystemFor(r) == null => RecordType(
      positional: [for (final f in r.positionalFields) f.type],
      named: {for (final f in r.namedFields) f.name: f.type},
      nullabilitySuffix: NullabilitySuffix.none,
    ),
    _ => _typeSystemFor(this)?.promoteToNonNull(this) ?? this,
  };
}

TypeSystem? _typeSystemFor(DartType type) {
  if (type.element?.library?.typeSystem case final ts?) return ts;
  if (type.alias?.element.library.typeSystem case final ts?) return ts;
  if (Zone.current[#_targetLibrary] case final LibraryElement lib) {
    return lib.typeSystem;
  }
  return switch (type) {
    RecordType(:final positionalFields, :final namedFields) =>
      positionalFields
              .map((f) => _typeSystemFor(f.type))
              .nonNulls
              .firstOrNull ??
          namedFields.map((f) => _typeSystemFor(f.type)).nonNulls.firstOrNull,
    FunctionType(
      :final returnType,
      :final normalParameterTypes,
      :final optionalParameterTypes,
      :final namedParameterTypes,
      :final typeParameters,
    ) =>
      _typeSystemFor(returnType) ??
          normalParameterTypes.map(_typeSystemFor).nonNulls.firstOrNull ??
          optionalParameterTypes.map(_typeSystemFor).nonNulls.firstOrNull ??
          namedParameterTypes.values.map(_typeSystemFor).nonNulls.firstOrNull ??
          typeParameters.firstOrNull?.library?.typeSystem,
    _ => null,
  };
}

String ifNullOrElse(String test, String ifNull, String ifNotNull) =>
    '$test == null ? $ifNull : $ifNotNull';

String encodedFieldName(FieldRename fieldRename, String declaredName) =>
    switch (fieldRename) {
      FieldRename.none => declaredName,
      FieldRename.snake => declaredName.snake,
      FieldRename.screamingSnake => declaredName.snake.toUpperCase(),
      FieldRename.kebab => declaredName.kebab,
      FieldRename.pascal => declaredName.pascal,
    };

/// Runs [action] with [library] as the active target library for [typeToCode].
T runWithTargetLibrary<T>(LibraryElement library, T Function() action) =>
    runZoned(action, zoneValues: {#_targetLibrary: library});

DartType _makeNullable(DartType type, LibraryElement library) {
  if (type.alias case final alias?) {
    return alias.element.instantiate(
      typeArguments: alias.typeArguments,
      nullabilitySuffix: NullabilitySuffix.question,
    );
  }
  return library.typeSystem.leastUpperBound(
    type,
    library.typeProvider.nullType,
  );
}

String _unscopedTypeToCode(DartType type, {bool forceNullable = false}) {
  final text = type.getDisplayString();
  if (forceNullable &&
      !type.isNullableType &&
      text != 'dynamic' &&
      text != 'void') {
    return '$text?';
  }
  return text;
}

String _stripTypeArguments(String code) {
  final genericStart = code.indexOf('<');
  return genericStart == -1 ? code : code.substring(0, genericStart);
}

Never _throwUnresolvable(Element element, LibraryElement library) {
  final name = element.displayName;
  final source = switch (element.library?.uri) {
    final uri? => ' from `$uri`',
    null => '',
  };
  final hint = element.isPrivate
      ? '`$name` is private to its declaring library.'
      : library.firstFragment.scope.lookup(name).getter != null
      ? 'Add a prefixed import for `$name`.'
      : 'Add an import for `$name`.';
  throw InvalidGenerationSourceError(
    'Cannot refer to `$name`$source in `${library.uri}`. $hint',
    element: element,
  );
}

/// Return the Dart code presentation for the given [type].
///
/// When called inside [runWithTargetLibrary], qualifies declarations imported
/// with a prefix and, when [allowUnresolvable] is `false` (the default, for
/// emitted Dart source), throws [InvalidGenerationSourceError] if a declaration
/// cannot be referred to in the target library. Pass `allowUnresolvable: true`
/// when formatting types for diagnostic error messages.
///
/// Outside [runWithTargetLibrary] (for example, when `TypeHelper`s from
/// `package:json_serializable/type_helper.dart` are invoked standalone), falls
/// back to unqualified formatting.
String typeToCode(
  DartType type, {
  bool forceNullable = false,
  bool allowUnresolvable = false,
}) {
  final library = Zone.current[#_targetLibrary] as LibraryElement?;
  if (library == null) {
    return _unscopedTypeToCode(type, forceNullable: forceNullable);
  }
  final target = forceNullable ? _makeNullable(type, library) : type;
  try {
    return typeToSource(
      target,
      library: library,
      onUnresolvable: allowUnresolvable
          ? (element) => element.displayName
          : (element) => _throwUnresolvable(element, library),
    );
    // ignore: avoid_catching_errors
  } on UnsupportedError {
    if (allowUnresolvable) {
      return target.getDisplayString();
    }
    rethrow;
  }
}

/// Returns the code that refers to [element] in the library being generated,
/// including its import prefix.
///
/// Returns `null` if that library cannot refer to [element], or when called
/// outside [runWithTargetLibrary].
String? tryElementToCode(Element element) =>
    switch (Zone.current[#_targetLibrary]) {
      final LibraryElement library => tryElementToSource(
        element,
        library: library,
      ),
      _ => null,
    };

/// Keep import prefixes in converter arguments visible inside map callbacks.
String collectionParameterName(String base) {
  var name = base;
  if (Zone.current[#_targetLibrary] case final LibraryElement library) {
    final scope = library.firstFragment.scope;
    for (var i = 2; scope.lookup(name).getter is PrefixElement; i++) {
      name = '$base$i';
    }
  }
  return name;
}

/// The names a generated `fromJson` function declares around the code for a
/// field.
Set<String> fromJsonLocalNames(ClassConfig config) => {
  'json',
  if (config.checked) ...{'v', 'val'},
};

/// The names a generated `toJson` function declares around the code for a
/// field.
const toJsonLocalNames = {'instance'};

final _prefixPattern = RegExp(r'^(?:const )?(\w+)\.');

/// Throws an [InvalidGenerationSourceError] if [code] starts with an import
/// prefix that is hidden by one of [localNames].
void checkPrefixNotHidden(
  String code,
  Set<String> localNames,
  FieldElement field,
) {
  final name = _prefixPattern.firstMatch(code)?.group(1);
  if (name == null || !localNames.contains(name)) return;
  if (Zone.current[#_targetLibrary] case final LibraryElement library
      when library.firstFragment.scope.lookup(name).getter is PrefixElement) {
    throw InvalidGenerationSourceError(
      'Cannot refer to `$code` because the import prefix `$name` has the same '
      'name as a variable in the generated code. Use a different import '
      'prefix.',
      element: field,
    );
  }
}

/// Unwraps any leading type alias whose target is a type parameter.
///
/// Dart forbids constructor invocation and static member access on such aliases
/// (`instantiate_type_alias_expands_to_type_parameter`).
DartType unwrapTypeParameterAlias(DartType type) {
  var current = type;
  while (true) {
    final alias = current.alias;
    if (alias == null) return current;
    if (alias.element.aliasedType case final TypeParameterType aliasedParam) {
      final index = alias.element.typeParameters.indexOf(aliasedParam.element);
      if (index >= 0) {
        current = alias.typeArguments[index];
        continue;
      }
    }
    return current;
  }
}

/// Like [staticTargetTypeCode], but returns `null` if [type] cannot be referred
/// to in the active target library instead of throwing.
String? tryStaticTargetTypeCode(DartType type) {
  final unwrapped = unwrapTypeParameterAlias(type).promoteNonNullable();
  final library = Zone.current[#_targetLibrary] as LibraryElement?;
  if (library == null) {
    return _stripTypeArguments(unwrapped.getDisplayString());
  }
  // Return '' for unresolvable elements so private or unimported type arguments
  // (stripped below) do not fail resolution; if the target itself is
  // unresolvable, `target` is empty and callers can fall back or throw.
  final code = typeToSource(
    unwrapped,
    library: library,
    onUnresolvable: (_) => '',
  );
  final target = _stripTypeArguments(code);
  return target.isEmpty ? null : target;
}

/// Returns Dart source for referencing static members (such as enum constants)
/// on [type], preserving any import prefix or non-identity alias.
///
/// Unwraps type-parameter aliases and omits type arguments, both of which Dart
/// forbids on static member access (`class_instantiation_access_to_member`).
String staticTargetTypeCode(DartType type) =>
    tryStaticTargetTypeCode(type) ??
    typeToCode(unwrapTypeParameterAlias(type).promoteNonNullable());

/// Converts [obj] to a Dart code String, properly evaluating [Expression]s
/// with [DartEmitter] when present.
String toCodeString(Object? obj) {
  if (obj is Expression) {
    return obj.accept(DartEmitter()).toString();
  }
  return obj.toString();
}

/// Returns an [Expression] representing [value] escaped as a valid Dart string
/// literal via [escapeDartString].
Expression escapedStringLiteral(String value) =>
    CodeExpression(Code(escapeDartString(value)));

/// Wraps [expression] with a trailing `!` by default (needed when non-nullable
/// type inference or a non-nullable context requires it, such as `Iterable.map`
/// or `Map.map`), while allowing nullable contexts to omit the `!` via
/// [withoutUnnecessaryNullCheck].
Expression optionalNullCheck(Expression expression) =>
    _OptionalNullCheckExpression(expression);

/// Returns [expression] without a trailing `!` if it was created by
/// [optionalNullCheck], otherwise returns [expression] unchanged.
Expression withoutUnnecessaryNullCheck(Expression expression) =>
    expression is _OptionalNullCheckExpression ? expression.target : expression;

class _OptionalNullCheckExpression extends Expression {
  final Expression target;

  const _OptionalNullCheckExpression(this.target);

  @override
  R accept<R>(ExpressionVisitor<R> visitor, [R? context]) =>
      target.nullChecked.accept(visitor, context);

  @override
  Expression get nullChecked => target.nullChecked;
}

/// Returns an [Expression] that emits `<expression> as <typeCode>` without
/// outer parentheses when standalone, while parenthesizing when chained with
/// member access or operators.
Expression castExpression(Expression expression, String typeCode) =>
    _CastExpression(expression, typeCode);

class _CastExpression extends Expression {
  @override
  final Expression expression;
  final String typeCode;

  const _CastExpression(this.expression, this.typeCode);

  Expression get _unparenthesized =>
      CodeExpression(Code('${toCodeString(expression)} as $typeCode'));

  @override
  R accept<R>(ExpressionVisitor<R> visitor, [R? context]) =>
      _unparenthesized.accept(visitor, context);

  @override
  ParenthesizedExpression get parenthesized => _unparenthesized.parenthesized;

  @override
  Expression property(String name) => parenthesized.property(name);

  @override
  Expression nullSafeProperty(String name) =>
      parenthesized.nullSafeProperty(name);

  @override
  Expression get nullChecked => parenthesized.nullChecked;

  @override
  Expression index(Expression index) => parenthesized.index(index);

  @override
  Expression call(
    Iterable<Expression> positionalArguments, [
    Map<String, Expression> namedArguments = const {},
    List<Reference> typeArguments = const [],
  ]) => parenthesized.call(positionalArguments, namedArguments, typeArguments);

  @override
  Expression asA(Expression other) => parenthesized.asA(other);

  @override
  Expression isA(Expression other) => parenthesized.isA(other);

  @override
  Expression isNotA(Expression other) => parenthesized.isNotA(other);

  @override
  Expression greaterThan(Expression other) => parenthesized.greaterThan(other);

  @override
  Expression lessThan(Expression other) => parenthesized.lessThan(other);

  @override
  Expression greaterOrEqualTo(Expression other) =>
      parenthesized.greaterOrEqualTo(other);

  @override
  Expression lessOrEqualTo(Expression other) =>
      parenthesized.lessOrEqualTo(other);

  @override
  Expression operatorAdd(Expression other) => parenthesized.operatorAdd(other);

  @override
  Expression operatorSubtract(Expression other) =>
      parenthesized.operatorSubtract(other);

  @override
  Expression operatorMultiply(Expression other) =>
      parenthesized.operatorMultiply(other);

  @override
  Expression operatorDivide(Expression other) =>
      parenthesized.operatorDivide(other);

  @override
  Expression operatorIntDivide(Expression other) =>
      parenthesized.operatorIntDivide(other);

  @override
  Expression operatorEuclideanModulo(Expression other) =>
      parenthesized.operatorEuclideanModulo(other);
}

Expression? defaultDecodeLogic(
  DartType targetType,
  Expression expression, {
  bool defaultProvided = false,
}) {
  if (targetType.isDartCoreObject && !targetType.isNullableType) {
    final question = defaultProvided ? '?' : '';
    // TODO: https://github.com/dart-lang/tools/issues/1140 - using castExpression
    // for unparenthesized argument cast.
    return castExpression(expression, 'Object$question');
  } else if (targetType.isDartCoreObject || targetType is DynamicType) {
    // just return it as-is. We'll hope it's safe.
    return expression;
  } else if (targetType.isDartCoreDouble) {
    final targetTypeNullable = defaultProvided || targetType.isNullableType;
    final numType = targetTypeNullable ? refer('num?') : refer('num');
    return targetTypeNullable
        ? expression.asA(numType).nullSafeProperty('toDouble').call([])
        : expression.asA(numType).property('toDouble').call([]);
  } else if (targetType.isDartCoreInt) {
    final targetTypeNullable = defaultProvided || targetType.isNullableType;
    final numType = targetTypeNullable ? refer('num?') : refer('num');
    return targetTypeNullable
        ? expression.asA(numType).nullSafeProperty('toInt').call([])
        : expression.asA(numType).property('toInt').call([]);
  } else if (simpleJsonTypeChecker.isAssignableFromType(targetType)) {
    final typeCode = typeToCode(targetType, forceNullable: defaultProvided);
    final targetTypeNullable = defaultProvided || targetType.isNullableType;
    final numType = targetTypeNullable ? refer('num?') : refer('num');
    if (const TypeChecker.fromUrl(
      'dart:core#double',
    ).isAssignableFromType(targetType)) {
      final toDoubleExpr = targetTypeNullable
          ? expression.asA(numType).nullSafeProperty('toDouble').call([])
          : expression.asA(numType).property('toDouble').call([]);
      return castExpression(toDoubleExpr, typeCode);
    }
    if (const TypeChecker.fromUrl(
      'dart:core#int',
    ).isAssignableFromType(targetType)) {
      final toIntExpr = targetTypeNullable
          ? expression.asA(numType).nullSafeProperty('toInt').call([])
          : expression.asA(numType).property('toInt').call([]);
      return castExpression(toIntExpr, typeCode);
    }
    // TODO: https://github.com/dart-lang/tools/issues/1140 - using castExpression
    // for unparenthesized argument cast.
    return castExpression(expression, typeCode);
  }

  return null;
}

const jsonSerializableChecker = TypeChecker.fromUrl(
  'package:json_annotation/src/json_serializable.dart#JsonSerializable',
);
