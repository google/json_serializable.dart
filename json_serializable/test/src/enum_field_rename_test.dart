// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
@Timeout(Duration(minutes: 2))
library;

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:json_serializable/builder.dart';
import 'package:json_serializable/src/json_serializable_generator.dart';
import 'package:json_serializable/src/settings.dart';
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

const _enums = r'''
enum Plain {
  notRenamed,
  inProgress,
  @JsonValue('customValue')
  withJsonValue,
}

@JsonEnum(alwaysCreate: true)
enum Annotated { firstValue }

@JsonEnum(fieldRename: FieldRename.kebab)
enum Kebab { firstValue }

@JsonEnum(valueField: 'name')
enum OptedOut { firstValue }
''';

const _nested = r'''
@JsonSerializable()
class Nested {
  final Plain plain;

  Nested({this.plain = Plain.inProgress});

  factory Nested.fromJson(Map<String, dynamic> json) => _$NestedFromJson(json);

  Map<String, dynamic> toJson() => _$NestedToJson(this);
}

class HandWritten {
  final Plain plain;
  final List<Nested> nested;

  HandWritten({this.plain = Plain.inProgress, required this.nested});

  factory HandWritten.fromJson(Map<String, dynamic> json) => HandWritten(
    plain: Plain.values.byName(json['plain'] as String),
    nested: [
      for (final nested in json['nested'] as List)
        Nested.fromJson(nested as Map<String, dynamic>),
    ],
  );

  Map<String, dynamic> toJson() => {
    'plain': plain.name,
    'nested': [for (final value in nested) value.toJson()],
  };
}
''';

const _example = r'''
@JsonSerializable(createJsonSchema: true, explicitToJson: true)
class Example {
  final Plain plain;
  final List<Plain> list;
  final Map<Plain, Plain> map;
  final Annotated annotated;
  final Kebab kebab;
  final OptedOut optedOut;
  final HandWritten handWritten;

  Example({
    required this.plain,
    this.list = const [Plain.inProgress],
    this.map = const {Plain.inProgress: Plain.notRenamed},
    required this.annotated,
    required this.kebab,
    required this.optedOut,
    required this.handWritten,
  });

  factory Example.fromJson(Map<String, dynamic> json) =>
      _$ExampleFromJson(json);

  Map<String, dynamic> toJson() => _$ExampleToJson(this);

  static Map<String, Object?> get schema => _$ExampleJsonSchema;
}
''';

const _runtimeCheck = r'''
void expectJson(Object? actual, Object? expected) {
  if (jsonEncode(actual) != jsonEncode(expected)) {
    throw StateError('Expected ${jsonEncode(expected)}, got ${jsonEncode(actual)}');
  }
}

final json = {
  'plain': 'in_progress',
  'list': ['not_renamed', 'customValue'],
  'map': {'in_progress': 'not_renamed'},
  'annotated': 'first_value',
  'kebab': 'first-value',
  'optedOut': 'firstValue',
  'handWritten': {
    'plain': 'inProgress',
    'nested': [{'plain': 'not_renamed'}],
  },
};
expectJson(Example.fromJson(json).toJson(), json);

const plainValues = ['not_renamed', 'in_progress', 'customValue'];
final properties = Example.schema['properties'] as Map;
expectJson(properties['plain'], {'enum': plainValues});
expectJson(properties['list'], {
  'type': 'array',
  'items': {'enum': plainValues},
  'default': ['in_progress'],
});
expectJson(properties['map'], {
  'type': 'object',
  'additionalProperties': {'enum': plainValues},
  'default': {'in_progress': 'not_renamed'},
});
expectJson(properties['kebab'], {'enum': ['first-value']});
expectJson(properties['optedOut'], {'enum': ['firstValue']});
final definitions = Example.schema[r'$defs'] as Map;
expectJson(definitions['HandWritten']['properties']['plain'], {
  'enum': ['notRenamed', 'inProgress', 'customValue'],
  'default': 'inProgress',
});
expectJson(definitions['Nested']['properties']['plain'], {
  'enum': plainValues,
  'default': 'in_progress',
});
''';

void main() {
  test('applies to generated code and JSON schemas', () async {
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator.fromSettings(
        Settings(config: null, enumFieldRename: FieldRename.snake),
      ),
      imports: [
        "import 'dart:convert';",
        "import 'package:json_annotation/json_annotation.dart';",
      ],
      preamble: _enums,
      cases: const [
        CodegenCase(id: 'nested', declarations: _nested),
        CodegenCase(
          id: 'example',
          declarations: _example,
          runtimeCheck: _runtimeCheck,
        ),
      ],
    );

    expect(report.issues, isEmpty, reason: formatCodegenBatchReport(report));
  });

  test('the builder creates one map for each annotated enum', () async {
    final code = await _build({
      'a|lib/a.dart': '''
import 'package:json_annotation/json_annotation.dart';

part 'a.g.dart';

@JsonEnum(alwaysCreate: true)
enum Used { firstValue }

@JsonEnum(alwaysCreate: true)
enum Unused { firstValue }

@JsonSerializable()
class Example {
  Used? used;
}
''',
    });

    for (final name in ['Used', 'Unused']) {
      expect('EnumMap = {$name.'.allMatches(code), hasLength(1));
      expect(code, contains("{$name.firstValue: 'first_value'}"));
    }
  });

  test('nested classes follow the options of their package', () async {
    final code = await _build({
      'a|lib/a.dart': '''
import 'package:b/b.dart';
import 'package:json_annotation/json_annotation.dart';

import 'local.dart';

part 'a.g.dart';

@JsonSerializable(createJsonSchema: true, createFactory: false)
class Example {
  Status? status;
  Local? local;
  Other? other;
}
''',
      'a|lib/local.dart': '''
import 'package:b/b.dart';
import 'package:json_annotation/json_annotation.dart';

@JsonSerializable()
class Local {
  Status? localStatus;

  Map<String, dynamic> toJson() => {};
}
''',
      'b|lib/b.dart': '''
import 'package:json_annotation/json_annotation.dart';

enum Status { inProgress }

@JsonSerializable()
class Other {
  Status? otherStatus;

  Map<String, dynamic> toJson() => {};
}
''',
    });

    for (final (name, value) in [
      ('status', 'in_progress'),
      ('localStatus', 'in_progress'),
      ('otherStatus', 'inProgress'),
    ]) {
      expect(code, matches(RegExp("'$name': {\\s*'enum': \\['$value'\\]")));
    }
  });
}

Future<String> _build(Map<String, String> sources) async {
  final readerWriter = TestReaderWriter(rootPackage: 'a');
  await readerWriter.testing.loadIsolateSources();
  await testBuilder(
    jsonSerializable(const BuilderOptions({'enum_field_rename': 'snake'})),
    sources,
    readerWriter: readerWriter,
    flattenOutput: true,
  );
  return readerWriter.testing.readString(
    AssetId('a', 'lib/a.json_serializable.g.part'),
  );
}
