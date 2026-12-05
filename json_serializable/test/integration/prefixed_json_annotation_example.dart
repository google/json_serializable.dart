// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:json_annotation/json_annotation.dart' as ja;

part 'prefixed_json_annotation_example.g.dart';

enum PrefixedStatus {
  @ja.JsonValue('active')
  active,
  @ja.JsonValue('paused')
  paused,
}

@ja.JsonSerializable(checked: true, disallowUnrecognizedKeys: true)
class PrefixedCheckedModel {
  PrefixedCheckedModel({
    required this.name,
    required this.status,
    this.unknownAsNullStatus,
    this.enumList,
  });

  factory PrefixedCheckedModel.fromJson(Map<String, dynamic> json) =>
      _$PrefixedCheckedModelFromJson(json);

  @ja.JsonKey(required: true, disallowNullValue: true)
  final String name;
  final PrefixedStatus status;
  @ja.JsonKey(unknownEnumValue: ja.JsonKey.nullForUndefinedEnumValue)
  final PrefixedStatus? unknownAsNullStatus;
  @ja.JsonKey(unknownEnumValue: ja.JsonKey.nullForUndefinedEnumValue)
  final List<PrefixedStatus?>? enumList;
  String? mutableNote;

  Map<String, dynamic> toJson() => _$PrefixedCheckedModelToJson(this);
}

@ja.JsonSerializable(disallowUnrecognizedKeys: true)
class PrefixedUncheckedModel {
  PrefixedUncheckedModel({
    required this.name,
    required this.status,
    this.unknownAsNullStatus,
  });

  factory PrefixedUncheckedModel.fromJson(Map<String, dynamic> json) =>
      _$PrefixedUncheckedModelFromJson(json);

  @ja.JsonKey(required: true, disallowNullValue: true)
  final String name;
  final PrefixedStatus status;
  @ja.JsonKey(unknownEnumValue: ja.JsonKey.nullForUndefinedEnumValue)
  final PrefixedStatus? unknownAsNullStatus;

  Map<String, dynamic> toJson() => _$PrefixedUncheckedModelToJson(this);
}
