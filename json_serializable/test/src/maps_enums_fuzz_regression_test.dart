// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:json_serializable/src/json_enum_generator.dart';
import 'package:json_serializable/src/json_serializable_generator.dart';
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

const _sharedImports = [
  "import 'dart:convert';",
  "import 'package:json_annotation/json_annotation.dart';",
];

const _sharedPreamble = '''
enum FuzzStatus {
  active,
  paused,
  @JsonValue('custom_done')
  done,
}

enum FuzzNullValEnum {
  normal,
  @JsonValue(null)
  nullEncoded,
}

enum EnumIntVal {
  @JsonValue(10)
  a,
  @JsonValue(20)
  b,
}

@JsonEnum(valueField: 'getterV')
enum EnumGetterVal {
  a,
  b;

  int get getterV => index + 100;
}

@JsonEnum(valueField: 'name', fieldRename: FieldRename.kebab)
enum Audit38dEnum { firstVal, secondVal }

class EpochDateTimeConverter implements JsonConverter<DateTime, String> {
  const EpochDateTimeConverter();

  @override
  DateTime fromJson(String json) =>
      DateTime.fromMillisecondsSinceEpoch(int.parse(json), isUtc: true);

  @override
  String toJson(DateTime object) => object.millisecondsSinceEpoch.toString();
}

class EpochIntConverter implements JsonConverter<DateTime, int> {
  const EpochIntConverter();

  @override
  DateTime fromJson(int json) =>
      DateTime.fromMillisecondsSinceEpoch(json, isUtc: true);

  @override
  int toJson(DateTime object) => object.millisecondsSinceEpoch;
}

class BoolAsIntConverter implements JsonConverter<bool, int> {
  const BoolAsIntConverter();

  @override
  bool fromJson(int json) => json == 1;

  @override
  int toJson(bool object) => object ? 1 : 0;
}

class IntAsStringConverter implements JsonConverter<int, String> {
  const IntAsStringConverter();

  @override
  int fromJson(String json) => int.parse(json);

  @override
  String toJson(int object) => object.toString();
}

class UpperCaseConverter implements JsonConverter<String, String> {
  const UpperCaseConverter();

  @override
  String fromJson(String json) => json.toUpperCase();

  @override
  String toJson(String object) => object.toUpperCase();
}

class TagConverter implements JsonConverter<Object?, Object?> {
  const TagConverter();

  @override
  Object? fromJson(Object? json) => 'dec:\$json';

  @override
  Object? toJson(Object? object) => 'enc:\$object';
}
''';

void main() {
  test('maps and enums fuzz regressions', () async {
    const cases = <CodegenCase>[
      CodegenCase(
        id: 'bug_map_datetime_key_ignores_utc',
        elementName: 'FuzzMapDateTimeUtc',
        declarations: r'''
@JsonSerializable(dateTimeUtc: true)
class FuzzMapDateTimeUtc {
  final Map<DateTime, int> events;

  FuzzMapDateTimeUtc({required this.events});

  factory FuzzMapDateTimeUtc.fromJson(Map<String, dynamic> json) =>
      _$FuzzMapDateTimeUtcFromJson(json);

  Map<String, dynamic> toJson() => _$FuzzMapDateTimeUtcToJson(this);
}
''',
        runtimeCheck: r'''
final localDt = DateTime(2025, 6, 15, 12, 30);
final instance = FuzzMapDateTimeUtc(events: {localDt: 1});
final json = instance.toJson();
final eventsMap = json['events'] as Map<String, dynamic>;
for (final key in eventsMap.keys) {
  if (!key.endsWith('Z')) {
    throw StateError(
      'Expected Map<DateTime, int> key to be UTC with dateTimeUtc: true, '
      'got $key',
    );
  }
}
final roundTripped = FuzzMapDateTimeUtc.fromJson(
  jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
);
if (roundTripped.events[localDt.toUtc()] != 1) {
  throw StateError('Expected round-tripped value 1');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_11b_map_key_custom_converter',
        elementName: 'MapWithCustomDateTimeKey',
        declarations: r'''
@JsonSerializable()
@EpochDateTimeConverter()
class MapWithCustomDateTimeKey {
  final Map<DateTime, int> items;

  MapWithCustomDateTimeKey(this.items);

  factory MapWithCustomDateTimeKey.fromJson(Map<String, dynamic> json) =>
      _$MapWithCustomDateTimeKeyFromJson(json);

  Map<String, dynamic> toJson() => _$MapWithCustomDateTimeKeyToJson(this);
}
''',
        runtimeCheck: r'''
final dt = DateTime.utc(2025, 1, 1);
final inst = MapWithCustomDateTimeKey({dt: 42});
final json = inst.toJson();
final mapJson = json['items'] as Map<String, dynamic>;
final expectedKey = dt.millisecondsSinceEpoch.toString();
if (!mapJson.containsKey(expectedKey)) {
  throw StateError(
    'Expected custom converter key $expectedKey, got ${mapJson.keys}',
  );
}
final decoded = MapWithCustomDateTimeKey.fromJson(
  jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
);
if (decoded.items[dt] != 42) {
  throw StateError('Round-trip mismatch: ${decoded.items}');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_12_int_enum_map_key_round_trip',
        elementName: 'EnumIntMapKey',
        declarations: r'''
@JsonSerializable()
class EnumIntMapKey {
  final Map<EnumIntVal, String> a;

  EnumIntMapKey(this.a);

  factory EnumIntMapKey.fromJson(Map<String, dynamic> json) =>
      _$EnumIntMapKeyFromJson(json);

  Map<String, dynamic> toJson() => _$EnumIntMapKeyToJson(this);
}
''',
        runtimeCheck: r'''
final inst = EnumIntMapKey({EnumIntVal.a: 'hello', EnumIntVal.b: 'world'});
final json = inst.toJson();
final directDecoded = EnumIntMapKey.fromJson(json);
if (directDecoded.a[EnumIntVal.a] != 'hello' ||
    directDecoded.a[EnumIntVal.b] != 'world') {
  throw StateError('Direct round-trip mismatch: ${directDecoded.a}');
}
final jsonDecoded = EnumIntMapKey.fromJson(
  jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
);
if (jsonDecoded.a[EnumIntVal.a] != 'hello' ||
    jsonDecoded.a[EnumIntVal.b] != 'world') {
  throw StateError('JSON round-trip mismatch: ${jsonDecoded.a}');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_13a_object_key_map_any_map_false',
        elementName: 'ObjectKeyMapFalse',
        declarations: r'''
@JsonSerializable(anyMap: false)
class ObjectKeyMapFalse {
  final Map<Object, double> a;

  ObjectKeyMapFalse(this.a);

  factory ObjectKeyMapFalse.fromJson(Map<String, dynamic> json) =>
      _$ObjectKeyMapFalseFromJson(json);

  Map<String, dynamic> toJson() => _$ObjectKeyMapFalseToJson(this);
}
''',
        runtimeCheck: r'''
final inst = ObjectKeyMapFalse({'k': 1.5});
final decoded = ObjectKeyMapFalse.fromJson(inst.toJson());
if (decoded.a['k'] != 1.5) {
  throw StateError('Direct round-trip mismatch: ${decoded.a}');
}
final jsonDecoded = ObjectKeyMapFalse.fromJson(
  jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>,
);
if (jsonDecoded.a['k'] != 1.5) {
  throw StateError('JSON round-trip mismatch: ${jsonDecoded.a}');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_13b_object_key_map_any_map_true',
        elementName: 'ObjectKeyMapTrue',
        declarations: r'''
@JsonSerializable(anyMap: true)
class ObjectKeyMapTrue {
  final Map<Object, int> a;

  ObjectKeyMapTrue(this.a);

  factory ObjectKeyMapTrue.fromJson(Map json) => _$ObjectKeyMapTrueFromJson(json);

  Map<String, dynamic> toJson() => _$ObjectKeyMapTrueToJson(this);
}
''',
        runtimeCheck: r'''
final inst = ObjectKeyMapTrue({1: 42});
final decoded = ObjectKeyMapTrue.fromJson(inst.toJson());
if (decoded.a[1] != 42) {
  throw StateError('Expected 42 for key 1, got ${decoded.a}');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_11c_map_key_non_string_converter_ignored_for_key',
        elementName: 'MapWithIntDateTimeConverter',
        declarations: r'''
@JsonSerializable()
@EpochIntConverter()
class MapWithIntDateTimeConverter {
  final Map<DateTime, DateTime> items;

  MapWithIntDateTimeConverter(this.items);

  factory MapWithIntDateTimeConverter.fromJson(Map<String, dynamic> json) =>
      _$MapWithIntDateTimeConverterFromJson(json);

  Map<String, dynamic> toJson() => _$MapWithIntDateTimeConverterToJson(this);
}
''',
        runtimeCheck: r'''
final k = DateTime.utc(2025, 1, 1);
final v = DateTime.utc(2025, 6, 1);
final inst = MapWithIntDateTimeConverter({k: v});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>;
final decoded = MapWithIntDateTimeConverter.fromJson(json);
if (decoded.items[k] != v) {
  throw StateError('Expected ${ {k: v} }, got ${decoded.items}');
}
''',
      ),
      CodegenCase(
        id: 'bug_enum_with_null_json_value_and_default_round_trip',
        elementName: 'FuzzNullJsonValueWithDefaultHolder',
        declarations: r'''
@JsonSerializable()
class FuzzNullJsonValueWithDefaultHolder {
  final FuzzNullValEnum status;

  FuzzNullJsonValueWithDefaultHolder({
    this.status = FuzzNullValEnum.normal,
  });

  factory FuzzNullJsonValueWithDefaultHolder.fromJson(
    Map<String, dynamic> json,
  ) => _$FuzzNullJsonValueWithDefaultHolderFromJson(json);

  Map<String, dynamic> toJson() =>
      _$FuzzNullJsonValueWithDefaultHolderToJson(this);
}
''',
        runtimeCheck: r'''
final nullInst = FuzzNullJsonValueWithDefaultHolder(
  status: FuzzNullValEnum.nullEncoded,
);
final encodedNull =
    jsonDecode(jsonEncode(nullInst.toJson())) as Map<String, dynamic>;
final decodedNull = FuzzNullJsonValueWithDefaultHolder.fromJson(encodedNull);
if (decodedNull.status != FuzzNullValEnum.nullEncoded) {
  throw StateError('Expected nullEncoded on explicit null, got ${decodedNull.status}');
}
final fromEmpty =
    FuzzNullJsonValueWithDefaultHolder.fromJson(<String, dynamic>{});
if (fromEmpty.status != FuzzNullValEnum.normal) {
  throw StateError('Expected default normal on missing key, got ${fromEmpty.status}');
}
''',
      ),
      CodegenCase(
        id: 'bug_enum_with_null_json_value_round_trip',
        elementName: 'FuzzNullJsonValueEnumHolder',
        declarations: r'''
@JsonSerializable()
class FuzzNullJsonValueEnumHolder {
  final FuzzNullValEnum status;

  FuzzNullJsonValueEnumHolder({required this.status});

  factory FuzzNullJsonValueEnumHolder.fromJson(Map<String, dynamic> json) =>
      _$FuzzNullJsonValueEnumHolderFromJson(json);

  Map<String, dynamic> toJson() => _$FuzzNullJsonValueEnumHolderToJson(this);
}
''',
        runtimeCheck: r'''
final instance = FuzzNullJsonValueEnumHolder(
  status: FuzzNullValEnum.nullEncoded,
);
final json = jsonDecode(jsonEncode(instance.toJson())) as Map<String, dynamic>;
if (!json.containsKey('status') || json['status'] != null) {
  throw StateError('Expected status: null in json, got $json');
}
final decoded = FuzzNullJsonValueEnumHolder.fromJson(json);
if (decoded.status != FuzzNullValEnum.nullEncoded) {
  throw StateError('Expected nullEncoded, got ${decoded.status}');
}
final normalInstance = FuzzNullJsonValueEnumHolder(
  status: FuzzNullValEnum.normal,
);
final normalDecoded = FuzzNullJsonValueEnumHolder.fromJson(
  jsonDecode(jsonEncode(normalInstance.toJson())) as Map<String, dynamic>,
);
if (normalDecoded.status != FuzzNullValEnum.normal) {
  throw StateError('Expected normal, got ${normalDecoded.status}');
}
''',
      ),
      CodegenCase(
        id: 'issue1606_09_enum_getter_value_field',
        elementName: 'EnumGetterValModel',
        declarations: r'''
@JsonSerializable()
class EnumGetterValModel {
  final EnumGetterVal a;

  EnumGetterValModel(this.a);
}
''',
        expectedError:
            '`JsonEnum.valueField` was set to "getterV", but that is not a '
            'valid, instance field on `EnumGetterVal`.',
      ),
      CodegenCase(
        id: 'audit_38d_json_enum_value_field_name_in_class',
        elementName: 'Audit38d',
        declarations: r'''
@JsonSerializable()
class Audit38d {
  final Audit38dEnum a;

  Audit38d(this.a);

  factory Audit38d.fromJson(Map<String, dynamic> json) =>
      _$Audit38dFromJson(json);

  Map<String, dynamic> toJson() => _$Audit38dToJson(this);
}
''',
        runtimeCheck: r'''
final inst = Audit38d(Audit38dEnum.firstVal);
final json = inst.toJson();
if (json['a'] != 'firstVal') {
  throw StateError('Expected firstVal, got ${json['a']}');
}
final decoded = Audit38d.fromJson(json);
if (decoded.a != Audit38dEnum.firstVal) {
  throw StateError('Expected Audit38dEnum.firstVal, got ${decoded.a}');
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_field_level_round_trip',
        elementName: 'MapValueConverterField',
        declarations: r'''
@JsonSerializable()
class MapValueConverterField {
  @BoolAsIntConverter()
  final Map<String, bool> flags;
  @IntAsStringConverter()
  final Map<String, int> counts;

  MapValueConverterField(this.flags, this.counts);

  factory MapValueConverterField.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterFieldFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterFieldToJson(this);
}
''',
        runtimeCheck: r'''
final inst = MapValueConverterField({'a': true, 'b': false}, {'c': 3});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>;
if (jsonEncode(json) !=
    '{"flags":{"a":1,"b":0},"counts":{"c":"3"}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(json)}');
}
final decoded = MapValueConverterField.fromJson(json);
if (decoded.flags['a'] != true ||
    decoded.flags['b'] != false ||
    decoded.counts['c'] != 3) {
  throw StateError(
    'Round-trip mismatch: ${decoded.flags} ${decoded.counts}',
  );
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_class_level_round_trip',
        elementName: 'MapValueConverterClass',
        declarations: r'''
@JsonSerializable(converters: [BoolAsIntConverter()])
class MapValueConverterClass {
  final Map<String, bool> flags;

  MapValueConverterClass(this.flags);

  factory MapValueConverterClass.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterClassFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterClassToJson(this);
}
''',
        runtimeCheck: r'''
final inst = MapValueConverterClass({'a': true, 'b': false});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>;
if (jsonEncode(json) != '{"flags":{"a":1,"b":0}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(json)}');
}
final decoded = MapValueConverterClass.fromJson(json);
if (decoded.flags['a'] != true || decoded.flags['b'] != false) {
  throw StateError('Round-trip mismatch: ${decoded.flags}');
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_any_map_round_trip',
        elementName: 'MapValueConverterAnyMap',
        declarations: r'''
@JsonSerializable(anyMap: true)
class MapValueConverterAnyMap {
  @BoolAsIntConverter()
  final Map<String, bool> flags;

  MapValueConverterAnyMap(this.flags);

  factory MapValueConverterAnyMap.fromJson(Map json) =>
      _$MapValueConverterAnyMapFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterAnyMapToJson(this);
}
''',
        runtimeCheck: r'''
final inst = MapValueConverterAnyMap({'a': true, 'b': false});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map;
final decoded = MapValueConverterAnyMap.fromJson(json);
if (decoded.flags['a'] != true || decoded.flags['b'] != false) {
  throw StateError('Round-trip mismatch: ${decoded.flags}');
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_nullable_value_round_trip',
        elementName: 'MapValueConverterNullableValue',
        declarations: r'''
@JsonSerializable()
class MapValueConverterNullableValue {
  @BoolAsIntConverter()
  final Map<String, bool?> flags;

  MapValueConverterNullableValue(this.flags);

  factory MapValueConverterNullableValue.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterNullableValueFromJson(json);

  Map<String, dynamic> toJson() =>
      _$MapValueConverterNullableValueToJson(this);
}
''',
        runtimeCheck: r'''
final inst = MapValueConverterNullableValue({'a': true, 'b': null});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>;
if (jsonEncode(json) != '{"flags":{"a":1,"b":null}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(json)}');
}
final decoded = MapValueConverterNullableValue.fromJson(json);
if (decoded.flags['a'] != true ||
    !decoded.flags.containsKey('b') ||
    decoded.flags['b'] != null) {
  throw StateError('Round-trip mismatch: ${decoded.flags}');
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_nested_map_round_trip',
        elementName: 'MapValueConverterNested',
        declarations: r'''
@JsonSerializable()
class MapValueConverterNested {
  @BoolAsIntConverter()
  final Map<String, Map<String, bool>> flags;

  MapValueConverterNested(this.flags);

  factory MapValueConverterNested.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterNestedFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterNestedToJson(this);
}
''',
        runtimeCheck: r'''
final inst = MapValueConverterNested({
  'x': {'a': true, 'b': false},
});
final json = jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>;
if (jsonEncode(json) != '{"flags":{"x":{"a":1,"b":0}}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(json)}');
}
final decoded = MapValueConverterNested.fromJson(json);
if (decoded.flags['x']?['a'] != true || decoded.flags['x']?['b'] != false) {
  throw StateError('Round-trip mismatch: ${decoded.flags}');
}
''',
      ),
      CodegenCase(
        id: 'bug_map_value_converter_same_json_type_applied_on_decode',
        elementName: 'MapValueConverterSameType',
        declarations: r'''
@JsonSerializable()
class MapValueConverterSameType {
  @UpperCaseConverter()
  final Map<String, String> names;

  MapValueConverterSameType(this.names);

  factory MapValueConverterSameType.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterSameTypeFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterSameTypeToJson(this);
}
''',
        runtimeCheck: r'''
final encoded = MapValueConverterSameType({'a': 'x'}).toJson();
if (jsonEncode(encoded) != '{"names":{"A":"X"}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(encoded)}');
}
final decoded = MapValueConverterSameType.fromJson(
  jsonDecode('{"names":{"a":"x"}}') as Map<String, dynamic>,
);
if (decoded.names['A'] != 'X' || decoded.names.length != 1) {
  throw StateError('Converter not applied on decode: ${decoded.names}');
}
''',
      ),
      CodegenCase(
        id: 'map_value_converter_dynamic_value',
        elementName: 'MapValueConverterDynamic',
        declarations: r'''
@JsonSerializable()
class MapValueConverterDynamic {
  @TagConverter()
  final Map<String, dynamic> m;

  MapValueConverterDynamic(this.m);

  factory MapValueConverterDynamic.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterDynamicFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterDynamicToJson(this);
}
''',
        runtimeCheck: r'''
final decoded = MapValueConverterDynamic.fromJson(
  jsonDecode('{"m":{"a":1}}') as Map<String, dynamic>,
);
// A `JsonConverter<Object?, Object?>` never applies to `dynamic` values, in
// either direction, so the map is passed through as is.
if (decoded.m['a'] != 1 ||
    jsonEncode(decoded.toJson()) != '{"m":{"a":1}}') {
  throw StateError('Expected pass through of dynamic values: ${decoded.m}');
}
''',
      ),
      CodegenCase(
        id: 'map_value_converter_object_nullable_value',
        elementName: 'MapValueConverterObjectNullable',
        declarations: r'''
@JsonSerializable()
class MapValueConverterObjectNullable {
  @TagConverter()
  final Map<String, Object?> m;

  MapValueConverterObjectNullable(this.m);

  factory MapValueConverterObjectNullable.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterObjectNullableFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterObjectNullableToJson(this);
}
''',
        runtimeCheck: r'''
final decoded = MapValueConverterObjectNullable.fromJson(
  jsonDecode('{"m":{"a":1}}') as Map<String, dynamic>,
);
if (decoded.m['a'] != 'dec:1') {
  throw StateError('Converter not applied on decode: ${decoded.m}');
}
''',
      ),
      CodegenCase(
        id: 'map_value_converter_dynamic_value_nullable_map',
        elementName: 'MapValueConverterDynamicNullableMap',
        declarations: r'''
@JsonSerializable()
class MapValueConverterDynamicNullableMap {
  @TagConverter()
  final Map<String, dynamic>? m;

  MapValueConverterDynamicNullableMap(this.m);

  factory MapValueConverterDynamicNullableMap.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterDynamicNullableMapFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterDynamicNullableMapToJson(this);
}
''',
        runtimeCheck: r'''
final decoded = MapValueConverterDynamicNullableMap.fromJson(
  jsonDecode('{"m":{"a":1}}') as Map<String, dynamic>,
);
// A `JsonConverter<Object?, Object?>` never applies to `dynamic` values, in
// either direction, so the map is passed through as is.
if (decoded.m!['a'] != 1 ||
    jsonEncode(decoded.toJson()) != '{"m":{"a":1}}') {
  throw StateError('Expected pass through of dynamic values: ${decoded.m}');
}
''',
      ),
      CodegenCase(
        id: 'map_value_converter_object_nullable_value_nullable_map',
        elementName: 'MapValueConverterObjectNullableNullableMap',
        declarations: r'''
@JsonSerializable()
class MapValueConverterObjectNullableNullableMap {
  @TagConverter()
  final Map<String, Object?>? m;

  MapValueConverterObjectNullableNullableMap(this.m);

  factory MapValueConverterObjectNullableNullableMap.fromJson(Map<String, dynamic> json) =>
      _$MapValueConverterObjectNullableNullableMapFromJson(json);

  Map<String, dynamic> toJson() => _$MapValueConverterObjectNullableNullableMapToJson(this);
}
''',
        runtimeCheck: r'''
final decoded = MapValueConverterObjectNullableNullableMap.fromJson(
  jsonDecode('{"m":{"a":1}}') as Map<String, dynamic>,
);
if (decoded.m!['a'] != 'dec:1') {
  throw StateError('Converter not applied on decode: ${decoded.m}');
}
''',
      ),
      CodegenCase(
        id: 'map_key_converter_applied_on_decode_with_simple_value',
        elementName: 'MapKeyConverterSimpleValue',
        declarations: r'''
@JsonSerializable()
class MapKeyConverterSimpleValue {
  @UpperCaseConverter()
  final Map<String, int> counts;

  MapKeyConverterSimpleValue(this.counts);

  factory MapKeyConverterSimpleValue.fromJson(Map<String, dynamic> json) =>
      _$MapKeyConverterSimpleValueFromJson(json);

  Map<String, dynamic> toJson() => _$MapKeyConverterSimpleValueToJson(this);
}
''',
        runtimeCheck: r'''
final encoded = MapKeyConverterSimpleValue({'a': 1}).toJson();
if (jsonEncode(encoded) != '{"counts":{"A":1}}') {
  throw StateError('Unexpected toJson: ${jsonEncode(encoded)}');
}
final decoded = MapKeyConverterSimpleValue.fromJson(
  jsonDecode('{"counts":{"a":1}}') as Map<String, dynamic>,
);
if (decoded.counts['A'] != 1 || decoded.counts.length != 1) {
  throw StateError('Key converter not applied on decode: ${decoded.counts}');
}
''',
      ),
      CodegenCase(
        id: 'neg_unknown_enum_on_int_field',
        elementName: 'BadUnknownEnumOnInt',
        declarations: r'''
@JsonSerializable()
class BadUnknownEnumOnInt {
  @JsonKey(unknownEnumValue: FuzzStatus.active)
  final int x;

  BadUnknownEnumOnInt({required this.x});
}
''',
        expectedError: 'unknownEnumValue',
      ),
    ];

    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: _sharedImports,
      preamble: _sharedPreamble,
      cases: cases,
    );

    expect(report.passedCases, report.totalCases);
    expect(report.issues, isEmpty);

    const enumCases = <CodegenCase>[
      CodegenCase(
        id: 'audit_38d_json_enum_value_field_name',
        elementName: 'EnumValueFieldName',
        declarations: r'''
@JsonEnum(valueField: 'name', alwaysCreate: true)
enum EnumValueFieldName { alpha, beta }
''',
      ),
    ];

    final enumReport = await verifyGeneratorBatch(
      generator: const JsonEnumGenerator(),
      imports: _sharedImports,
      preamble: _sharedPreamble,
      cases: enumCases,
    );

    expect(enumReport.passedCases, enumReport.totalCases);
    expect(enumReport.issues, isEmpty);
  });
}
