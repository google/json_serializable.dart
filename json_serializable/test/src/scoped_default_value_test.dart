// Copyright (c) 2026, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:json_serializable/src/json_serializable_generator.dart';
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

const _imports = [
  "import 'dart:convert';",
  "import 'package:collection/collection.dart';",
  "import 'package:json_annotation/json_annotation.dart';",
  "import 'cross_base.dart';",
  "import 'prefixed_base.dart' as prefixed;",
];

const _auxFiles = {
  'cross_base.dart': r'''
class CrossBase {
  static const defaultVal = 'fromCrossBase';
  final String baseVal;
  const CrossBase({this.baseVal = defaultVal});
}
''',
  'prefixed_base.dart': r'''
const topVal = 'prefixedTop';

class PrefixedBase {
  static const defaultVal = 'fromPrefixedBase';
  final String baseVal;
  const PrefixedBase({this.baseVal = defaultVal});
}

class OtherPrefixed {
  static const kVal = 'otherPrefixed';
}
''',
};

const _preamble = r'''
const topLevelConst = 'top';
const shadowed = 'topShadowed';

enum SampleEnum { first, second }

class OtherDefaults {
  static const kVal = 'other';
}

// Collides with prefixed.PrefixedBase to verify prefixed lookup checks identity.
class PrefixedBase {}

class ConstBox {
  final int v;
  const ConstBox(this.v);
  factory ConstBox.fromJson(Map<String, dynamic> json) =>
      ConstBox((json['v'] as num).toInt());
  Map<String, dynamic> toJson() => <String, dynamic>{'v': v};

  @override
  bool operator ==(Object other) => other is ConstBox && other.v == v;

  @override
  int get hashCode => v.hashCode;
}

class NamedHelper {
  final String thing;
  const NamedHelper({required this.thing});
  const NamedHelper.thing(this.thing);
  factory NamedHelper.fromJson(Map<String, dynamic> json) =>
      NamedHelper(thing: json['thing'] as String);
  Map<String, dynamic> toJson() => <String, dynamic>{'thing': thing};

  @override
  bool operator ==(Object other) => other is NamedHelper && other.thing == thing;

  @override
  int get hashCode => thing.hashCode;
}

int Function(int) _fnFromJson(Object? _) => (int x) => x;
Object? _fnToJson(int Function(int) _) => null;

class SameLibBase {
  static const k = 'base';
  static const _priv = 'basePriv';
  final String fromBase;
  final String fromBasePriv;
  final String overridden;
  const SameLibBase({
    this.fromBase = k,
    this.fromBasePriv = _priv,
    this.overridden = k,
  });
}
''';

List<CodegenCase> _buildCases() => const <CodegenCase>[
  CodegenCase(
    id: 'issue946_scoped_static_defaults',
    elementName: 'ScopedStaticDefaults',
    declarations: r'''
@JsonSerializable()
class ScopedStaticDefaults {
  static const defaultValue = 'default';
  static const _privateDefault = 'secret';
  static const shadowed = 'classShadowed';
  static const thing = 'sameName';
  static const defaultKey = 'dynKey';
  static const defaultInt = 7;
  static const _privateInt = 3;
  static const defaultFlag = true;
  static const int? nullableInt = null;
  static const defaultIntList = [1, 2];
  static const length = 'len';
  static int defaultFn(int x) => x + 1;
  static T identity<T>(T x) => x;

  final String bare;
  final String priv;
  final String shadowField;
  final List<int> list;
  final List<int> controlFlowList;
  final Set<String> set;
  final Map<String, String> map;
  final (int, String) pair;
  final (int,) singleRec;
  final ({String thing}) namedRec;
  final List<(int,)> typedRecList;
  final ConstBox box;
  final NamedHelper namedHelper;
  final NamedHelper namedCtorHelper;
  final int propLen;
  final int parenPropLen;
  final int sameNamePropLen;
  final int exprSum;
  final int exprNeg;
  final int exprCond;
  final int exprIfNull;
  final bool exprIdentical;
  final String interpUnbraced;
  final String interpMulti;
  final String interpBraced;
  final String rawDollar;
  @JsonKey(fromJson: _fnFromJson, toJson: _fnToJson)
  final int Function(int) staticTearOff;
  @JsonKey(fromJson: _fnFromJson, toJson: _fnToJson)
  final int Function(int) genericTearOff;
  final String topLevel;
  final String alreadyQualified;
  final String otherClass;
  final String prefixedTop;
  final String prefixedClass;
  final SampleEnum enumVal;
  final Duration dur;
  final SampleEnum dotEnum;
  final Duration dotDur;
  final ConstBox dotCtor;
  final NamedHelper dotNamedCtor;

  const ScopedStaticDefaults({
    this.bare = defaultValue,
    this.priv = _privateDefault,
    this.shadowField = shadowed,
    this.list = const [defaultInt, _privateInt],
    this.controlFlowList = const [
      ...defaultIntList,
      if (defaultFlag) defaultInt else _privateInt,
      ?nullableInt,
    ],
    this.set = const {defaultValue},
    this.map = const {'a': defaultValue, defaultKey: _privateDefault},
    this.pair = (defaultInt, defaultValue),
    this.singleRec = const (defaultInt,),
    this.namedRec = const (thing: thing),
    this.typedRecList = const <(int,)>[const (defaultInt,)],
    this.box = const ConstBox(defaultInt),
    this.namedHelper = const NamedHelper(thing: thing),
    this.namedCtorHelper = const NamedHelper.thing(thing),
    this.propLen = defaultValue.length,
    this.parenPropLen = (defaultValue).length,
    this.sameNamePropLen = length.length,
    this.exprSum = defaultInt + _privateInt,
    this.exprNeg = -defaultInt,
    this.exprCond = defaultFlag ? defaultInt : _privateInt,
    this.exprIfNull = nullableInt ?? defaultInt,
    this.exprIdentical = identical(defaultInt, _privateInt),
    this.interpUnbraced = '$defaultValue',
    this.interpMulti = 'hi $defaultValue-$_privateDefault',
    this.interpBraced = '${defaultValue.length}',
    this.rawDollar = r'$defaultValue',
    this.staticTearOff = defaultFn,
    this.genericTearOff = identity<int>,
    this.topLevel = topLevelConst,
    this.alreadyQualified = ScopedStaticDefaults.defaultValue,
    this.otherClass = OtherDefaults.kVal,
    this.prefixedTop = prefixed.topVal,
    this.prefixedClass = prefixed.OtherPrefixed.kVal,
    this.enumVal = SampleEnum.first,
    this.dur = Duration.zero,
    this.dotEnum = .first,
    this.dotDur = .zero,
    this.dotCtor = const .new(defaultInt),
    this.dotNamedCtor = const .thing(thing),
  });

  factory ScopedStaticDefaults.fromJson(Map<String, dynamic> json) =>
      _$ScopedStaticDefaultsFromJson(json);
  Map<String, dynamic> toJson() => _$ScopedStaticDefaultsToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = ScopedStaticDefaults.fromJson(<String, dynamic>{});
const expected = ScopedStaticDefaults();
if (decoded.bare != 'default' ||
    decoded.priv != 'secret' ||
    decoded.shadowField != 'classShadowed' ||
    !const ListEquality<int>().equals(decoded.list, const [7, 3]) ||
    !const ListEquality<int>().equals(
      decoded.controlFlowList,
      const [1, 2, 7],
    ) ||
    !const SetEquality<String>().equals(decoded.set, const {'default'}) ||
    !const MapEquality<String, String>().equals(
      decoded.map,
      const {'a': 'default', 'dynKey': 'secret'},
    ) ||
    decoded.pair != (7, 'default') ||
    !identical(decoded.singleRec, const (7,)) ||
    !identical(decoded.namedRec, const (thing: 'sameName')) ||
    !identical(decoded.typedRecList, const <(int,)>[const (7,)]) ||
    decoded.box != const ConstBox(7) ||
    decoded.namedHelper != const NamedHelper(thing: 'sameName') ||
    decoded.namedCtorHelper != const NamedHelper.thing('sameName') ||
    decoded.propLen != 7 ||
    decoded.parenPropLen != 7 ||
    decoded.sameNamePropLen != 3 ||
    decoded.exprSum != 10 ||
    decoded.exprNeg != -7 ||
    decoded.exprCond != 7 ||
    decoded.exprIfNull != 7 ||
    decoded.exprIdentical != false ||
    decoded.interpUnbraced != 'default' ||
    decoded.interpMulti != 'hi default-secret' ||
    decoded.interpBraced != '7' ||
    decoded.rawDollar != r'$defaultValue' ||
    decoded.staticTearOff(4) != 5 ||
    decoded.genericTearOff(9) != 9 ||
    decoded.topLevel != 'top' ||
    decoded.alreadyQualified != 'default' ||
    decoded.otherClass != 'other' ||
    decoded.prefixedTop != 'prefixedTop' ||
    decoded.prefixedClass != 'otherPrefixed' ||
    decoded.enumVal != SampleEnum.first ||
    decoded.dur != Duration.zero ||
    decoded.dotEnum != SampleEnum.first ||
    decoded.dotDur != Duration.zero ||
    decoded.dotCtor != const ConstBox(7) ||
    decoded.dotNamedCtor != const NamedHelper.thing('sameName') ||
    decoded.bare != expected.bare) {
  throw StateError('Unexpected decoded defaults: ${decoded.toJson()}');
}
''',
  ),
  CodegenCase(
    id: 'issue946_checked_any_map_and_schema',
    elementName: 'ScopedCheckedAndSchema',
    declarations: r'''
@JsonSerializable(checked: true, anyMap: true, createJsonSchema: true)
class ScopedCheckedAndSchema {
  static const defaultThing = 'checkedDefault';
  static const empty = ScopedCheckedAndSchema._();
  static const schema = _$ScopedCheckedAndSchemaJsonSchema;
  final String thing;
  final SampleEnum dotEnum;
  final ScopedCheckedAndSchema? self;
  const ScopedCheckedAndSchema._()
    : thing = defaultThing,
      dotEnum = .first,
      self = null;
  const ScopedCheckedAndSchema({
    this.thing = defaultThing,
    this.dotEnum = .first,
    this.self = .empty,
  });
  factory ScopedCheckedAndSchema.fromJson(Map json) =>
      _$ScopedCheckedAndSchemaFromJson(json);
  Map<String, dynamic> toJson() => _$ScopedCheckedAndSchemaToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = ScopedCheckedAndSchema.fromJson(<Object?, Object?>{});
if (decoded.thing != 'checkedDefault' ||
    decoded.dotEnum != SampleEnum.first ||
    !identical(decoded.self, ScopedCheckedAndSchema.empty)) {
  throw StateError('Unexpected checked defaults: ${decoded.toJson()}');
}
final props =
    ScopedCheckedAndSchema.schema['properties'] as Map<String, Object?>;
final thingSchema = props['thing'] as Map<String, Object?>;
if (thingSchema['default'] != 'checkedDefault') {
  throw StateError('Unexpected schema default: $thingSchema');
}
''',
  ),
  CodegenCase(
    id: 'issue946_factory_constructor_static_default',
    elementName: 'FactoryScopedDefault',
    declarations: r'''
@JsonSerializable(constructor: 'named')
class FactoryScopedDefault {
  static const defaultVal = 'fromFactory';
  final String val;
  const FactoryScopedDefault._(this.val);
  factory FactoryScopedDefault.named({String val = defaultVal}) =>
      FactoryScopedDefault._(val);
  factory FactoryScopedDefault.fromJson(Map<String, dynamic> json) =>
      _$FactoryScopedDefaultFromJson(json);
  Map<String, dynamic> toJson() => _$FactoryScopedDefaultToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = FactoryScopedDefault.fromJson(<String, dynamic>{});
if (decoded.val != 'fromFactory') {
  throw StateError('Expected fromFactory, got ${decoded.val}');
}
''',
  ),
  CodegenCase(
    id: 'issue946_generic_class_static_default',
    elementName: 'ScopedGeneric',
    declarations: r'''
@JsonSerializable(genericArgumentFactories: true)
class ScopedGeneric<T> {
  static const defaultTag = 'gen';
  static const _privateCount = 3;
  final T value;
  final String tag;
  final int count;
  const ScopedGeneric(
    this.value, {
    this.tag = defaultTag,
    this.count = _privateCount,
  });
  factory ScopedGeneric.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => _$ScopedGenericFromJson(json, fromJsonT);
  Map<String, dynamic> toJson(Object? Function(T value) toJsonT) =>
      _$ScopedGenericToJson(this, toJsonT);
}
''',
    runtimeCheck: r'''
final decoded = ScopedGeneric<int>.fromJson(
  <String, dynamic>{'value': 10},
  (v) => (v as num).toInt(),
);
if (decoded.value != 10 || decoded.tag != 'gen' || decoded.count != 3) {
  throw StateError('Unexpected generic defaults');
}
''',
  ),
  CodegenCase(
    id: 'issue946_private_class_static_default',
    elementName: '_PrivateScopedClass',
    declarations: r'''
@JsonSerializable()
class _PrivateScopedClass {
  static const defaultVal = 'pub';
  static const _privVal = 'priv';
  final String a;
  final String b;
  const _PrivateScopedClass({this.a = defaultVal, this.b = _privVal});
  factory _PrivateScopedClass.fromJson(Map<String, dynamic> json) =>
      _$PrivateScopedClassFromJson(json);
  Map<String, dynamic> toJson() => _$PrivateScopedClassToJson(this);
}

Map<String, dynamic> decodePrivateScopedDefaults() =>
    _PrivateScopedClass.fromJson(<String, dynamic>{}).toJson();
''',
    runtimeCheck: r'''
final json = decodePrivateScopedDefaults();
if (json['a'] != 'pub' || json['b'] != 'priv') {
  throw StateError('Unexpected private class defaults: $json');
}
''',
  ),
  CodegenCase(
    id: 'issue946_same_lib_super_static_default',
    elementName: 'SameLibSub',
    declarations: r'''
@JsonSerializable()
class SameLibSub extends SameLibBase {
  static const k = 'sub';
  const SameLibSub({
    super.fromBase,
    super.fromBasePriv,
    super.overridden = k,
  });
  factory SameLibSub.fromJson(Map<String, dynamic> json) =>
      _$SameLibSubFromJson(json);
  Map<String, dynamic> toJson() => _$SameLibSubToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = SameLibSub.fromJson(<String, dynamic>{});
if (decoded.fromBase != 'base' ||
    decoded.fromBasePriv != 'basePriv' ||
    decoded.overridden != 'sub') {
  throw StateError('Unexpected super defaults: ${decoded.toJson()}');
}
''',
  ),
  CodegenCase(
    id: 'issue946_cross_lib_unprefixed_super_default',
    elementName: 'CrossLibUnprefixedSub',
    declarations: r'''
@JsonSerializable()
class CrossLibUnprefixedSub extends CrossBase {
  const CrossLibUnprefixedSub({super.baseVal});
  factory CrossLibUnprefixedSub.fromJson(Map<String, dynamic> json) =>
      _$CrossLibUnprefixedSubFromJson(json);
  Map<String, dynamic> toJson() => _$CrossLibUnprefixedSubToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = CrossLibUnprefixedSub.fromJson(<String, dynamic>{});
if (decoded.baseVal != 'fromCrossBase') {
  throw StateError('Unexpected cross-lib super default: ${decoded.baseVal}');
}
''',
  ),
  CodegenCase(
    id: 'issue946_cross_lib_prefixed_super_default',
    elementName: 'CrossLibPrefixedSub',
    declarations: r'''
@JsonSerializable()
class CrossLibPrefixedSub extends prefixed.PrefixedBase {
  const CrossLibPrefixedSub({super.baseVal});
  factory CrossLibPrefixedSub.fromJson(Map<String, dynamic> json) =>
      _$CrossLibPrefixedSubFromJson(json);
  Map<String, dynamic> toJson() => _$CrossLibPrefixedSubToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = CrossLibPrefixedSub.fromJson(<String, dynamic>{});
if (decoded.baseVal != 'fromPrefixedBase') {
  throw StateError(
    'Unexpected prefixed cross-lib super default: ${decoded.baseVal}',
  );
}
''',
  ),
];

void main() {
  test('qualifies class-scoped static defaults at compile & runtime', () async {
    final cases = _buildCases();
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: _imports,
      preamble: _preamble,
      auxiliaryFiles: _auxFiles,
      cases: cases,
    );

    expect(report.issues, isEmpty, reason: formatCodegenBatchReport(report));
    expect(report.passedCases, report.totalCases);
  });

  test('issue #946 exact repro emits qualified class member', () async {
    final reader = await initializeLibraryReader({
      'repro.dart': r'''
import 'package:json_annotation/json_annotation.dart';

@JsonSerializable()
class Test {
  static const defaultValue = 'default';

  final String thing;
  Test({this.thing = defaultValue});
}
''',
    }, 'repro.dart');

    final output = await generateForElement(
      JsonSerializableGenerator(),
      reader,
      'Test',
    );

    expect(
      output,
      contains("thing: json['thing'] as String? ?? Test.defaultValue"),
    );
  });

  test(
    'resolves prefixed super static defaults across library summaries',
    () async {
      final reader = await initializeLibraryReader({
        'base.dart': r'''
class SummaryBase {
  static const defaultLabel = 'fromBase';
  final String label;
  const SummaryBase({this.label = defaultLabel});
}
''',
        'sub.dart': r'''
import 'package:json_annotation/json_annotation.dart';
import 'base.dart' as base_lib;

class SummaryBase {}

@JsonSerializable()
class SummarySub extends base_lib.SummaryBase {
  const SummarySub({super.label});
}
''',
      }, 'sub.dart');

      final output = await generateForElement(
        JsonSerializableGenerator(),
        reader,
        'SummarySub',
      );

      expect(
        output,
        contains(
          "label: json['label'] as String? ?? "
          'base_lib.SummaryBase.defaultLabel',
        ),
      );
    },
  );
}
