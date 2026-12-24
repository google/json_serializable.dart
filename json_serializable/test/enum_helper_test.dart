// Copyright (c) 2017, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:code_builder/code_builder.dart';
import 'package:json_serializable/src/json_serializable_generator.dart';
import 'package:json_serializable/src/utils.dart';
import 'package:json_serializable/type_helper.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

void main() {
  group('expression test', () {
    group('simple', () {
      for (final expression in [
        'hello',
        'HELLO',
        'hi_to',
        '_private',
        'weird_',
      ]) {
        test(expression, () {
          expect(simpleExpression.hasMatch(expression), isTrue);
        });
      }
    });

    group('not simple', () {
      for (final expression in ['nice[thing]', 'a.b']) {
        test(expression, () {
          expect(simpleExpression.hasMatch(expression), isFalse);
        });
      }
    });
  });

  test('issue #1515: omits unnecessary null checks on enum values while '
      'preserving #1145 non-nullable collection inference', () async {
    const source = r'''
import 'package:json_annotation/json_annotation.dart';

part 'sample.g.dart';

enum Abc { alpha, beta }

enum IntEnum {
  @JsonValue(1)
  one,
  @JsonValue(2)
  two,
}

enum NullValEnum {
  normal,
  @JsonValue(null)
  nil,
}

enum ObjEnum { first, second }

class BoxNullable<T> {
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) => {};
}

class BoxDynamic<T> {
  Map<String, dynamic> toJson(dynamic Function(T value) toJsonT) => {};
}

class BoxNonNull<T> {
  Map<String, dynamic> toJson(Object Function(T value) toJsonT) => {};
}

@JsonSerializable(createFactory: false, createPerFieldToJson: true)
class EnumContexts {
  late Abc state;
  Abc? nullableState;
  @JsonKey(includeIfNull: false)
  late Abc omitIfNull;
  @JsonKey(includeIfNull: false)
  late NullValEnum nullValEnum;
  @JsonKey(explicitJsonNullWhenNonNullField: true)
  Abc? patchState;
  late List<Abc> list;
  late List<Abc?> nullableList;
  late Map<Abc, bool> enumKeyMap;
  late Map<IntEnum, bool> intEnumKeyMap;
  late Map<String, Abc> enumValueMap;
  late (Abc, {Abc named, List<Abc> nestedList}) record;
  (Abc,)? nullableRecord;
  late List<(Abc,)> listOfRecords;
  late BoxNullable<Abc> boxNullable;
  late BoxDynamic<Abc> boxDynamic;
  late BoxNonNull<Abc> boxNonNull;
  late BoxNullable<List<Abc>> boxOfList;

  Map<String, dynamic> toJson() => _$EnumContextsToJson(this);
}

@JsonSerializable(createFactory: false, createPerFieldToJson: true)
class PerFieldDynamicEnum {
  // ignore: non_constant_identifier_names
  late int Object;
  late ObjEnum state;

  Map<String, dynamic> toJson() => _$PerFieldDynamicEnumToJson(this);
}
''';

    final reader = await initializeLibraryReader({
      'sample.dart': source,
    }, 'sample.dart');
    final generator = JsonSerializableGenerator();
    final mainOutput = await generateForElement(
      generator,
      reader,
      'EnumContexts',
    );
    final dynamicOutput = await generateForElement(
      generator,
      reader,
      'PerFieldDynamicEnum',
    );

    // Nullable static contexts must omit `!` (issue #1515).
    expect(mainOutput, contains(r"'state': _$AbcEnumMap[instance.state],"));
    expect(
      mainOutput,
      contains(r"'omitIfNull': _$AbcEnumMap[instance.omitIfNull],"),
    );
    expect(
      mainOutput,
      contains(r"'nullValEnum': ?_$NullValEnumEnumMap[instance.nullValEnum],"),
    );
    expect(mainOutput, contains(r"'patchState': _$AbcEnumMap[$value],"));
    expect(
      mainOutput,
      contains(
        r'static Object? state(Abc instance) => _$AbcEnumMap[instance];',
      ),
    );
    expect(
      dynamicOutput,
      contains(
        'static dynamic state(ObjEnum instance) => '
        r'_$ObjEnumEnumMap[instance];',
      ),
    );
    expect(mainOutput, contains(r"r'$1': _$AbcEnumMap[instance.record.$1],"));
    expect(
      mainOutput,
      contains(r"'named': _$AbcEnumMap[instance.record.named],"),
    );
    expect(
      mainOutput,
      contains(r"r'$1': _$AbcEnumMap[instance.nullableRecord!.$1]"),
    );
    expect(mainOutput, contains(r"r'$1': _$AbcEnumMap[e.$1]"));
    expect(
      mainOutput,
      contains(r'instance.boxNullable.toJson((value) => _$AbcEnumMap[value])'),
    );
    expect(
      mainOutput,
      contains(r'instance.boxDynamic.toJson((value) => _$AbcEnumMap[value])'),
    );

    // Non-nullable inference and non-nullable callback contexts must keep `!`
    // (issue #1145).
    expect(
      mainOutput,
      contains(r'instance.list.map((e) => _$AbcEnumMap[e]!).toList()'),
    );
    expect(
      mainOutput,
      contains(r'instance.nullableList.map((e) => _$AbcEnumMap[e]).toList()'),
    );
    expect(mainOutput, contains(r'MapEntry(_$AbcEnumMap[k]!, e)'));
    expect(
      mainOutput,
      contains(r'MapEntry(_$IntEnumEnumMap[k]!.toString(), e)'),
    );
    expect(mainOutput, contains(r'MapEntry(k, _$AbcEnumMap[e]!)'));
    expect(
      mainOutput,
      contains(
        "    'nestedList': instance.record.nestedList\n"
        r'        .map((e) => _$AbcEnumMap[e]!)'
        '\n        .toList(),',
      ),
    );
    expect(
      mainOutput,
      contains(r'instance.boxNonNull.toJson((value) => _$AbcEnumMap[value]!)'),
    );
    expect(
      mainOutput,
      contains(r'value.map((e) => _$AbcEnumMap[e]!).toList()'),
    );

    // Verify `dart analyze --fatal-infos` passes with
    // `unnecessary_null_checks`.
    final tempDir = Directory.systemTemp.createTempSync(
      'json_serializable_1515_',
    );
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final packageConfigUri = (await Isolate.packageConfig)!;
    final rawConfig =
        jsonDecode(File.fromUri(packageConfigUri).readAsStringSync())
            as Map<String, dynamic>;
    final packages = (rawConfig['packages'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(
          (pkg) => {
            ...pkg,
            'rootUri': packageConfigUri
                .resolve(pkg['rootUri'] as String)
                .toString(),
          },
        )
        .toList();
    Directory(p.join(tempDir.path, '.dart_tool')).createSync();
    File(
      p.join(tempDir.path, '.dart_tool', 'package_config.json'),
    ).writeAsStringSync(jsonEncode({...rawConfig, 'packages': packages}));

    File(p.join(tempDir.path, 'analysis_options.yaml')).writeAsStringSync('''
linter:
  rules:
    - unnecessary_null_checks
''');
    File(p.join(tempDir.path, 'sample.dart')).writeAsStringSync(source);
    File(p.join(tempDir.path, 'sample.g.dart')).writeAsStringSync('''
part of 'sample.dart';

$mainOutput

$dynamicOutput
''');

    final result = await Process.run(Platform.resolvedExecutable, [
      'analyze',
      '--fatal-infos',
      tempDir.path,
    ]);
    expect(
      result.exitCode,
      0,
      reason:
          'Expected zero diagnostics with unnecessary_null_checks enabled.\n'
          'stdout:\n${result.stdout}\nstderr:\n${result.stderr}',
    );
  });

  test(
    'EnumHelper and typeToCode fall back outside runWithTargetLibrary',
    () async {
      const source = r'''
enum SampleEnum { a, b }

class Holder {
  final SampleEnum value;
  Holder(this.value);
}
''';
      final reader = await initializeLibraryReader({
        'sample.dart': source,
      }, 'sample.dart');
      final enumType = reader.classes.single.fields.single.type;
      final addedMembers = <String>[];
      final context = _StubTypeHelperContext(addedMembers.add);

      final serialized = const EnumHelper().serialize(
        enumType,
        refer('instance.value'),
        context,
      );
      expect(serialized, isNotNull);
      expect(
        toCodeString(serialized).replaceAll(RegExp(r'\s+'), ''),
        r'_$SampleEnumEnumMap[instance.value]!',
      );
      expect(addedMembers, [
        '''const _\$SampleEnumEnumMap = {
  SampleEnum.a: 'a',  SampleEnum.b: 'b',
};''',
      ]);
      expect(typeToCode(enumType), 'SampleEnum');
      expect(typeToCode(enumType, forceNullable: true), 'SampleEnum?');
      expect(staticTargetTypeCode(enumType), 'SampleEnum');
    },
  );
}

class _StubTypeHelperContext implements TypeHelperContextWithConfig {
  final void Function(String) _addMember;

  _StubTypeHelperContext(this._addMember);

  @override
  void addMember(String memberContent) => _addMember(memberContent);

  @override
  ClassConfig get config => ClassConfig.defaults;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
