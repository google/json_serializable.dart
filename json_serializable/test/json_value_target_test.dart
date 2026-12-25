// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:isolate';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/file_system/overlay_file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';
import 'package:test/test.dart';

void main() {
  test('@JsonValue allows enum values and rejects other targets', () async {
    final libUri = await Isolate.resolvePackageUri(
      Uri.parse('package:json_serializable/json_serializable.dart'),
    );
    final provider = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);
    final path = provider.pathContext;
    final dir = path.normalize(
      path.join(
        path.dirname(path.dirname(libUri!.toFilePath())),
        'test',
        '_json_value_target_fixtures',
      ),
    );
    final validPath = path.join(dir, 'valid.dart');
    final invalidPath = path.join(dir, 'invalid.dart');
    provider
      ..setOverlay(validPath, content: _validFixture, modificationStamp: 0)
      ..setOverlay(invalidPath, content: _invalidFixture, modificationStamp: 0);

    final collection = AnalysisContextCollection(
      includedPaths: [validPath, invalidPath],
      resourceProvider: provider,
    );
    addTearDown(collection.dispose);

    Future<List<String>> codesFor(String filePath) async {
      final result = await collection
          .contextFor(filePath)
          .currentSession
          .getErrors(filePath);
      return [
        for (final d in (result as ErrorsResult).diagnostics)
          d.diagnosticCode.lowerCaseName,
      ];
    }

    expect(await codesFor(validPath), isEmpty);
    expect(
      await codesFor(invalidPath),
      List.filled(4, 'invalid_annotation_target'),
    );
  });
}

const _validFixture = '''
import 'package:json_annotation/json_annotation.dart';
enum SimpleEnum { @JsonValue('a') a, @JsonValue(1) b, @JsonValue(null) c }
enum EnhancedEnum {
  @JsonValue('x') x(1);
  const EnhancedEnum(this.code);
  final int code;
}
''';

const _invalidFixture = '''
import 'package:json_annotation/json_annotation.dart';
@JsonValue('enum')
enum InvalidEnum {
  a(1);
  const InvalidEnum(this.code);
  @JsonValue('enumField') final int code;
}
@JsonValue('class')
class InvalidClass { @JsonValue('field') final int value = 0; }
''';
