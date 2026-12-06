// @dart=3.8

part of '_json_serializable_test_input.dart';

@ShouldGenerate(r'''
MapKeyVariety _$MapKeyVarietyFromJson(Map<String, dynamic> json) =>
    MapKeyVariety()
      ..intIntMap = (json['intIntMap'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(int.parse(k), (e as num).toInt()),
      )
      ..dateTimeIntMap = (json['dateTimeIntMap'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(DateTime.parse(k), (e as num).toInt()),
      )
      ..bigIntIntMap = (json['bigIntIntMap'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(BigInt.parse(k), (e as num).toInt()),
      )
      ..uriIntMap = (json['uriIntMap'] as Map<String, dynamic>).map(
        (k, e) => MapEntry(Uri.parse(k), (e as num).toInt()),
      );

Map<String, dynamic> _$MapKeyVarietyToJson(MapKeyVariety instance) =>
    <String, dynamic>{
      'intIntMap': instance.intIntMap.map((k, e) => MapEntry(k.toString(), e)),
      'dateTimeIntMap': instance.dateTimeIntMap.map(
        (k, e) => MapEntry(k.toIso8601String(), e),
      ),
      'bigIntIntMap': instance.bigIntIntMap.map(
        (k, e) => MapEntry(k.toString(), e),
      ),
      'uriIntMap': instance.uriIntMap.map((k, e) => MapEntry(k.toString(), e)),
    };
''')
@JsonSerializable()
class MapKeyVariety {
  late Map<int, int> intIntMap;
  late Map<DateTime, int> dateTimeIntMap;
  late Map<BigInt, int> bigIntIntMap;
  late Map<Uri, int> uriIntMap;
}

@ShouldThrow(r'''
Could not generate `fromJson` code for `value` because of type `Object?`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable()
class MapKeyNoNullableObject {
  late Map<Object?, int> value;
}

@ShouldThrow(r'''
Could not generate `fromJson` code for `value` because of type `String?`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable()
class MapKeyNoNullableString {
  late Map<String?, int> value;
}

@ShouldThrow(r'''
Could not generate `fromJson` code for `value` because of type `int?`.
Map keys must be one of: Object, dynamic, enum, String, BigInt, DateTime, int, Uri.''')
@JsonSerializable()
class MapKeyNoNullableInt {
  late Map<int?, int> value;
}

enum MixedEnumKey {
  @JsonValue(1)
  slot1,
  @JsonValue(2)
  slot2,
  @JsonValue('3')
  slot3,
}

enum NumericStringEnumKey {
  @JsonValue('1')
  one,
  @JsonValue('2')
  two,
}

@ShouldGenerate(r'''
MapKeyEnumVariety _$MapKeyEnumVarietyFromJson(
  Map<String, dynamic> json,
) => MapKeyEnumVariety()
  ..mixedEnumMap = (json['mixedEnumMap'] as Map<String, dynamic>).map(
    (k, e) => MapEntry($enumDecode(_$MixedEnumKeyEnumKeyMap, k), e as String),
  )
  ..stringNumEnumMap = (json['stringNumEnumMap'] as Map<String, dynamic>).map(
    (k, e) =>
        MapEntry($enumDecode(_$NumericStringEnumKeyEnumMap, k), e as String),
  );

Map<String, dynamic> _$MapKeyEnumVarietyToJson(MapKeyEnumVariety instance) =>
    <String, dynamic>{
      'mixedEnumMap': instance.mixedEnumMap.map(
        (k, e) => MapEntry(_$MixedEnumKeyEnumKeyMap[k]!, e),
      ),
      'stringNumEnumMap': instance.stringNumEnumMap.map(
        (k, e) => MapEntry(_$NumericStringEnumKeyEnumMap[k]!, e),
      ),
    };

const _$MixedEnumKeyEnumKeyMap = {
  MixedEnumKey.slot1: '1',
  MixedEnumKey.slot2: '2',
  MixedEnumKey.slot3: '3',
};

const _$NumericStringEnumKeyEnumMap = {
  NumericStringEnumKey.one: '1',
  NumericStringEnumKey.two: '2',
};
''')
@JsonSerializable()
class MapKeyEnumVariety {
  late Map<MixedEnumKey, String> mixedEnumMap;
  late Map<NumericStringEnumKey, String> stringNumEnumMap;
}

@ShouldGenerate(r'''
MapKeyEnumAnyMap _$MapKeyEnumAnyMapFromJson(Map json) => MapKeyEnumAnyMap()
  ..mixedEnumMap = (json['mixedEnumMap'] as Map).map(
    (k, e) => MapEntry(
      $enumDecode(_$MixedEnumKeyEnumKeyMap, k is int ? k.toString() : k),
      e as String,
    ),
  )
  ..stringNumEnumMap = (json['stringNumEnumMap'] as Map).map(
    (k, e) =>
        MapEntry($enumDecode(_$NumericStringEnumKeyEnumMap, k), e as String),
  );

Map<String, dynamic> _$MapKeyEnumAnyMapToJson(MapKeyEnumAnyMap instance) =>
    <String, dynamic>{
      'mixedEnumMap': instance.mixedEnumMap.map(
        (k, e) => MapEntry(_$MixedEnumKeyEnumKeyMap[k]!, e),
      ),
      'stringNumEnumMap': instance.stringNumEnumMap.map(
        (k, e) => MapEntry(_$NumericStringEnumKeyEnumMap[k]!, e),
      ),
    };

const _$MixedEnumKeyEnumKeyMap = {
  MixedEnumKey.slot1: '1',
  MixedEnumKey.slot2: '2',
  MixedEnumKey.slot3: '3',
};

const _$NumericStringEnumKeyEnumMap = {
  NumericStringEnumKey.one: '1',
  NumericStringEnumKey.two: '2',
};
''')
@JsonSerializable(anyMap: true)
class MapKeyEnumAnyMap {
  late Map<MixedEnumKey, String> mixedEnumMap;
  late Map<NumericStringEnumKey, String> stringNumEnumMap;
}
