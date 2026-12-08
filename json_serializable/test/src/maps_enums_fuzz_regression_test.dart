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
        id: 'issue_1515_and_1145_enum_null_checks_runtime',
        elementName: 'EnumNullCheckRuntime',
        declarations: r'''
class EnumBoxNullable<T> {
  final T value;
  EnumBoxNullable(this.value);
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) => {
    'value': toJsonT(value),
  };
}

class EnumBoxNonNull<T> {
  final T value;
  EnumBoxNonNull(this.value);
  Map<String, dynamic> toJson(Object Function(T value) toJsonT) => {
    'value': toJsonT(value),
  };
}

@JsonSerializable(createFactory: false, createPerFieldToJson: true)
class EnumNullCheckRuntime {
  final FuzzStatus status;
  @JsonKey(includeIfNull: false)
  final FuzzStatus omitStatus;
  @JsonKey(explicitJsonNullWhenNonNullField: true)
  final FuzzStatus? patchStatus;
  final List<FuzzStatus> list;
  final Map<FuzzStatus, bool> enumKeyMap;
  final Map<EnumIntVal, bool> intKeyMap;
  final Map<String, FuzzStatus> enumValueMap;
  final (FuzzStatus, {FuzzStatus named, List<FuzzStatus> nested}) record;
  final EnumBoxNullable<FuzzStatus> boxNullable;
  final EnumBoxNonNull<FuzzStatus> boxNonNull;

  EnumNullCheckRuntime({
    required this.status,
    required this.omitStatus,
    this.patchStatus,
    required this.list,
    required this.enumKeyMap,
    required this.intKeyMap,
    required this.enumValueMap,
    required this.record,
    required this.boxNullable,
    required this.boxNonNull,
  });

  Map<String, dynamic> toJson() => _$EnumNullCheckRuntimeToJson(this);

  static Object? statusPerFieldToJson(FuzzStatus status) =>
      _$EnumNullCheckRuntimePerFieldToJson.status(status);
}
''',
        runtimeCheck: r'''
final inst = EnumNullCheckRuntime(
  status: FuzzStatus.done,
  omitStatus: FuzzStatus.active,
  patchStatus: FuzzStatus.paused,
  list: [FuzzStatus.active, FuzzStatus.done],
  enumKeyMap: {FuzzStatus.active: true},
  intKeyMap: {EnumIntVal.a: true},
  enumValueMap: {'k': FuzzStatus.paused},
  record: (FuzzStatus.active, named: FuzzStatus.done, nested: [FuzzStatus.paused]),
  boxNullable: EnumBoxNullable(FuzzStatus.active),
  boxNonNull: EnumBoxNonNull(FuzzStatus.done),
);
final json = inst.toJson();
if (json['status'] != 'custom_done' ||
    json['omitStatus'] != 'active' ||
    json['patchStatus'] != 'paused') {
  throw StateError('Unexpected scalar enum json: $json');
}
if (json['list'] is! List<String>) {
  throw StateError('Expected List<String>, got ${json['list'].runtimeType}');
}
if (json['enumKeyMap'] is! Map<String, dynamic>) {
  throw StateError(
    'Expected Map<String, dynamic>, got ${json['enumKeyMap'].runtimeType}',
  );
}
if (json['intKeyMap'] is! Map<String, bool> ||
    (json['intKeyMap'] as Map)['10'] != true) {
  throw StateError('Unexpected intKeyMap: ${json['intKeyMap']}');
}
if (json['enumValueMap'] is! Map<String, String>) {
  throw StateError(
    'Expected Map<String, String>, got ${json['enumValueMap'].runtimeType}',
  );
}
final rec = json['record'] as Map<String, dynamic>;
if (rec[r'$1'] != 'active' ||
    rec['named'] != 'custom_done' ||
    rec['nested'] is! List<String>) {
  throw StateError('Unexpected record json: $rec');
}
if ((json['boxNullable'] as Map)['value'] != 'active' ||
    (json['boxNonNull'] as Map)['value'] != 'custom_done') {
  throw StateError('Unexpected box json: $json');
}
if (EnumNullCheckRuntime.statusPerFieldToJson(FuzzStatus.done) !=
    'custom_done') {
  throw StateError('Unexpected per-field toJson result');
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

  test('generic enums (#1507)', () async {
    const preamble = '''
enum Slug<T> {
  asd<String>(), asd2<String>(), lol<int>(), rofl<double>(), lmao<(int, int)>();
  const Slug();
}
enum AllStringSlug<T> { first<String>(), second<String>(); const AllStringSlug(); }
enum BoundedSlug<T extends num> { intVal<int>(), doubleVal<double>(); const BoundedSlug(); }
enum IntKeySlug<T> { @JsonValue(1) one<String>(), @JsonValue(2) two<int>(); const IntKeySlug(); }
enum NullSlug<T> { asd<String>(), lol<int>(), @JsonValue(null) noneStr<String>(); const NullSlug(); }
enum NeverFallbackSlug<T> { none<Never>(), asd<String>(), lol<int>(); const NeverFallbackSlug(); }
typedef StringSlug = Slug<String>;

void expectThrows<E extends Object>(void Function() fn, String label) {
  try {
    fn();
  } on E {
    return;
  }
  throw StateError('Expected \$E for \$label');
}
''';

    const cases = <CodegenCase>[
      CodegenCase(
        id: 'issue1507_generic_class_and_nullable',
        elementName: 'GenericSlugBox',
        declarations: r'''
@JsonSerializable()
class GenericSlugBox<T> {
  const GenericSlugBox(this.slug, this.nullableSlug);
  final Slug<T> slug;
  final Slug<T>? nullableSlug;
  factory GenericSlugBox.fromJson(Map<String, dynamic> json) =>
      _$GenericSlugBoxFromJson<T>(json);
  Map<String, dynamic> toJson() => _$GenericSlugBoxToJson<T>(this);
}
''',
        runtimeCheck: r'''
final strDecoded = GenericSlugBox<String>.fromJson(
  jsonDecode(jsonEncode(GenericSlugBox<String>(Slug.asd, null).toJson()))
      as Map<String, dynamic>,
);
if (strDecoded.slug != Slug.asd || strDecoded.nullableSlug != null) {
  throw StateError('String box mismatch');
}
final recDecoded = GenericSlugBox<(int, int)>.fromJson(
  jsonDecode(jsonEncode(GenericSlugBox<(int, int)>(Slug.lmao, Slug.lmao).toJson()))
      as Map<String, dynamic>,
);
if (recDecoded.slug != Slug.lmao || recDecoded.nullableSlug != Slug.lmao) {
  throw StateError('Record box mismatch');
}
expectThrows<ArgumentError>(
  () => GenericSlugBox<String>.fromJson({'slug': 'lol', 'nullableSlug': null}),
  'Slug<int> decoded as Slug<String>',
);
try {
  GenericSlugBox<String>.fromJson({'slug': 'lol', 'nullableSlug': null});
  throw StateError('Expected ArgumentError');
} on ArgumentError catch (e) {
  final msg = e.toString();
  if (!msg.contains('lol') || !msg.contains('asd, asd2') || msg.contains('rofl')) {
    throw StateError('Unexpected ArgumentError message: $msg');
  }
}
''',
      ),
      CodegenCase(
        id: 'issue1507_concrete_wide_bounded_and_typedef',
        elementName: 'ConcreteGenericEnums',
        declarations: r'''
@JsonSerializable()
class ConcreteGenericEnums {
  const ConcreteGenericEnums(
    this.narrow, this.narrowNull, this.wideObj, this.wideObjNull, this.wideDyn,
    this.allStr, this.allStrObj, this.boundedNum, this.boundedInt, this.aliased,
  );
  final Slug<String> narrow;
  final Slug<String>? narrowNull;
  final Slug<Object> wideObj;
  final Slug<Object?> wideObjNull;
  final Slug<dynamic> wideDyn;
  final AllStringSlug<String> allStr;
  final AllStringSlug<Object> allStrObj;
  final BoundedSlug<num> boundedNum;
  final BoundedSlug<int> boundedInt;
  final StringSlug aliased;
  factory ConcreteGenericEnums.fromJson(Map<String, dynamic> json) =>
      _$ConcreteGenericEnumsFromJson(json);
  Map<String, dynamic> toJson() => _$ConcreteGenericEnumsToJson(this);
}
''',
        runtimeCheck: r'''
final inst = ConcreteGenericEnums(
  Slug.asd, Slug.asd2, Slug.lol, Slug.rofl, Slug.lmao,
  AllStringSlug.first, AllStringSlug.second,
  BoundedSlug.doubleVal, BoundedSlug.intVal, Slug.asd,
);
final d = ConcreteGenericEnums.fromJson(
  jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>,
);
if (d.narrow != Slug.asd || d.narrowNull != Slug.asd2 ||
    d.wideObj != Slug.lol || d.wideObjNull != Slug.rofl ||
    d.wideDyn != Slug.lmao || d.allStr != AllStringSlug.first ||
    d.allStrObj != AllStringSlug.second ||
    d.boundedNum != BoundedSlug.doubleVal ||
    d.boundedInt != BoundedSlug.intVal || d.aliased != Slug.asd) {
  throw StateError('Concrete generic enum round-trip mismatch');
}
''',
      ),
      CodegenCase(
        id: 'issue1507_collections_and_maps',
        elementName: 'GenericEnumCollections',
        declarations: r'''
@JsonSerializable()
class GenericEnumCollections<T> {
  const GenericEnumCollections(
    this.list, this.nullableList, this.keyMap, this.valMap, this.intKeyMap,
  );
  final List<Slug<T>> list;
  final List<Slug<T>?> nullableList;
  final Map<Slug<T>, int> keyMap;
  final Map<String, Slug<T>> valMap;
  final Map<IntKeySlug<T>, String> intKeyMap;
  factory GenericEnumCollections.fromJson(Map<String, dynamic> json) =>
      _$GenericEnumCollectionsFromJson<T>(json);
  Map<String, dynamic> toJson() => _$GenericEnumCollectionsToJson<T>(this);
}
''',
        runtimeCheck: r'''
final inst = GenericEnumCollections<String>(
  [Slug.asd, Slug.asd2], [Slug.asd, null],
  {Slug.asd: 1}, {'k': Slug.asd2}, {IntKeySlug.one: 'v'},
);
final d = GenericEnumCollections<String>.fromJson(
  jsonDecode(jsonEncode(inst.toJson())) as Map<String, dynamic>,
);
if (d.list.length != 2 || d.list[0] != Slug.asd || d.nullableList[1] != null ||
    d.keyMap[Slug.asd] != 1 || d.valMap['k'] != Slug.asd2 ||
    d.intKeyMap[IntKeySlug.one] != 'v') {
  throw StateError('Collection round-trip mismatch');
}
expectThrows<ArgumentError>(
  () => GenericEnumCollections<String>.fromJson({
    'list': ['lol'], 'nullableList': <Object?>[],
    'keyMap': <String, Object?>{}, 'valMap': <String, Object?>{},
    'intKeyMap': <String, Object?>{},
  }),
  'wrong generic enum in list',
);
''',
      ),
      CodegenCase(
        id: 'issue1507_unknown_default_and_checked',
        elementName: 'GenericEnumUnknownAndDefault',
        declarations: r'''
@JsonSerializable(checked: true)
class GenericEnumUnknownAndDefault<T> {
  const GenericEnumUnknownAndDefault({
    this.concreteWithDefault = Slug.asd,
    required this.concreteUnknown,
    this.genericUnknownNull,
    required this.neverFallback,
  });
  final Slug<String> concreteWithDefault;
  @JsonKey(unknownEnumValue: Slug.asd2)
  final Slug<String> concreteUnknown;
  @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
  final Slug<T>? genericUnknownNull;
  @JsonKey(unknownEnumValue: NeverFallbackSlug.none)
  final NeverFallbackSlug<T> neverFallback;
  factory GenericEnumUnknownAndDefault.fromJson(Map<String, dynamic> json) =>
      _$GenericEnumUnknownAndDefaultFromJson<T>(json);
  Map<String, dynamic> toJson() =>
      _$GenericEnumUnknownAndDefaultToJson<T>(this);
}
''',
        runtimeCheck: r'''
final d = GenericEnumUnknownAndDefault<String>.fromJson({
  'concreteUnknown': 'missing',
  'genericUnknownNull': 'missing',
  'neverFallback': 'missing',
});
if (d.concreteWithDefault != Slug.asd || d.concreteUnknown != Slug.asd2 ||
    d.genericUnknownNull != null || d.neverFallback != NeverFallbackSlug.none) {
  throw StateError('Unknown/default mismatch');
}
final wrongTypeFallback = GenericEnumUnknownAndDefault<String>.fromJson({
  'concreteUnknown': 'lol',
  'genericUnknownNull': 'lol',
  'neverFallback': 'lol',
});
if (wrongTypeFallback.concreteUnknown != Slug.asd2 ||
    wrongTypeFallback.genericUnknownNull != null ||
    wrongTypeFallback.neverFallback != NeverFallbackSlug.none) {
  throw StateError('Expected unknownEnumValue fallback for wrong-type constant');
}
var ok = false;
try {
  GenericEnumUnknownAndDefault<String>.fromJson({
    'concreteWithDefault': 'lol',
    'concreteUnknown': 'asd',
    'neverFallback': 'asd',
  });
} on CheckedFromJsonException catch (e) {
  ok = e.key == 'concreteWithDefault' && e.innerError is ArgumentError;
}
if (!ok) {
  throw StateError(
    'Expected CheckedFromJsonException(ArgumentError) on concreteWithDefault',
  );
}
''',
      ),
      CodegenCase(
        id: 'issue1507_json_value_null_generic_and_default',
        elementName: 'GenericEnumJsonValueNull',
        declarations: r'''
@JsonSerializable()
class GenericEnumJsonValueNull<T> {
  const GenericEnumJsonValueNull({
    required this.genericNull,
    this.concreteWithDefault = NullSlug.asd,
    this.concreteInt = NullSlug.lol,
  });
  final NullSlug<T> genericNull;
  final NullSlug<String> concreteWithDefault;
  final NullSlug<int> concreteInt;
  factory GenericEnumJsonValueNull.fromJson(Map<String, dynamic> json) =>
      _$GenericEnumJsonValueNullFromJson<T>(json);
  Map<String, dynamic> toJson() => _$GenericEnumJsonValueNullToJson<T>(this);
}
''',
        runtimeCheck: r'''
final roundTripped = GenericEnumJsonValueNull<String>.fromJson(
  jsonDecode(jsonEncode(const GenericEnumJsonValueNull<String>(
    genericNull: NullSlug.noneStr,
    concreteWithDefault: NullSlug.noneStr,
  ).toJson())) as Map<String, dynamic>,
);
if (roundTripped.genericNull != NullSlug.noneStr ||
    roundTripped.concreteWithDefault != NullSlug.noneStr ||
    roundTripped.concreteInt != NullSlug.lol) {
  throw StateError('Expected NullSlug.noneStr for explicit null round-trip');
}
final missingDefault = GenericEnumJsonValueNull<String>.fromJson({'genericNull': 'asd'});
if (missingDefault.concreteWithDefault != NullSlug.asd ||
    missingDefault.concreteInt != NullSlug.lol) {
  throw StateError('Expected default values when keys omitted');
}
expectThrows<ArgumentError>(
  () => GenericEnumJsonValueNull<int>.fromJson({'genericNull': null}),
  'NullSlug<String> null value decoded as NullSlug<int>',
);
expectThrows<ArgumentError>(
  () => GenericEnumJsonValueNull<String>.fromJson({
    'genericNull': 'asd',
    'concreteInt': 'asd',
  }),
  'NullSlug<String> decoded as NullSlug<int>',
);
''',
      ),
      CodegenCase(
        id: 'issue1507_neg_unknown_enum_wrong_type_arg',
        elementName: 'BadGenericUnknownConcrete',
        declarations: r'''
@JsonSerializable()
class BadGenericUnknownConcrete {
  @JsonKey(unknownEnumValue: Slug.lol)
  final Slug<String> slug;
  BadGenericUnknownConcrete(this.slug);
}
''',
        expectedError:
            '`unknownEnumValue` has type `Slug<String>`, but the provided '
            'unknownEnumValue is of type `Slug<int>`.',
      ),
      CodegenCase(
        id: 'issue1507_neg_unknown_enum_concrete_for_type_param',
        elementName: 'BadGenericUnknownTypeParam',
        declarations: r'''
@JsonSerializable()
class BadGenericUnknownTypeParam<T> {
  @JsonKey(unknownEnumValue: Slug.asd)
  final Slug<T> slug;
  BadGenericUnknownTypeParam(this.slug);
}
''',
        expectedError:
            '`unknownEnumValue` has type `Slug<T>`, but the provided '
            'unknownEnumValue is of type `Slug<String>`.',
      ),
      CodegenCase(
        id: 'issue1507_neg_unknown_enum_on_list_of_object',
        elementName: 'BadUnknownOnObjectList',
        declarations: r'''
@JsonSerializable()
class BadUnknownOnObjectList {
  @JsonKey(unknownEnumValue: Slug.asd)
  final List<Object> items;
  BadUnknownOnObjectList(this.items);
}
''',
        expectedError:
            '`unknownEnumValue` has type `Object`, but the provided '
            'unknownEnumValue is of type `Slug<String>`.',
      ),
    ];

    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: _sharedImports,
      preamble: preamble,
      cases: cases,
    );

    expect(report.passedCases, report.totalCases);
    expect(report.issues, isEmpty);

    const enumCases = <CodegenCase>[
      CodegenCase(
        id: 'issue1507_always_create_generic_enum',
        elementName: 'AlwaysCreateGenericEnum',
        declarations: r'''
@JsonEnum(alwaysCreate: true)
enum AlwaysCreateGenericEnum<T> { asd<String>(), lol<int>(); const AlwaysCreateGenericEnum(); }
''',
      ),
      CodegenCase(
        id: 'issue1507_always_create_generic_value_field',
        elementName: 'AlwaysCreateGenericValueField',
        declarations: r'''
@JsonEnum(alwaysCreate: true, valueField: 'value')
enum AlwaysCreateGenericValueField<T> {
  str<String>('hello'), numVal<int>(42);
  const AlwaysCreateGenericValueField(this.value);
  final T value;
}
''',
      ),
    ];

    final enumReport = await verifyGeneratorBatch(
      generator: const JsonEnumGenerator(),
      imports: _sharedImports,
      cases: enumCases,
    );

    expect(enumReport.passedCases, enumReport.totalCases);
    expect(enumReport.issues, isEmpty);
  });
}
