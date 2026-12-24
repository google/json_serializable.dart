// Copyright (c) 2017, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// Configuration for using `package:build`-compatible build systems.
///
/// See:
/// * [build_runner](https://pub.dev/packages/build_runner)
///
/// This library is **not** intended to be imported by typical end-users unless
/// you are creating a custom compilation pipeline. See documentation for
/// details, and `build.yaml` for how these builders are configured by default.
library;

import 'package:build/build.dart';
import 'package:json_annotation/json_annotation.dart';

import 'src/build_yaml_options.dart';
import 'src/json_part_builder.dart';

/// Supports `package:build_runner` creation and configuration of
/// `json_serializable`.
///
/// Not meant to be invoked by hand-authored code.
Builder jsonSerializable(BuilderOptions options) {
  try {
    var configJson = options.config;
    // Ignore `run_only_if_triggered` if present, it's used by `build_runner`.
    if (configJson.containsKey('run_only_if_triggered')) {
      configJson = Map.of(configJson)..remove('run_only_if_triggered');
    }
    final buildYamlOptions = BuildYamlOptions.fromJson(configJson);
    return jsonPartBuilder(
      config: buildYamlOptions.classConfig,
      enumFieldRename: buildYamlOptions.enumFieldRename,
    );
  } on CheckedFromJsonException catch (e) {
    final lines = <String>[
      'Could not parse the options provided for `json_serializable`.',
    ];

    if (e.key != null) {
      lines.add('There is a problem with "${e.key}".');
    }
    if (e.message != null) {
      lines.add(e.message!);
    } else if (e.innerError != null) {
      lines.add(e.innerError.toString());
    }

    throw StateError(lines.join('\n'));
  }
}
