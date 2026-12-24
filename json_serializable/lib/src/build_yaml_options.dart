// Copyright (c) 2026, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:json_annotation/json_annotation.dart';

import 'type_helpers/config_types.dart';

/// The options that can be set for `json_serializable` in `build.yaml`.
class BuildYamlOptions {
  static const _enumFieldRenameKey = 'enum_field_rename';

  /// The default values for every [JsonSerializable] annotation.
  final JsonSerializable classConfig;

  /// See [ClassConfig.enumFieldRename].
  final FieldRename? enumFieldRename;

  BuildYamlOptions._(this.classConfig, this.enumFieldRename);

  factory BuildYamlOptions.fromJson(Map<String, dynamic> json) =>
      $checkedCreate('BuildYamlOptions', json, ($checkedConvert) {
        $checkKeys(
          json,
          allowedKeys: [
            ...ClassConfig.defaults.toJsonSerializable().toJson().keys,
            _enumFieldRenameKey,
          ]..sort(),
        );
        return BuildYamlOptions._(
          JsonSerializable.fromJson(Map.of(json)..remove(_enumFieldRenameKey)),
          $checkedConvert(
            _enumFieldRenameKey,
            (v) => $enumDecodeNullable({
              for (final value in FieldRename.values) value: value.name,
            }, v),
          ),
        );
      });
}
