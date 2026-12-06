// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:json_annotation/json_annotation.dart';

class PrefixedNested {
  PrefixedNested();

  factory PrefixedNested.fromJson(Map<String, dynamic> _) => PrefixedNested();

  Map<String, dynamic> toJson() => <String, dynamic>{};
}

enum PrefixedEnum { a, b }

enum PrefixedNullableEnum {
  @JsonValue(null)
  none,
  some,
}

enum HiddenEnum {
  @JsonValue(null)
  none,
  some,
}

typedef PrefixedEnumAlias = HiddenEnum;

enum PrefixedGenericEnum<T> { intVal<int>(), strVal<String>() }

class PrefixedDurationConverter implements JsonConverter<Duration, int> {
  const PrefixedDurationConverter();

  @override
  Duration fromJson(int json) => Duration(milliseconds: json);

  @override
  int toJson(Duration object) => object.inMilliseconds;
}

typedef UnimportedAlias = String;

class UnimportedNested {
  UnimportedNested();

  factory UnimportedNested.fromJson(Map<String, dynamic> _) =>
      UnimportedNested();

  Map<String, dynamic> toJson() => <String, dynamic>{};
}

class UnimportedAliasBase {
  UnimportedAlias? hiddenAliasField;
}

class UnimportedNestedBase {
  UnimportedNested? hiddenNestedField;
}
