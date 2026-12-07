// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:json_serializable/json_serializable.dart';
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

const _pkg = 'package:json_annotation/json_annotation.dart';

String _checkedModel({
  String name = 'Model',
  String ann = '',
  String? keyAnn,
  bool mutableField = false,
}) {
  final a = ann.isEmpty ? '' : '$ann.';
  final k = keyAnn == null ? a : (keyAnn.isEmpty ? '' : '$keyAnn.');
  final extra = mutableField ? '\n  Color? extra;' : '';
  return '''
@${a}JsonSerializable(checked: true, disallowUnrecognizedKeys: true)
class $name {
  $name({required this.color, this.optionalColor});
  factory $name.fromJson(Map<String, dynamic> json) => _\$${name}FromJson(json);
  @${k}JsonKey(required: true)
  final Color color;
  @${k}JsonKey(unknownEnumValue: ${k}JsonKey.nullForUndefinedEnumValue)
  final Color? optionalColor;$extra
  Map<String, dynamic> toJson() => _\$${name}ToJson(this);
}
''';
}

Future<String> _generate(
  Map<String, String> files, {
  String entry = 'model.dart',
  String element = 'Model',
}) async => generateForElement(
  JsonSerializableGenerator(),
  await initializeLibraryReader(files, entry),
  element,
);

Future<void> _verifyChecked({
  required String id,
  required List<String> imports,
  String ann = 'ja',
  String? keyAnn,
  String preamble = '',
  Map<String, String> auxiliaryFiles = const {},
}) async {
  final report = await verifyGeneratorBatch(
    generator: JsonSerializableGenerator(),
    imports: imports,
    auxiliaryFiles: auxiliaryFiles,
    preamble: 'enum Color { red, blue }\n$preamble',
    cases: [
      CodegenCase(
        id: id,
        elementName: 'Model',
        declarations: _checkedModel(ann: ann, keyAnn: keyAnn),
        runtimeCheck: r'''
final m = Model.fromJson({'color': 'red', 'optionalColor': 'unknown'});
if (m.color != Color.red || m.optionalColor != null) {
  throw StateError('Unexpected decode: ${m.color}, ${m.optionalColor}');
}
''',
      ),
    ],
  );
  expect(report.issues, isEmpty, reason: 'Failed case $id');
  expect(report.passedCases, 1);
}

void main() {
  test('prefixed map/null-enum edge cases and validation errors', () async {
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: const ["import '$_pkg' as ja;"],
      preamble: '''
enum Status {
  @ja.JsonValue('active')
  active,
  @ja.JsonValue('paused')
  paused,
}
enum NullableEnum {
  @ja.JsonValue(null)
  none,
  other,
}
''',
      cases: const [
        CodegenCase(
          id: 'prefixed_maps_and_null_default',
          elementName: 'PrefixedEnums',
          declarations: r'''
@ja.JsonSerializable()
class PrefixedEnums {
  PrefixedEnums({
    this.enumMapValues,
    this.enumMapKeys,
    this.nullDefault = NullableEnum.other,
  });
  factory PrefixedEnums.fromJson(Map<String, dynamic> json) =>
      _$PrefixedEnumsFromJson(json);
  @ja.JsonKey(unknownEnumValue: ja.JsonKey.nullForUndefinedEnumValue)
  final Map<String, Status?>? enumMapValues;
  final Map<Status, int>? enumMapKeys;
  final NullableEnum nullDefault;
  Map<String, dynamic> toJson() => _$PrefixedEnumsToJson(this);
}
''',
          runtimeCheck: r'''
final m = PrefixedEnums.fromJson({
  'enumMapValues': {'a': 'paused', 'b': 'bogus'},
  'enumMapKeys': {'active': 1},
  'nullDefault': null,
});
if (m.enumMapValues?['a'] != Status.paused ||
    m.enumMapValues?['b'] != null ||
    m.enumMapKeys?[Status.active] != 1 ||
    m.nullDefault != NullableEnum.none ||
    PrefixedEnums.fromJson({}).nullDefault != NullableEnum.other) {
  throw StateError('Unexpected enum decode');
}
''',
        ),
        CodegenCase(
          id: 'non_nullable_null_for_undefined_throws',
          elementName: 'BadNonNullable',
          declarations: r'''
@ja.JsonSerializable()
class BadNonNullable {
  BadNonNullable(this.status);
  @ja.JsonKey(unknownEnumValue: ja.JsonKey.nullForUndefinedEnumValue)
  final Status status;
}
''',
          expectedError:
              '`JsonKey.nullForUndefinedEnumValue` cannot be used with '
              '`JsonKey.unknownEnumValue` unless the field is nullable.',
        ),
        CodegenCase(
          id: 'default_value_null_for_undefined_throws',
          elementName: 'BadDefaultValue',
          declarations: r'''
@ja.JsonSerializable()
class BadDefaultValue {
  BadDefaultValue(this.status);
  @ja.JsonKey(defaultValue: ja.JsonKey.nullForUndefinedEnumValue)
  final Status? status;
}
''',
          expectedError:
              '`JsonKey.nullForUndefinedEnumValue` cannot be used with '
              '`JsonKey.defaultValue`.',
        ),
      ],
    );
    expect(report.issues, isEmpty);
    expect(report.passedCases, 3);
  });

  test('supports prefixed re-export barrels and prefers unprefixed', () async {
    await _verifyChecked(
      id: 'prefixed_barrel',
      imports: const ["import 'barrel.dart' as b;"],
      ann: 'b',
      auxiliaryFiles: const {'barrel.dart': "export '$_pkg';\n"},
    );

    for (final (label, files, forbidden) in [
      (
        'mixed unprefixed + prefixed',
        {
          'model.dart':
              '''
import '$_pkg';
import '$_pkg' as ja;
enum Color { red, blue }
${_checkedModel(ann: 'ja')}
''',
        },
        'ja.',
      ),
      (
        'unprefixed re-export barrel',
        {
          'barrel.dart': "export '$_pkg';\n",
          'model.dart':
              '''
import 'barrel.dart';
enum Color { red, blue }
${_checkedModel()}
''',
        },
        r'.$checkedCreate',
      ),
    ]) {
      final output = await _generate(files);
      for (final token in const [
        r'$checkedCreate(',
        r'$checkKeys(',
        r'$enumDecode(',
        r'$enumDecodeNullable(',
        'JsonKey.nullForUndefinedEnumValue',
      ]) {
        expect(output, contains(token), reason: label);
      }
      expect(output, isNot(contains(forbidden)), reason: label);
    }
  });

  test('resolves per-symbol across show/hide combinators', () async {
    final output = await _generate({
      'model.dart':
          '''
import '$_pkg' hide \$checkedCreate;
import '$_pkg' as ja;
enum Color { red, blue }
${_checkedModel()}
''',
    });
    expect(output, contains(r'ja.$checkedCreate('));
    expect(output, isNot(contains(r'ja.$checkKeys')));
    expect(output, isNot(contains(r'ja.$enumDecode')));
    expect(output, isNot(contains('ja.JsonKey')));

    for (final (id, firstImport) in const [
      (
        'split_prefix_show',
        "import '$_pkg' as ja1 show JsonSerializable, JsonKey;",
      ),
      (
        'split_prefix_hide',
        r"import '"
            '$_pkg'
            r"' as ja1 hide $checkedCreate;",
      ),
    ]) {
      await _verifyChecked(
        id: id,
        imports: [firstImport, "import '$_pkg' as ja2;"],
        ann: 'ja1',
      );
    }
  });

  test('avoids shadowing when prefix is named json', () async {
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: const ["import '$_pkg' as json;"],
      preamble: '''
enum Color { red, blue }
enum NullableStatus {
  @json.JsonValue(null)
  none,
  other,
}
''',
      cases: [
        CodegenCase(
          id: 'json_prefix_checked',
          elementName: 'Model',
          declarations: _checkedModel(ann: 'json', mutableField: true),
          runtimeCheck: r'''
final m = Model.fromJson({
  'color': 'red',
  'optionalColor': 'unknown',
  'extra': 'blue',
});
if (m.color != Color.red || m.optionalColor != null || m.extra != Color.blue) {
  throw StateError('Unexpected collision decode');
}
''',
        ),
        const CodegenCase(
          id: 'json_prefix_default_container',
          elementName: 'NullDefault',
          declarations: r'''
@json.JsonSerializable()
class NullDefault {
  NullDefault({this.status = NullableStatus.other});
  factory NullDefault.fromJson(Map<String, dynamic> json) =>
      _$NullDefaultFromJson(json);
  final NullableStatus status;
  Map<String, dynamic> toJson() => _$NullDefaultToJson(this);
}
''',
          runtimeCheck: r'''
if (NullDefault.fromJson({}).status != NullableStatus.other ||
    NullDefault.fromJson({'status': null}).status != NullableStatus.none) {
  throw StateError('Unexpected null-default decode');
}
''',
        ),
      ],
    );
    expect(report.issues, isEmpty);
    expect(report.passedCases, 2);

    final output = await _generate({
      'model.dart':
          '''
import '$_pkg' as json;
import '$_pkg' as ja;

@json.JsonSerializable(checked: true)
class Model {
  Model(this.a);
  final int a;
}
''',
    });
    expect(output, contains(r'ja.$checkedCreate('));
    expect(output, contains('Map<String, dynamic> json'));

    // Prefer `as json` (renamed to `$json`) over an unsupported colliding
    // prefix when both are present.
    await _verifyChecked(
      id: 'prefer_json_over_colliding_prefix',
      imports: const ["import '$_pkg' as v;", "import '$_pkg' as json;"],
      ann: 'v',
      keyAnn: 'v',
    );
  });

  test(
    'rejects colliding non-json prefixes when runtime symbols are emitted',
    () async {
      for (final prefix in const [
        'val',
        'v',
        'e',
        'k',
        'value',
        r'$checkedConvert',
        r'$jsonValue',
      ]) {
        final report = await verifyGeneratorBatch(
          generator: JsonSerializableGenerator(),
          imports: ["import '$_pkg' as $prefix;"],
          preamble: 'enum Color { red, blue }\n',
          cases: [
            CodegenCase(
              id: 'reject_prefix_${prefix.replaceAll(r'$', 'dollar_')}',
              elementName: 'Model',
              declarations: _checkedModel(ann: prefix),
              expectedError:
                  'through import prefix `$prefix` because `$prefix` collides '
                  'with a generated local variable name.',
            ),
            CodegenCase(
              id: 'allow_plain_class_${prefix.replaceAll(r'$', 'dollar_')}',
              elementName: 'Plain',
              declarations:
                  '''
@$prefix.JsonSerializable()
class Plain {
  Plain(this.a);
  factory Plain.fromJson(Map<String, dynamic> json) => _\$PlainFromJson(json);
  final int a;
  Map<String, dynamic> toJson() => _\$PlainToJson(this);
}
''',
              runtimeCheck: r'''
if (Plain.fromJson({'a': 7}).a != 7) {
  throw StateError('Unexpected decode');
}
''',
            ),
          ],
        );
        expect(report.issues, isEmpty, reason: 'prefix: $prefix');
        expect(report.passedCases, 2, reason: 'prefix: $prefix');
      }
    },
  );

  test('skips deferred, wildcard, shadowed, and ambiguous prefixes', () async {
    await _verifyChecked(
      id: 'skip_deferred_and_wildcard',
      imports: const [
        "import '$_pkg' deferred as dja;",
        "import '$_pkg' as _;",
        "import '$_pkg' as ja;",
      ],
    );
    await _verifyChecked(
      id: 'shadowed_unprefixed_symbol',
      imports: const ["import '$_pkg';", "import '$_pkg' as ja;"],
      ann: '',
      keyAnn: 'ja',
      preamble: 'class JsonKey {}\n',
    );
    await _verifyChecked(
      id: 'ambiguous_prefixed_symbol',
      imports: const [
        "import '$_pkg' as ja;",
        "import 'conflict.dart' as ja;",
        "import '$_pkg' as ja2;",
      ],
      keyAnn: 'ja2',
      auxiliaryFiles: const {'conflict.dart': 'class JsonKey {}\n'},
    );
  });

  test('resolves prefix in part files and cross-library inheritance', () async {
    final output = await _generate({
      'lib.dart':
          '''
import '$_pkg' as ja;
part 'sub_part.dart';
enum Color { red, blue }
''',
      'sub_part.dart':
          '''
part of 'lib.dart';
${_checkedModel(ann: 'ja')}
''',
    }, entry: 'lib.dart');
    for (final token in const [
      r'ja.$checkedCreate(',
      r'ja.$checkKeys(',
      r'ja.$enumDecode(',
      r'ja.$enumDecodeNullable(',
      'ja.JsonKey.nullForUndefinedEnumValue',
    ]) {
      expect(output, contains(token));
    }

    for (final (id, basePrefix, subPrefix) in const [
      ('unprefixed_base_to_prefixed_sub', '', 'ja'),
      ('prefixed_base_to_unprefixed_sub', 'ja', ''),
    ]) {
      final b = basePrefix.isEmpty ? '' : '$basePrefix.';
      final s = subPrefix.isEmpty ? '' : '$subPrefix.';
      final baseImport = basePrefix.isEmpty
          ? "import '$_pkg';"
          : "import '$_pkg' as $basePrefix;";
      final subImport = subPrefix.isEmpty
          ? "import '$_pkg';"
          : "import '$_pkg' as $subPrefix;";
      final report = await verifyGeneratorBatch(
        generator: JsonSerializableGenerator(),
        imports: [subImport, "import 'base_model.dart';"],
        auxiliaryFiles: {
          'base_model.dart':
              '''
$baseImport
enum BaseStatus { ok, fail }
class BaseModel {
  BaseModel({this.status});
  @${b}JsonKey(unknownEnumValue: ${b}JsonKey.nullForUndefinedEnumValue)
  final BaseStatus? status;
}
''',
        },
        cases: [
          CodegenCase(
            id: id,
            elementName: 'SubModel',
            declarations:
                '''
@${s}JsonSerializable(checked: true)
class SubModel extends BaseModel {
  SubModel({super.status});
  factory SubModel.fromJson(Map<String, dynamic> json) =>
      _\$SubModelFromJson(json);
  Map<String, dynamic> toJson() => _\$SubModelToJson(this);
}
''',
            runtimeCheck: r'''
if (SubModel.fromJson({'status': 'unknown'}).status != null ||
    SubModel.fromJson({'status': 'ok'}).status != BaseStatus.ok) {
  throw StateError('Unexpected inherited decode');
}
''',
          ),
        ],
      );
      expect(report.issues, isEmpty, reason: id);
    }
  });
}
