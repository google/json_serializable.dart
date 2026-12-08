// Copyright (c) 2018, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// @dart=3.8

import 'dart:collection';

import 'package:json_annotation/json_annotation.dart';
import 'package:source_gen_test/annotations.dart';

import 'issue_1124_typedef_base.dart' show Issue1124Base;
import 'issue_1124_typedef_base.dart' as issue1124_prefix;
import 'issue_19_prefixed_types.dart'
    as issue19_prefix
    hide HiddenEnum, UnimportedAlias, UnimportedNested, UnimportedUnsupported;

part 'checked_test_input.dart';
part 'constants_copy.dart';
part 'core_subclass_type_input.dart';
part 'default_value_input.dart';
part 'extends_jsonkey_override.dart';
part 'field_namer_input.dart';
part 'generic_test_input.dart';
part 'inheritance_test_input.dart';
part 'json_converter_test_input.dart';
part 'map_key_variety_test_input.dart';
part 'setter_test_input.dart';
part 'to_from_json_test_input.dart';
part 'unknown_enum_value_test_input.dart';
part 'patch_tri_state_test_input.dart';

@ShouldThrow('`@JsonSerializable` can only be used on classes.')
@JsonSerializable() // ignore: invalid_annotation_target
const theAnswer = 42;

@ShouldThrow('`@JsonSerializable` can only be used on classes.')
@JsonSerializable() // ignore: invalid_annotation_target
enum UnsupportedEnum { not, valid }

@ShouldThrow('`@JsonSerializable` can only be used on classes.')
@JsonSerializable() // ignore: invalid_annotation_target
Object annotatedMethod() => throw UnimplementedError();

@ShouldGenerate(r'''
OnlyStaticMembers _$OnlyStaticMembersFromJson(Map<String, dynamic> json) =>
    OnlyStaticMembers();

Map<String, dynamic> _$OnlyStaticMembersToJson(OnlyStaticMembers instance) =>
    <String, dynamic>{};
''')
@JsonSerializable()
class OnlyStaticMembers {
  // To ensure static members are not considered for serialization.
  static const answer = 42;
  static final reason = DateTime.now();

  static int get understand => 42;
}

@ShouldGenerate(r'''
GeneralTestClass1 _$GeneralTestClass1FromJson(Map<String, dynamic> json) =>
    GeneralTestClass1()
      ..firstName = json['firstName'] as String
      ..lastName = json['lastName'] as String
      ..height = (json['h'] as num).toInt()
      ..dateOfBirth = DateTime.parse(json['dateOfBirth'] as String)
      ..dynamicType = json['dynamicType']
      ..varType = json['varType']
      ..listOfInts = (json['listOfInts'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList();

Map<String, dynamic> _$GeneralTestClass1ToJson(GeneralTestClass1 instance) =>
    <String, dynamic>{
      'firstName': instance.firstName,
      'lastName': instance.lastName,
      'h': instance.height,
      'dateOfBirth': instance.dateOfBirth.toIso8601String(),
      'dynamicType': instance.dynamicType,
      'varType': instance.varType,
      'listOfInts': instance.listOfInts,
    };
''')
@JsonSerializable()
class GeneralTestClass1 {
  late String firstName, lastName;
  @JsonKey(name: 'h')
  late int height;
  late DateTime dateOfBirth;
  dynamic dynamicType;

  //ignore: prefer_typing_uninitialized_variables,type_annotate_public_apis,inference_failure_on_uninitialized_variable, strict_top_level_inference
  var varType;
  late List<int> listOfInts;
}

@ShouldGenerate(r'''
GeneralTestClass2 _$GeneralTestClass2FromJson(Map<String, dynamic> json) =>
    GeneralTestClass2(
      (json['height'] as num).toInt(),
      json['firstName'] as String,
      json['lastName'] as String?,
    )..dateOfBirth = DateTime.parse(json['dateOfBirth'] as String);

Map<String, dynamic> _$GeneralTestClass2ToJson(GeneralTestClass2 instance) =>
    <String, dynamic>{
      'firstName': instance.firstName,
      'lastName': instance.lastName,
      'height': instance.height,
      'dateOfBirth': instance.dateOfBirth.toIso8601String(),
    };
''')
@JsonSerializable()
class GeneralTestClass2 {
  final String firstName;
  final String? lastName;
  late int height;
  late DateTime dateOfBirth;

  GeneralTestClass2(this.height, String firstName, [this.lastName])
    // ignore: prefer_initializing_formals
    : firstName = firstName;
}

@ShouldGenerate(r'''
FinalFields _$FinalFieldsFromJson(Map<String, dynamic> json) =>
    FinalFields((json['a'] as num).toInt());

Map<String, dynamic> _$FinalFieldsToJson(FinalFields instance) =>
    <String, dynamic>{'a': instance.a};
''')
@JsonSerializable()
class FinalFields {
  final int a;

  int get b => 4;

  FinalFields(this.a);
}

@ShouldGenerate(r'''
FinalFieldsNotSetInCtor _$FinalFieldsNotSetInCtorFromJson(
  Map<String, dynamic> json,
) => FinalFieldsNotSetInCtor();

Map<String, dynamic> _$FinalFieldsNotSetInCtorToJson(
  FinalFieldsNotSetInCtor instance,
) => <String, dynamic>{};
''')
@JsonSerializable()
class FinalFieldsNotSetInCtor {
  final int a = 1;

  FinalFieldsNotSetInCtor();
}

@ShouldGenerate(r'''
SetSupport _$SetSupportFromJson(Map<String, dynamic> json) => SetSupport(
  (json['values'] as List<dynamic>).map((e) => (e as num).toInt()).toSet(),
);

Map<String, dynamic> _$SetSupportToJson(SetSupport instance) =>
    <String, dynamic>{'values': instance.values.toList()};
''')
@JsonSerializable()
class SetSupport {
  final Set<int> values;

  SetSupport(this.values);
}

@ShouldThrow('''
Could not generate `toJson` code for `watch`.
To support the type `Stopwatch` you can:
$converterOrKeyInstructions''')
@JsonSerializable(createFactory: false)
class NoSerializeFieldType {
  Stopwatch? watch;
}

@ShouldThrow('''
Could not generate `fromJson` code for `watch`.
To support the type `Stopwatch` you can:
$converterOrKeyInstructions''')
@JsonSerializable(createToJson: false)
class NoDeserializeFieldType {
  Stopwatch? watch;
}

@ShouldThrow('''
Could not generate `toJson` code for `durationDateTimeMap` because of type `Duration`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable(createFactory: false)
class NoSerializeBadKey {
  late Map<Duration, DateTime> durationDateTimeMap;
}

@ShouldThrow('''
Could not generate `fromJson` code for `durationDateTimeMap` because of type `Duration`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable(createToJson: false)
class NoDeserializeBadKey {
  late Map<Duration, DateTime> durationDateTimeMap;
}

@ShouldGenerate(r'''
Map<String, dynamic> _$IncludeIfNullOverrideToJson(
  IncludeIfNullOverride instance,
) => <String, dynamic>{'number': instance.number, 'str': ?instance.str};
''')
@JsonSerializable(createFactory: false, includeIfNull: false)
class IncludeIfNullOverride {
  @JsonKey(includeIfNull: true)
  int? number;
  String? str;
}

// https://github.com/google/json_serializable.dart/issues/7 regression
@ShouldThrow('The class `NoCtorClass` has no default constructor.')
@JsonSerializable()
class NoCtorClass {
  late final int member;

  //ignore: avoid_unused_constructor_parameters
  factory NoCtorClass.fromJson(Map<String, dynamic> json) =>
      throw UnimplementedError();
}

// https://github.com/google/json_serializable.dart/issues/7 regression
@ShouldThrow(
  'The class `WrongConstructorNameClass` does not have a constructor with the '
  'name `bob`.',
)
@JsonSerializable(constructor: 'bob')
class WrongConstructorNameClass {
  late final int member;
}

@ShouldThrow(
  'More than one field has the JSON key for name "str".',
  element: 'str',
)
@JsonSerializable(createFactory: false)
class KeyDupesField {
  @JsonKey(name: 'str')
  late int number;

  late String str;
}

@ShouldThrow(
  'More than one field has the JSON key for name "a".',
  element: 'str',
)
@JsonSerializable(createFactory: false)
class DupeKeys {
  @JsonKey(name: 'a')
  late int number;

  @JsonKey(name: 'a')
  late String str;
}

@ShouldGenerate(r'''
Map<String, dynamic> _$IgnoredFieldClassToJson(IgnoredFieldClass instance) =>
    <String, dynamic>{
      'ignoredFalseField': instance.ignoredFalseField,
      'ignoredNullField': instance.ignoredNullField,
    };
''')
@JsonSerializable(createFactory: false)
class IgnoredFieldClass {
  // ignore: deprecated_member_use
  @JsonKey(ignore: true)
  late int ignoredTrueField;

  // ignore: deprecated_member_use
  @JsonKey(ignore: false)
  late int ignoredFalseField;

  late int ignoredNullField;
}

@ShouldThrow(
  'Cannot populate the required constructor argument: ignoredTrueField. It is '
  'assigned to a field not meant to be used in fromJson.',
  element: 'new',
)
@JsonSerializable()
class IgnoredFieldCtorClass {
  @JsonKey(includeFromJson: false, includeToJson: false)
  int ignoredTrueField;

  IgnoredFieldCtorClass(this.ignoredTrueField);
}

@ShouldThrow(
  'Error with `@JsonKey` on the `ignoredTrueField` field. '
  'Cannot use both `ignore` and `includeToJson` on the same field. '
  'Since `ignore` is deprecated, you should only use `includeToJson`.',
)
@JsonSerializable()
class IgnoreAndIncludeToJsonFieldCtorClass {
  // ignore: deprecated_member_use
  @JsonKey(ignore: true, includeToJson: true)
  int? ignoredTrueField;
}

@ShouldThrow(
  'Error with `@JsonKey` on the `ignoredTrueField` field. '
  'Cannot use both `ignore` and `includeFromJson` on the same field. '
  'Since `ignore` is deprecated, you should only use `includeFromJson`.',
)
@JsonSerializable()
class IgnoreAndIncludeFromJsonFieldCtorClass {
  // ignore: deprecated_member_use
  @JsonKey(ignore: true, includeFromJson: true)
  int? ignoredTrueField;
}

@ShouldThrow(
  'Cannot populate the required constructor argument: '
  '_privateField. It is assigned to a private field.',
  element: 'new',
)
@JsonSerializable()
class PrivateFieldCtorClass {
  // ignore: unused_field
  final int _privateField;

  PrivateFieldCtorClass(this._privateField);
}

@ShouldThrow(
  'Cannot populate the required constructor argument: '
  'standaloneParam. It does not correspond to any field or getter on the '
  'class.',
  element: 'new',
)
@JsonSerializable()
class StandaloneCtorParamClass {
  // ignore: avoid_unused_constructor_parameters
  StandaloneCtorParamClass({required int standaloneParam});
}

@ShouldThrow(
  'Cannot populate the required constructor argument: '
  'standaloneOptionalParam. It does not correspond to any field or getter on '
  'the class.',
  element: 'new',
)
@JsonSerializable()
class StandaloneOptionalPositionalCtorParamClass {
  final int field;

  StandaloneOptionalPositionalCtorParamClass(
    this.field, [
    // ignore: avoid_unused_constructor_parameters
    int? standaloneOptionalParam,
  ]);
}

@ShouldThrow(
  'Error with `@JsonKey` on the `field` field. '
  'Cannot set both `disallowNullValue` and `includeIfNull` to `true`. '
  'This leads to incompatible `toJson` and `fromJson` behavior.',
  element: 'field',
)
@JsonSerializable()
class IncludeIfNullDisallowNullClass {
  @JsonKey(includeIfNull: true, disallowNullValue: true)
  late int field;
}

@ShouldThrow(
  'The `JsonValue` annotation on `BadEnum.value` does not have a value '
  'of type String, int, or null.',
  element: 'value',
)
@JsonSerializable()
class JsonValueWithBool {
  late BadEnum field;
}

enum BadEnum {
  @JsonValue(true)
  value,
}

@ShouldGenerate(r'''const _$GoodEnumEnumMap = {
  GoodEnum.noAnnotation: 'noAnnotation',
  GoodEnum.stringAnnotation: 'string annotation',
  GoodEnum.stringAnnotationWeird: r"string annotation with $ funky 'values'",
  GoodEnum.intValue: 42,
  GoodEnum.nullValue: null,
};
''', contains: true)
@JsonSerializable()
class JsonValueValid {
  late GoodEnum field;
}

enum GoodEnum {
  noAnnotation,
  @JsonValue('string annotation')
  stringAnnotation,
  @JsonValue("string annotation with \$ funky 'values'")
  stringAnnotationWeird,
  @JsonValue(42)
  intValue,
  @JsonValue(null)
  nullValue,
}

@ShouldGenerate(r'''
FieldWithFromJsonCtorAndTypeParams _$FieldWithFromJsonCtorAndTypeParamsFromJson(
  Map<String, dynamic> json,
) => FieldWithFromJsonCtorAndTypeParams()
  ..customOrders = json['customOrders'] == null
      ? null
      : MyList<GeneralTestClass2, int>.fromJson(
          (json['customOrders'] as List<dynamic>)
              .map((e) => GeneralTestClass2.fromJson(e as Map<String, dynamic>))
              .toList(),
        );
''')
@JsonSerializable(createToJson: false)
class FieldWithFromJsonCtorAndTypeParams {
  MyList<GeneralTestClass2, int>? customOrders;
}

class MyList<T, Q> extends ListBase<T> {
  final List<T> _data;

  MyList(Iterable<T> source) : _data = source.toList();

  factory MyList.fromJson(List<T> items) => MyList(items);

  @override
  int get length => _data.length;

  @override
  set length(int value) {
    _data.length = value;
  }

  @override
  T operator [](int index) => _data[index];

  @override
  void operator []=(int index, T value) {
    _data[index] = value;
  }
}

mixin _PropInMixinI448RegressionMixin {
  late int nullable;
}

@ShouldGenerate(r'''
PropInMixinI448Regression _$PropInMixinI448RegressionFromJson(
  Map<String, dynamic> json,
) => PropInMixinI448Regression()
  ..nullable = (json['nullable'] as num).toInt()
  ..notNullable = (json['notNullable'] as num).toInt();

Map<String, dynamic> _$PropInMixinI448RegressionToJson(
  PropInMixinI448Regression instance,
) => <String, dynamic>{
  'nullable': instance.nullable,
  'notNullable': instance.notNullable,
};
''')
@JsonSerializable()
class PropInMixinI448Regression with _PropInMixinI448RegressionMixin {
  @JsonKey()
  late int notNullable;
}

@ShouldGenerate(r'''
IgnoreUnannotated _$IgnoreUnannotatedFromJson(Map<String, dynamic> json) =>
    IgnoreUnannotated()..annotated = (json['annotated'] as num).toInt();

Map<String, dynamic> _$IgnoreUnannotatedToJson(IgnoreUnannotated instance) =>
    <String, dynamic>{'annotated': instance.annotated};
''')
@JsonSerializable(ignoreUnannotated: true)
class IgnoreUnannotated {
  @JsonKey()
  late int annotated;

  late int unannotated;
}

@ShouldGenerate(r'''
SubclassedJsonKey _$SubclassedJsonKeyFromJson(Map<String, dynamic> json) =>
    SubclassedJsonKey()
      ..annotatedWithSubclass = _myFromJson(json['bob'] as String);

Map<String, dynamic> _$SubclassedJsonKeyToJson(SubclassedJsonKey instance) =>
    <String, dynamic>{'bob': _myToJson(instance.annotatedWithSubclass)};
''')
@JsonSerializable(ignoreUnannotated: true)
class SubclassedJsonKey {
  @MyJsonKey()
  late int annotatedWithSubclass;
}

class MyJsonKey extends JsonKey {
  const MyJsonKey()
    : super(name: 'bob', fromJson: _myFromJson, toJson: _myToJson);
}

int _myFromJson(String value) => int.parse(value);

String _myToJson(int value) => value.toString();

@ShouldGenerate(r'''
OverrideGetterExampleI613 _$OverrideGetterExampleI613FromJson(
  Map<String, dynamic> json,
) => OverrideGetterExampleI613()..id = json['id'] as String;

Map<String, dynamic> _$OverrideGetterExampleI613ToJson(
  OverrideGetterExampleI613 instance,
) => <String, dynamic>{'id': instance.id};
''')
@JsonSerializable()
class OverrideGetterExampleI613 extends OverrideGetterExampleI613Super {
  @override
  String get id => throw UnimplementedError();
}

class OverrideGetterExampleI613Super {
  set id(String value) => throw UnimplementedError();

  String get id => throw UnimplementedError();
}

@ShouldThrow(
  'Expecting a `fromJson` constructor with exactly one positional parameter. '
  'Found a constructor with 0 parameters.',
  element: 'fromJson',
)
@JsonSerializable()
class InvalidChildClassFromJson {
  late NoParamFromJsonCtor field;
}

class NoParamFromJsonCtor {
  NoParamFromJsonCtor.fromJson();
}

@ShouldThrow(
  'Expecting a `fromJson` constructor with exactly one positional parameter. '
  'The only extra parameters allowed are functions of the form '
  '`T Function(Object?) fromJsonT` '
  'where `T` is a type parameter of the target type.',
  element: 'fromJson',
)
@JsonSerializable()
class InvalidChildClassFromJson2 {
  late ExtraParamFromJsonCtor field;
}

class ExtraParamFromJsonCtor {
  // ignore: avoid_unused_constructor_parameters
  ExtraParamFromJsonCtor.fromJson(Map<String, dynamic> json, int oops);

  Map<String, dynamic> toJson() => throw UnimplementedError();
}

@ShouldThrow(
  'Expecting a `toJson` function with no required parameters. '
  'The only extra parameters allowed are functions of the form '
  '`Object Function(T) toJsonT` where `T` is a type parameter of the target '
  ' type.',
  element: 'toJson',
)
@JsonSerializable()
class InvalidChildClassFromJson3 {
  late ExtraParamToJson field;
}

class ExtraParamToJson {
  // ignore: avoid_unused_constructor_parameters
  ExtraParamToJson.fromJson(Map<String, dynamic> json);

  Map<String, dynamic> toJson(int bob) => throw UnimplementedError();
}

@ShouldGenerate(r'''
Map<String, dynamic> _$Issue1038RegressionTestToJson(
  Issue1038RegressionTest instance,
) => <String, dynamic>{'id': instance.id, 'ean': instance.ean};
''')
@JsonSerializable(createFactory: false)
class Issue1038RegressionTest {
  final String? id;
  final String? ean;

  Issue1038RegressionTest.id(this.id) : ean = null;

  Issue1038RegressionTest.ean(this.ean) : id = null;
}

class Issue1124Class {
  Issue1124Class();

  factory Issue1124Class.fromJson(Map<String, dynamic> _) => Issue1124Class();

  Map<String, dynamic> toJson() => throw UnimplementedError();
}

typedef Issue1124Alias = Issue1124Class;
typedef NullableIssue1124Alias = Issue1124Class?;
typedef MyListAlias<T> = MyList<T, int>;
typedef StringAlias = String;
typedef NullableStringAlias = String?;
typedef DurationAlias = Duration;
typedef IdentityAlias<T> = T;
typedef _PrivateStringAlias = String;

class _DurationAliasConverter implements JsonConverter<DurationAlias, int> {
  const _DurationAliasConverter();

  @override
  DurationAlias fromJson(int json) => Duration(milliseconds: json);

  @override
  int toJson(DurationAlias object) => object.inMilliseconds;
}

@ShouldGenerate(r'''
Issue1124RegressionTest _$Issue1124RegressionTestFromJson(
  Map<String, dynamic> json,
) => Issue1124RegressionTest(
  value: Issue1124Alias.fromJson(json['value'] as Map<String, dynamic>),
  nullableValue: json['nullableValue'] == null
      ? null
      : Issue1124Alias.fromJson(json['nullableValue'] as Map<String, dynamic>),
  nullableAliasValue: json['nullableAliasValue'] == null
      ? null
      : NullableIssue1124Alias.fromJson(
          json['nullableAliasValue'] as Map<String, dynamic>,
        ),
  genericList: json['genericList'] == null
      ? null
      : MyListAlias<Issue1124Alias>.fromJson(
          (json['genericList'] as List<dynamic>)
              .map((e) => Issue1124Alias.fromJson(e as Map<String, dynamic>))
              .toList(),
        ),
  stringWithDefault: json['stringWithDefault'] as StringAlias? ?? 'default',
  nullableString: json['nullableString'] as StringAlias?,
  nullableAliasString: json['nullableAliasString'] as NullableStringAlias,
  durationValue: _$JsonConverterFromJson<int, DurationAlias>(
    json['durationValue'],
    const _DurationAliasConverter().fromJson,
  ),
  identityValue: Issue1124Alias.fromJson(
    json['identityValue'] as Map<String, dynamic>,
  ),
  nullableIdentityString:
      json['nullableIdentityString'] as IdentityAlias<StringAlias?>,
  privateString: json['privateString'] as _PrivateStringAlias,
  aliasMap: Map<String, StringAlias>.from(json['aliasMap'] as Map),
);

Map<String, dynamic> _$Issue1124RegressionTestToJson(
  Issue1124RegressionTest instance,
) => <String, dynamic>{
  'value': instance.value,
  'nullableValue': instance.nullableValue,
  'nullableAliasValue': instance.nullableAliasValue,
  'genericList': instance.genericList,
  'stringWithDefault': instance.stringWithDefault,
  'nullableString': instance.nullableString,
  'nullableAliasString': instance.nullableAliasString,
  'durationValue': _$JsonConverterToJson<int, DurationAlias>(
    instance.durationValue,
    const _DurationAliasConverter().toJson,
  ),
  'identityValue': instance.identityValue,
  'nullableIdentityString': instance.nullableIdentityString,
  'privateString': instance.privateString,
  'aliasMap': instance.aliasMap,
};

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
''')
@JsonSerializable()
@_DurationAliasConverter()
class Issue1124RegressionTest {
  final Issue1124Alias value;
  final Issue1124Alias? nullableValue;
  final NullableIssue1124Alias nullableAliasValue;
  final MyListAlias<Issue1124Alias>? genericList;
  @JsonKey(defaultValue: 'default')
  final StringAlias stringWithDefault;
  final StringAlias? nullableString;
  final NullableStringAlias nullableAliasString;
  final DurationAlias? durationValue;
  final IdentityAlias<Issue1124Alias> identityValue;
  final IdentityAlias<StringAlias?> nullableIdentityString;
  // ignore: library_private_types_in_public_api
  final _PrivateStringAlias privateString;
  final Map<String, StringAlias> aliasMap;

  Issue1124RegressionTest({
    required this.value,
    this.nullableValue,
    this.nullableAliasValue,
    this.genericList,
    required this.stringWithDefault,
    this.nullableString,
    this.nullableAliasString,
    this.durationValue,
    required this.identityValue,
    this.nullableIdentityString,
    // ignore: library_private_types_in_public_api
    required this.privateString,
    required this.aliasMap,
  });
}

@ShouldGenerate(r'''
Issue1124PerFieldAndScopeTest<T> _$Issue1124PerFieldAndScopeTestFromJson<T>(
  Map<String, dynamic> json,
  T Function(Object? json) fromJsonT,
) => Issue1124PerFieldAndScopeTest<T>()
  ..inheritedInts = (json['inheritedInts'] as List<dynamic>?)
      ?.map((e) => (e as num).toInt())
      .toList()
  ..inheritedString =
      json['inheritedString'] as issue1124_prefix.ImportedStringAlias?
  ..genericNullable = _$nullableGenericFromJson(
    json['genericNullable'],
    fromJsonT,
  )
  ..genericNullableList = (json['genericNullableList'] as List<dynamic>)
      .map((e) => _$nullableGenericFromJson(e, fromJsonT))
      .toList()
  ..prefixedInts = (json['prefixedInts'] as List<dynamic>?)
      ?.map((e) => (e as num).toInt())
      .toList()
  ..prefixedIntsMap = (json['prefixedIntsMap'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(
      k,
      (e as List<dynamic>).map((e) => (e as num).toInt()).toList(),
    ),
  )
  ..prefixedStringMap = Map<String, issue1124_prefix.ImportedStringAlias>.from(
    json['prefixedStringMap'] as Map,
  )
  ..localAlias = json['localAlias'] as StringAlias?;

// ignore: unused_element
abstract class _$Issue1124PerFieldAndScopeTestPerFieldToJson {
  // ignore: unused_element
  static Object? inheritedInts<T>(
    issue1124_prefix.Ints? instance,
    Object? Function(T value) toJsonT,
  ) => instance;

  // ignore: unused_element
  static Object? inheritedString<T>(
    issue1124_prefix.ImportedStringAlias? instance,
    Object? Function(T value) toJsonT,
  ) => instance;

  // ignore: unused_element
  static Object? genericNullable<T>(
    T? instance,
    Object? Function(T value) toJsonT,
  ) => _$nullableGenericToJson(instance, toJsonT);

  // ignore: unused_element
  static Object? genericNullableList<T>(
    List<T?> instance,
    Object? Function(T value) toJsonT,
  ) => instance.map((e) => _$nullableGenericToJson(e, toJsonT)).toList();

  // ignore: unused_element
  static Object? prefixedInts<T>(
    issue1124_prefix.Ints? instance,
    Object? Function(T value) toJsonT,
  ) => instance;

  // ignore: unused_element
  static Object? prefixedIntsMap<T>(
    Map<String, issue1124_prefix.Ints>? instance,
    Object? Function(T value) toJsonT,
  ) => instance;

  // ignore: unused_element
  static Object? prefixedStringMap<T>(
    Map<String, issue1124_prefix.ImportedStringAlias> instance,
    Object? Function(T value) toJsonT,
  ) => instance;

  // ignore: unused_element
  static Object? localAlias<T>(
    StringAlias? instance,
    Object? Function(T value) toJsonT,
  ) => instance;
}

Map<String, dynamic> _$Issue1124PerFieldAndScopeTestToJson<T>(
  Issue1124PerFieldAndScopeTest<T> instance,
  Object? Function(T value) toJsonT,
) => <String, dynamic>{
  'inheritedInts': instance.inheritedInts,
  'inheritedString': instance.inheritedString,
  'genericNullable': _$nullableGenericToJson(instance.genericNullable, toJsonT),
  'genericNullableList': instance.genericNullableList
      .map((e) => _$nullableGenericToJson(e, toJsonT))
      .toList(),
  'prefixedInts': instance.prefixedInts,
  'prefixedIntsMap': instance.prefixedIntsMap,
  'prefixedStringMap': instance.prefixedStringMap,
  'localAlias': instance.localAlias,
};

T? _$nullableGenericFromJson<T>(
  Object? input,
  T Function(Object? json) fromJson,
) => input == null ? null : fromJson(input);

Object? _$nullableGenericToJson<T>(
  T? input,
  Object? Function(T value) toJson,
) => input == null ? null : toJson(input);
''')
@JsonSerializable(createPerFieldToJson: true, genericArgumentFactories: true)
class Issue1124PerFieldAndScopeTest<T> extends Issue1124Base {
  T? genericNullable;
  List<T?> genericNullableList = [];
  issue1124_prefix.Ints? prefixedInts;
  Map<String, issue1124_prefix.Ints>? prefixedIntsMap;
  Map<String, issue1124_prefix.ImportedStringAlias> prefixedStringMap = {};
  StringAlias? localAlias;
}

@ShouldGenerate(r'''
PrefixedImportsTest _$PrefixedImportsTestFromJson(
  Map<String, dynamic> json,
) => PrefixedImportsTest(
  nested: issue19_prefix.PrefixedNested.fromJson(
    json['nested'] as Map<String, dynamic>,
  ),
  kind:
      $enumDecodeNullable(
        _$PrefixedEnumEnumMap,
        json['kind'],
        unknownValue: issue19_prefix.PrefixedEnum.b,
      ) ??
      issue19_prefix.PrefixedEnum.a,
  directAliasedKind: $enumDecode(
    _$PrefixedEnumEnumMap,
    json['directAliasedKind'],
  ),
  nullableKind:
      $enumDecodeNullable(
        _$PrefixedNullableEnumEnumMap,
        json['nullableKind'],
      ) ??
      issue19_prefix.PrefixedNullableEnum.none,
  aliasedKind:
      $enumDecodeNullable(_$PrefixedEnumAliasEnumMap, json['aliasedKind']) ??
      issue19_prefix.PrefixedEnumAlias.none,
  aliasedKind2:
      $enumDecodeNullable(_$PrefixedEnumAlias2EnumMap, json['aliasedKind2']) ??
      issue19_prefix.PrefixedEnumAlias2.none,
  identityKind: $enumDecode(_$PrefixedEnumEnumMap, json['identityKind']),
  genericKind:
      $enumDecodeNullable(_$PrefixedGenericEnumEnumMap, json['genericKind']) ??
      issue19_prefix.PrefixedGenericEnum.privateVal,
  duration: const issue19_prefix.PrefixedDurationConverter().fromJson(
    (json['duration'] as num).toInt(),
  ),
)..hiddenAliasField = json['hiddenAliasField'] as String?;

Map<String, dynamic> _$PrefixedImportsTestToJson(
  PrefixedImportsTest instance,
) => <String, dynamic>{
  'hiddenAliasField': instance.hiddenAliasField,
  'nested': instance.nested,
  'kind': _$PrefixedEnumEnumMap[instance.kind],
  'directAliasedKind': _$PrefixedEnumEnumMap[instance.directAliasedKind],
  'nullableKind': _$PrefixedNullableEnumEnumMap[instance.nullableKind],
  'aliasedKind': _$PrefixedEnumAliasEnumMap[instance.aliasedKind],
  'aliasedKind2': _$PrefixedEnumAlias2EnumMap[instance.aliasedKind2],
  'identityKind': _$PrefixedEnumEnumMap[instance.identityKind],
  'genericKind': _$PrefixedGenericEnumEnumMap[instance.genericKind],
  'duration': const issue19_prefix.PrefixedDurationConverter().toJson(
    instance.duration,
  ),
};

const _$PrefixedEnumEnumMap = {
  issue19_prefix.PrefixedEnum.a: 'a',
  issue19_prefix.PrefixedEnum.b: 'b',
};

const _$PrefixedNullableEnumEnumMap = {
  issue19_prefix.PrefixedNullableEnum.none: null,
  issue19_prefix.PrefixedNullableEnum.some: 'some',
};

const _$PrefixedEnumAliasEnumMap = {
  issue19_prefix.PrefixedEnumAlias.none: null,
  issue19_prefix.PrefixedEnumAlias.some: 'some',
};

const _$PrefixedEnumAlias2EnumMap = {
  issue19_prefix.PrefixedEnumAlias2.none: null,
  issue19_prefix.PrefixedEnumAlias2.some: 'some',
};

const _$PrefixedGenericEnumEnumMap = {
  issue19_prefix.PrefixedGenericEnum.intVal: 'intVal',
  issue19_prefix.PrefixedGenericEnum.privateVal: 'privateVal',
};
''')
@JsonSerializable()
@issue19_prefix.PrefixedDurationConverter()
class PrefixedImportsTest extends issue19_prefix.UnimportedAliasBase {
  final issue19_prefix.PrefixedNested nested;
  @JsonKey(
    defaultValue: issue19_prefix.PrefixedEnum.a,
    unknownEnumValue: issue19_prefix.PrefixedEnum.b,
  )
  final issue19_prefix.PrefixedEnum kind;
  final issue19_prefix.PrefixedEnumDirectAlias directAliasedKind;
  final issue19_prefix.PrefixedNullableEnum nullableKind;
  final issue19_prefix.PrefixedEnumAlias aliasedKind;
  final issue19_prefix.PrefixedEnumAlias2 aliasedKind2;
  final IdentityAlias<issue19_prefix.PrefixedEnum> identityKind;
  @JsonKey(defaultValue: issue19_prefix.PrefixedGenericEnum.privateVal)
  final issue19_prefix.PrefixedGenericEnum<Object> genericKind;
  final Duration duration;

  PrefixedImportsTest({
    required this.nested,
    required this.kind,
    required this.directAliasedKind,
    required this.nullableKind,
    required this.aliasedKind,
    required this.aliasedKind2,
    required this.identityKind,
    required this.genericKind,
    required this.duration,
  });
}

@ShouldThrow(
  'Cannot refer to `UnimportedNested` from '
  '`package:__test__/issue_19_prefixed_types.dart` in '
  '`package:__test__/_json_serializable_test_input.dart`. '
  'Add an import for `UnimportedNested`.',
)
@JsonSerializable()
class UnresolvableInheritedTypeTest
    extends issue19_prefix.UnimportedNestedBase {}

@ShouldThrow(
  'Cannot refer to `_PrivateNested` from '
  '`package:__test__/issue_19_prefixed_types.dart` in '
  '`package:__test__/_json_serializable_test_input.dart`. '
  '`_PrivateNested` is private to its declaring library.',
)
@JsonSerializable()
class UnresolvablePrivateInheritedTypeTest
    extends issue19_prefix.PrivateNestedBase {}

@ShouldThrow(
  'Could not generate `fromJson` code for `hiddenUnsupportedList` because of '
  'type `UnimportedUnsupported`.',
  element: 'hiddenUnsupportedList',
)
@JsonSerializable()
class UnresolvableDiagnosticTypeTest
    extends issue19_prefix.UnimportedUnsupportedListBase {}

@ShouldGenerate(r'''
TearOffFromJsonClass _$TearOffFromJsonClassFromJson(
  Map<String, dynamic> json,
) => TearOffFromJsonClass(
  TearOffValueClass(json['value'] as String),
  TearOffValueClass.fromJson(json['factoryValue'] as String),
);
''')
@JsonSerializable(createToJson: false)
class TearOffFromJsonClass {
  TearOffFromJsonClass(this.value, this.factoryValue);

  @JsonKey(fromJson: TearOffValueClass.new)
  final TearOffValueClass value;
  @JsonKey(fromJson: TearOffValueClass.fromJson)
  final TearOffValueClass factoryValue;
}

class TearOffValueClass {
  const TearOffValueClass(this.value);

  factory TearOffValueClass.fromJson(String value) => TearOffValueClass(value);

  final String value;
}

@ShouldGenerate(r'''
const _$JsonSchemaTestClassJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'name': {'type': 'string'},
    'age': {'type': 'integer'},
  },
  'required': ['name', 'age'],
};
''', contains: true)
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaTestClass {
  final String name;
  final int age;

  JsonSchemaTestClass(this.name, this.age);
}

@ShouldGenerate(r'''
DateTimeUtcTestClass _$DateTimeUtcTestClassFromJson(
  Map<String, dynamic> json,
) => DateTimeUtcTestClass(DateTime.parse(json['date'] as String));

Map<String, dynamic> _$DateTimeUtcTestClassToJson(
  DateTimeUtcTestClass instance,
) => <String, dynamic>{'date': instance.date.toUtc().toIso8601String()};
''')
@JsonSerializable(dateTimeUtc: true)
class DateTimeUtcTestClass {
  final DateTime date;

  DateTimeUtcTestClass(this.date);
}

@ShouldThrow(
  'Could not generate `fromJson` code for `record` because of type '
  '`void Function()`.',
)
@JsonSerializable()
class RecordWithFunction {
  final (int, void Function()) record;

  RecordWithFunction(this.record);
}

@ShouldThrow(
  'Could not generate `fromJson` code for `record` because of type '
  '`void Function()`.',
)
@JsonSerializable()
class RecordWithNamedFunction {
  final ({int a, void Function() b}) record;

  RecordWithNamedFunction(this.record);
}

@ShouldThrow(
  'Could not generate `fromJson` code for `record` because of type '
  '`void Function()`.',
)
@JsonSerializable()
class RecordWithSinglePositionalFunction {
  final (void Function(),) record;

  RecordWithSinglePositionalFunction(this.record);
}

class RecordConverter1 extends JsonConverter<(int, int), Map<String, dynamic>> {
  const RecordConverter1();
  @override
  (int, int) fromJson(Map<String, dynamic> json) => (0, 0);
  @override
  Map<String, dynamic> toJson((int, int) object) => {};
}

class RecordConverter2 extends JsonConverter<(int, int), Map<String, dynamic>> {
  const RecordConverter2();
  @override
  (int, int) fromJson(Map<String, dynamic> json) => (0, 0);
  @override
  Map<String, dynamic> toJson((int, int) object) => {};
}

@ShouldThrow('Found more than one matching converter for `(int, int)`.')
@JsonSerializable()
@RecordConverter1()
@RecordConverter2()
class RecordDoubleConverter {
  late (int, int) record;
}

class SingleRecordConverter1
    extends JsonConverter<(int,), Map<String, dynamic>> {
  const SingleRecordConverter1();
  @override
  (int,) fromJson(Map<String, dynamic> json) => (0,);
  @override
  Map<String, dynamic> toJson((int,) object) => {};
}

class SingleRecordConverter2
    extends JsonConverter<(int,), Map<String, dynamic>> {
  const SingleRecordConverter2();
  @override
  (int,) fromJson(Map<String, dynamic> json) => (0,);
  @override
  Map<String, dynamic> toJson((int,) object) => {};
}

@ShouldThrow('Found more than one matching converter for `(int,)`.')
@JsonSerializable()
@SingleRecordConverter1()
@SingleRecordConverter2()
class RecordSingleDoubleConverter {
  late (int,) record;
}

class NullableRecordConverter1
    extends JsonConverter<(int, int)?, Map<String, dynamic>> {
  const NullableRecordConverter1();
  @override
  (int, int)? fromJson(Map<String, dynamic> json) => null;
  @override
  Map<String, dynamic> toJson((int, int)? object) => {};
}

class NullableRecordConverter2
    extends JsonConverter<(int, int)?, Map<String, dynamic>> {
  const NullableRecordConverter2();
  @override
  (int, int)? fromJson(Map<String, dynamic> json) => null;
  @override
  Map<String, dynamic> toJson((int, int)? object) => {};
}

@ShouldThrow('Found more than one matching converter for `(int, int)?`.')
@JsonSerializable()
@NullableRecordConverter1()
@NullableRecordConverter2()
class RecordNullableDoubleConverter {
  late (int, int)? record;
}

class NamedRecordConverter1
    extends JsonConverter<({int a, int b}), Map<String, dynamic>> {
  const NamedRecordConverter1();
  @override
  ({int a, int b}) fromJson(Map<String, dynamic> json) => (a: 0, b: 0);
  @override
  Map<String, dynamic> toJson(({int a, int b}) object) => {};
}

class NamedRecordConverter2
    extends JsonConverter<({int a, int b}), Map<String, dynamic>> {
  const NamedRecordConverter2();
  @override
  ({int a, int b}) fromJson(Map<String, dynamic> json) => (a: 0, b: 0);
  @override
  Map<String, dynamic> toJson(({int a, int b}) object) => {};
}

@ShouldThrow('Found more than one matching converter for `({int a, int b})`.')
@JsonSerializable()
@NamedRecordConverter1()
@NamedRecordConverter2()
class RecordNamedDoubleConverter {
  late ({int a, int b}) record;
}

@ShouldThrow('''
Could not generate `fromJson` code for `field` because of type `void Function()`.''')
@JsonSerializable(createToJson: false)
class UnsupportedNestedFunctionType {
  late List<void Function()> field;
}

@ShouldThrow('''
Could not generate `fromJson` code for `map` because of type `(int, int)`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable(createToJson: false)
class UnsupportedMapKeyRecord {
  late Map<(int, int), String> map;
}
