// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: lines_longer_than_80_chars, text_direction_code_point_in_literal, inference_failure_on_function_invocation, inference_failure_on_collection_literal

part of 'prefixed_json_annotation_example.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PrefixedCheckedModel _$PrefixedCheckedModelFromJson(
  Map<String, dynamic> json,
) => ja.$checkedCreate('PrefixedCheckedModel', json, ($checkedConvert) {
  ja.$checkKeys(
    json,
    allowedKeys: const [
      'name',
      'status',
      'unknownAsNullStatus',
      'enumList',
      'mutableNote',
    ],
    requiredKeys: const ['name'],
    disallowNullValues: const ['name'],
  );
  final val = PrefixedCheckedModel(
    name: $checkedConvert('name', (v) => v as String),
    status: $checkedConvert(
      'status',
      (v) => ja.$enumDecode(_$PrefixedStatusEnumMap, v),
    ),
    unknownAsNullStatus: $checkedConvert(
      'unknownAsNullStatus',
      (v) => ja.$enumDecodeNullable(
        _$PrefixedStatusEnumMap,
        v,
        unknownValue: ja.JsonKey.nullForUndefinedEnumValue,
      ),
    ),
    enumList: $checkedConvert(
      'enumList',
      (v) => (v as List<dynamic>?)
          ?.map(
            (e) => ja.$enumDecodeNullable(
              _$PrefixedStatusEnumMap,
              e,
              unknownValue: ja.JsonKey.nullForUndefinedEnumValue,
            ),
          )
          .toList(),
    ),
  );
  $checkedConvert('mutableNote', (v) => val.mutableNote = v as String?);
  return val;
});

Map<String, dynamic> _$PrefixedCheckedModelToJson(
  PrefixedCheckedModel instance,
) => <String, dynamic>{
  'name': instance.name,
  'status': _$PrefixedStatusEnumMap[instance.status]!,
  'unknownAsNullStatus': _$PrefixedStatusEnumMap[instance.unknownAsNullStatus],
  'enumList': instance.enumList
      ?.map((e) => _$PrefixedStatusEnumMap[e])
      .toList(),
  'mutableNote': instance.mutableNote,
};

const _$PrefixedStatusEnumMap = {
  PrefixedStatus.active: 'active',
  PrefixedStatus.paused: 'paused',
};

PrefixedUncheckedModel _$PrefixedUncheckedModelFromJson(
  Map<String, dynamic> json,
) {
  ja.$checkKeys(
    json,
    allowedKeys: const ['name', 'status', 'unknownAsNullStatus'],
    requiredKeys: const ['name'],
    disallowNullValues: const ['name'],
  );
  return PrefixedUncheckedModel(
    name: json['name'] as String,
    status: ja.$enumDecode(_$PrefixedStatusEnumMap, json['status']),
    unknownAsNullStatus: ja.$enumDecodeNullable(
      _$PrefixedStatusEnumMap,
      json['unknownAsNullStatus'],
      unknownValue: ja.JsonKey.nullForUndefinedEnumValue,
    ),
  );
}

Map<String, dynamic> _$PrefixedUncheckedModelToJson(
  PrefixedUncheckedModel instance,
) => <String, dynamic>{
  'name': instance.name,
  'status': _$PrefixedStatusEnumMap[instance.status]!,
  'unknownAsNullStatus': _$PrefixedStatusEnumMap[instance.unknownAsNullStatus],
};
