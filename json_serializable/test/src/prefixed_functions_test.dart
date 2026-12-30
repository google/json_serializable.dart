// Copyright (c) 2026, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('vm')
library;

import 'package:json_serializable/src/json_serializable_generator.dart';
import 'package:source_gen_test/source_gen_test.dart';
import 'package:test/test.dart';

const _helpers = r'''
import 'package:json_annotation/json_annotation.dart';

int parseInt(Object? value) => int.parse(value as String);
String writeInt(int value) => '$value';
Object? readUnderscored(Map json, String key) => json['_$key'];
int defaultInt() => 42;
int shadowedParse(Object? value) => int.parse(value as String);

class Statics {
  static int parse(Object? value) => int.parse(value as String);
  static String write(int value) => '$value';
  static Object? read(Map json, String key) => json['_$key'];
  static int fallback() => 7;

  static const converter = BoxConverter(10);
}

class Box {
  final int value;
  Box(this.value);
}

class BoxConverter implements JsonConverter<Box, int> {
  final int offset;
  const BoxConverter(this.offset);

  @override
  Box fromJson(int json) => Box(json - offset);

  @override
  int toJson(Box object) => object.value + offset;
}

const boxConverter = BoxConverter(100);

class ListConverter<T> implements JsonConverter<T, List<Object?>> {
  const ListConverter();

  @override
  T fromJson(List<Object?> json) => json.single as T;

  @override
  List<Object?> toJson(T object) => [object];
}

class ZeroArgConverter extends BoxConverter {
  const ZeroArgConverter() : super(1);
}

class ConstBox {
  final int value;
  const ConstBox([this.value = 9]);
  const factory ConstBox.fixed(int value) = _FixedBox;
  factory ConstBox.fromJson(int json) => ConstBox(json);
  int toJson() => value;
}

class _FixedBox extends ConstBox {
  const _FixedBox(int value) : super(value);
}

enum Color { red, green }

class Decode<T> implements JsonConverter<List<T>, List<Object?>> {
  const Decode.named(this.tag, this.tags, {required this.options});

  final String tag;
  final Set<Color> tags;
  final Map<Color, List<ConstBox>> options;

  @override
  List<T> fromJson(List<Object?> json) {
    if (tags.isNotEmpty || tag != json.first ||
        options[Color.green]!.single.value != json[1]) {
      throw StateError('Invalid converter arguments');
    }
    return json.skip(2).cast<T>().toList();
  }

  @override
  List<Object?> toJson(List<T> object) =>
      [tag, options[Color.green]!.single.value, ...object];
}

int unbox(ConstBox value) => value.value;

class ListCodec<T> implements JsonConverter<List<T>?, int?> {
  const ListCodec(this.decode, this.encode);
  final T Function(int) decode;
  final int Function(T) encode;

  @override
  List<T>? fromJson(int? json) => json == null ? null : [decode(json)];

  @override
  int? toJson(List<T>? object) => object == null ? null : encode(object.single);
}

class BoxCodec implements JsonConverter<Box, String> {
  const BoxCodec(this.read, this.write, {required this.config});

  final int Function(Object?) read;
  final String Function(int) write;
  final (bool, {double scale, int? offset}) config;

  @override
  Box fromJson(String json) =>
      Box(config.$1 ? read(json) + (config.offset ?? 0) : 0);

  @override
  String toJson(Box object) => write((object.value * config.scale).toInt());
}
''';

const _base = r'''
import 'package:json_annotation/json_annotation.dart';

import 'helpers.dart' as other;

class PrefixedBase {
  @JsonKey(
    fromJson: other.parseInt,
    toJson: other.writeInt,
    readValue: other.readUnderscored,
    defaultValue: other.defaultInt,
  )
  int topLevel = 0;

  @JsonKey(
    fromJson: other.Statics.parse,
    toJson: other.Statics.write,
    readValue: other.Statics.read,
    defaultValue: other.Statics.fallback,
  )
  int static = 0;

  @other.boxConverter
  other.Box? box;
}

int _privateParse(Object? value) => int.parse(value as String);
String _privateWrite(int value) => '$value';

Object? _privateRead(Map json, String key) => json[key];
int _privateDefault() => 0;
const _privateConverter = other.BoxConverter(0);

class _PrivateListConverter<T> extends other.ListConverter<T> {
  const _PrivateListConverter();
}

class PrivateDeclarationsBase<T> {
  @JsonKey(
    fromJson: _privateParse,
    toJson: _privateWrite,
    readValue: _privateRead,
    defaultValue: _privateDefault,
  )
  int value = 0;

  @_privateConverter
  other.Box? box;

  @_PrivateListConverter()
  T? generic;
}

class PrivateFromJsonBase {
  @JsonKey(fromJson: _privateParse, toJson: other.writeInt)
  int value = 0;
}
''';

const _imports = [
  "import 'package:collection/collection.dart';",
  "import 'package:json_annotation/json_annotation.dart';",
  "import 'base.dart';",
  "import 'helpers.dart' as h;",
  "import 'presets.dart' as presets show Box, boxConverter;",
];

const _checkEquals = r'''
void checkEquals(Object? actual, Object? expected) {
  if (!const DeepCollectionEquality().equals(actual, expected)) {
    throw StateError('Expected $expected, got $actual');
  }
}
''';

const _preamble =
    '$_checkEquals'
    r'''

int shadowedParse(Object? value) => -1;

int _privateParse(Object? value) => int.parse(value as String) * 2;
String _privateWrite(int value) => 'local $value';
Object? _privateRead(Map json, String key) => json['local_$key'];
int _privateDefault() => 5;
const _privateConverter = h.BoxConverter(1000);

class _PrivateListConverter<T> implements JsonConverter<T, List<Object?>> {
  const _PrivateListConverter();

  @override
  T fromJson(List<Object?> json) => json.last as T;

  @override
  List<Object?> toJson(T object) => ['local', object];
}
''';

const _cases = [
  CodegenCase(
    id: 'top_level',
    elementName: 'TopLevel',
    declarations: r'''
@JsonSerializable()
class TopLevel {
  @JsonKey(
    fromJson: h.parseInt,
    toJson: h.writeInt,
    readValue: h.readUnderscored,
    defaultValue: h.defaultInt,
  )
  final int a;
  TopLevel(this.a);
  factory TopLevel.fromJson(Map<String, dynamic> json) =>
      _$TopLevelFromJson(json);
  Map<String, dynamic> toJson() => _$TopLevelToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals(TopLevel.fromJson({'_a': '1'}).a, 1);
checkEquals(TopLevel.fromJson({}).a, 42);
checkEquals(TopLevel(1).toJson(), {'a': '1'});
''',
  ),
  CodegenCase(
    id: 'static_method',
    elementName: 'StaticMethod',
    declarations: r'''
@JsonSerializable()
class StaticMethod {
  @JsonKey(
    fromJson: h.Statics.parse,
    toJson: h.Statics.write,
    readValue: h.Statics.read,
    defaultValue: h.Statics.fallback,
  )
  final int a;
  StaticMethod(this.a);
  factory StaticMethod.fromJson(Map<String, dynamic> json) =>
      _$StaticMethodFromJson(json);
  Map<String, dynamic> toJson() => _$StaticMethodToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals(StaticMethod.fromJson({'_a': '1'}).a, 1);
checkEquals(StaticMethod.fromJson({}).a, 7);
checkEquals(StaticMethod(1).toJson(), {'a': '1'});
''',
  ),
  CodegenCase(
    id: 'checked',
    elementName: 'Checked',
    declarations: r'''
@JsonSerializable(checked: true)
class Checked {
  @JsonKey(
    fromJson: h.parseInt,
    toJson: h.writeInt,
    readValue: h.readUnderscored,
    defaultValue: h.defaultInt,
  )
  final int viaConstructor;
  @JsonKey(
    fromJson: h.Statics.parse,
    toJson: h.Statics.write,
    readValue: h.Statics.read,
    defaultValue: h.Statics.fallback,
  )
  int viaSetter = 0;
  Checked(this.viaConstructor);
  factory Checked.fromJson(Map<String, dynamic> json) =>
      _$CheckedFromJson(json);
  Map<String, dynamic> toJson() => _$CheckedToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = Checked.fromJson({'_viaConstructor': '1', '_viaSetter': '2'});
checkEquals(decoded.toJson(), {'viaConstructor': '1', 'viaSetter': '2'});
final defaults = Checked.fromJson({});
checkEquals(defaults.toJson(), {'viaConstructor': '42', 'viaSetter': '7'});
''',
  ),
  CodegenCase(
    id: 'inherited',
    elementName: 'Inherited',
    declarations: r'''
@JsonSerializable()
class Inherited extends PrefixedBase {
  Inherited();
  factory Inherited.fromJson(Map<String, dynamic> json) =>
      _$InheritedFromJson(json);
  Map<String, dynamic> toJson() => _$InheritedToJson(this);
}
''',
    runtimeCheck: r'''
final decoded =
    Inherited.fromJson({'_topLevel': '1', '_static': '2', 'box': 103});
checkEquals(decoded.box?.value, 3);
checkEquals(decoded.toJson(), {'topLevel': '1', 'static': '2', 'box': 103});
''',
  ),
  CodegenCase(
    id: 'inherited_checked',
    elementName: 'InheritedChecked',
    declarations: r'''
@JsonSerializable(checked: true)
class InheritedChecked extends PrefixedBase {
  InheritedChecked();
  factory InheritedChecked.fromJson(Map<String, dynamic> json) =>
      _$InheritedCheckedFromJson(json);
  Map<String, dynamic> toJson() => _$InheritedCheckedToJson(this);
}
''',
    runtimeCheck: r'''
final decoded =
    InheritedChecked.fromJson({'_topLevel': '1', '_static': '2', 'box': 103});
checkEquals(decoded.box?.value, 3);
checkEquals(decoded.toJson(), {'topLevel': '1', 'static': '2', 'box': 103});
''',
  ),
  CodegenCase(
    id: 'converter_constant',
    elementName: 'ConverterConstant',
    declarations: r'''
@JsonSerializable()
class ConverterConstant {
  @h.boxConverter
  final h.Box topLevel;
  @h.boxConverter
  final h.Box? nullable;
  @h.Statics.converter
  final h.Box static;
  ConverterConstant(this.topLevel, this.nullable, this.static);
  factory ConverterConstant.fromJson(Map<String, dynamic> json) =>
      _$ConverterConstantFromJson(json);
  Map<String, dynamic> toJson() => _$ConverterConstantToJson(this);
}
''',
    runtimeCheck: r'''
final decoded =
    ConverterConstant.fromJson({'topLevel': 101, 'nullable': 102, 'static': 13});
checkEquals(decoded.topLevel.value, 1);
checkEquals(decoded.nullable?.value, 2);
checkEquals(decoded.static.value, 3);
checkEquals(decoded.toJson(), {'topLevel': 101, 'nullable': 102, 'static': 13});
''',
  ),
  CodegenCase(
    id: 'converter_arguments',
    elementName: 'ConverterArguments',
    declarations: r'''
typedef BoxListCodec = h.ListCodec<h.ConstBox>;

@JsonSerializable(converters: [h.Statics.converter, presets.boxConverter])
class ConverterArguments<T> {
  // ignore: inference_failure_on_instance_creation
  @h.Decode.named('<', <h.Color>{}, options: {
    h.Color.green: [h.ConstBox.fixed(2)],
  })
  final List<T> values;

  @h.Decode<int>.named('int', <h.Color>{}, options: {
    h.Color.green: [h.ConstBox(3)],
  })
  final List<int> numbers;

  // The '<' and collection type arguments belong to the arguments.
  // ignore: inference_failure_on_instance_creation
  @h.Decode.named('<', <h.Color>{}, options: {})
  final List<dynamic> plain;

  @h.BoxCodec(h.parseInt, h.Statics.write,
      config: (true, scale: 2.0, offset: null))
  final h.Box parsed;

  final h.Box preset;
  final presets.Box importedPreset;

  @h.ListCodec<h.ConstBox>(h.ConstBox.fromJson, h.unbox)
  final List<h.ConstBox>? boxed;
  @h.ListCodec(h.ConstBox.fromJson, h.unbox)
  final List<h.ConstBox>? inferred;
  @BoxListCodec(h.ConstBox.fromJson, h.unbox)
  final List<h.ConstBox>? aliased;

  ConverterArguments(this.values, this.numbers, this.plain, this.parsed,
      this.preset, this.importedPreset, this.boxed, this.inferred, this.aliased);

  factory ConverterArguments.fromJson(Map<String, dynamic> json) =>
      _$ConverterArgumentsFromJson(json);
  Map<String, dynamic> toJson() => _$ConverterArgumentsToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = ConverterArguments<String>.fromJson({
  'values': ['<', 2, 'hello'],
  'numbers': ['int', 3, 4],
  'plain': [1, 2],
  'parsed': '5',
  'preset': 17,
  'importedPreset': 201,
  'boxed': 4,
  'inferred': 8,
  'aliased': 9,
});
checkEquals(decoded.values, ['hello']);
checkEquals(decoded.numbers, [4]);
checkEquals(decoded.plain, [1, 2]);
checkEquals(decoded.parsed.value, 5);
checkEquals(decoded.preset.value, 7);
checkEquals(decoded.importedPreset.value, 101);
checkEquals(decoded.boxed?.single.value, 4);
checkEquals(decoded.toJson(), {
  'values': ['<', 2, 'hello'],
  'numbers': ['int', 3, 4],
  'plain': [1, 2],
  'parsed': '10',
  'preset': 17,
  'importedPreset': 201,
  'boxed': 4,
  'inferred': 8,
  'aliased': 9,
});
''',
  ),
  CodegenCase(
    id: 'generic_converter',
    elementName: 'GenericConverter',
    declarations: r'''
@JsonSerializable()
// ignore: inference_failure_on_instance_creation
@h.ListConverter()
class GenericConverter<T> {
  final T value;
  final T? nullable;
  GenericConverter(this.value, this.nullable);
  factory GenericConverter.fromJson(Map<String, dynamic> json) =>
      _$GenericConverterFromJson(json);
  Map<String, dynamic> toJson() => _$GenericConverterToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = GenericConverter<int>.fromJson({'value': [1], 'nullable': [2]});
checkEquals(decoded.value, 1);
checkEquals(decoded.nullable, 2);
checkEquals(decoded.toJson(), {'value': [1], 'nullable': [2]});
''',
  ),
  CodegenCase(
    id: 'const_constructor_default',
    elementName: 'ConstConstructorDefault',
    declarations: r'''
@JsonSerializable(createToJson: false)
class ConstConstructorDefault {
  @JsonKey(defaultValue: h.ConstBox.new)
  final h.ConstBox a;
  ConstConstructorDefault(this.a);
  factory ConstConstructorDefault.fromJson(Map<String, dynamic> json) =>
      _$ConstConstructorDefaultFromJson(json);
}
''',
    runtimeCheck: r'''
checkEquals(ConstConstructorDefault.fromJson({'a': 1}).a.value, 1);
checkEquals(
  identical(ConstConstructorDefault.fromJson({}).a, const h.ConstBox()),
  true,
);
''',
  ),
  CodegenCase(
    id: 'same_name_in_annotated_library',
    elementName: 'SameName',
    declarations: r'''
@JsonSerializable(createToJson: false)
class SameName {
  @JsonKey(fromJson: h.shadowedParse)
  final int prefixed;
  @JsonKey(fromJson: shadowedParse)
  final int local;
  SameName(this.prefixed, this.local);
  factory SameName.fromJson(Map<String, dynamic> json) =>
      _$SameNameFromJson(json);
}
''',
    runtimeCheck: r'''
final decoded = SameName.fromJson({'prefixed': '1', 'local': '1'});
checkEquals(decoded.prefixed, 1);
checkEquals(decoded.local, -1);
''',
  ),
  CodegenCase(
    id: 'unreachable_same_name',
    elementName: 'UnreachableSameName',
    declarations: r'''
@JsonSerializable()
class UnreachableSameName<T> extends PrivateDeclarationsBase<T> {
  UnreachableSameName();
  factory UnreachableSameName.fromJson(Map<String, dynamic> json) =>
      _$UnreachableSameNameFromJson(json);
  Map<String, dynamic> toJson() => _$UnreachableSameNameToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = UnreachableSameName<int>.fromJson({
  'local_value': '1',
  'box': 1003,
  'generic': [0, 4],
});
checkEquals(decoded.value, 2);
checkEquals(decoded.box?.value, 3);
checkEquals(decoded.generic, 4);
checkEquals(decoded.toJson(), {
  'value': 'local 2',
  'box': 1003,
  'generic': ['local', 4],
});
checkEquals(UnreachableSameName<int>.fromJson({}).value, 5);
''',
  ),
  CodegenCase(
    id: 'unreachable_unused',
    elementName: 'UnreachableUnused',
    declarations: r'''
@JsonSerializable(createFactory: false)
class UnreachableUnused extends PrivateFromJsonBase {
  Map<String, dynamic> toJson() => _$UnreachableUnusedToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals((UnreachableUnused()..value = 1).toJson(), {'value': '1'});
''',
  ),
];

const _localNames = ['json', 'instance', 'v', 'val', 'e', 'k', 'value'];

CodegenCase _hiddenPrefix(
  String prefix,
  String elementName,
  String annotation, {
  String type = 'int',
  String options = '',
}) => CodegenCase(
  id: elementName,
  elementName: elementName,
  declarations:
      '''
@JsonSerializable($options)
class $elementName {
  $annotation
  final $type a;
  $elementName(this.a);
}
''',
  expectedError: 'the import prefix `$prefix` has the same name as',
);

final _hiddenPrefixCases = [
  _hiddenPrefix(
    'json',
    'HiddenConverterArgument',
    '@v.BoxCodec(json.parseInt, v.Statics.write, '
        'config: (true, scale: 1.0, offset: null))',
    type: 'v.Box',
  ),
  _hiddenPrefix('json', 'JsonFrom', '@JsonKey(fromJson: json.parseInt)'),
  _hiddenPrefix(
    'json',
    'JsonDefault',
    '@JsonKey(defaultValue: json.defaultInt)',
  ),
  _hiddenPrefix('json', 'JsonRead', '@JsonKey(readValue: json.Statics.read)'),
  _hiddenPrefix(
    'json',
    'JsonConverterConstant',
    '@json.boxConverter',
    type: 'json.Box',
  ),
  _hiddenPrefix(
    'instance',
    'InstanceTo',
    '@JsonKey(toJson: instance.writeInt)',
  ),
  _hiddenPrefix(
    'instance',
    'InstanceConverterConstant',
    '@instance.boxConverter',
    type: 'instance.Box',
  ),
  _hiddenPrefix(
    'v',
    'CheckedFrom',
    '@JsonKey(fromJson: v.parseInt)',
    options: 'checked: true',
  ),
  _hiddenPrefix(
    'val',
    'CheckedRead',
    '@JsonKey(readValue: val.readUnderscored)',
    options: 'checked: true',
  ),
  _hiddenPrefix(
    'json',
    'JsonConstConstructorDefault',
    '@JsonKey(defaultValue: json.ConstBox.new)',
    type: 'json.ConstBox',
  ),
  _hiddenPrefix(
    'json',
    'JsonConverterClass',
    '@json.ZeroArgConverter()',
    type: 'json.Box',
  ),
  _hiddenPrefix(
    'json',
    'JsonGenericConverterClass',
    '@json.ListConverter<json.Box>()',
    type: 'json.Box',
  ),
  _hiddenPrefix(
    'json',
    'JsonUnknownEnumValue',
    '@JsonKey(unknownEnumValue: json.Color.red)',
    type: 'json.Color',
  ),
  _hiddenPrefix(
    'v',
    'CheckedUnknownEnumValue',
    '@JsonKey(unknownEnumValue: v.Color.red)',
    type: 'List<v.Color>',
    options: 'checked: true',
  ),
  const CodegenCase(
    id: 'unused_unknown_enum_value',
    elementName: 'UnusedUnknownEnumValue',
    declarations: r'''
@JsonSerializable(createToJson: false)
class UnusedUnknownEnumValue {
  @JsonKey(unknownEnumValue: json.Color.red, fromJson: parse)
  final json.Color a;
  UnusedUnknownEnumValue(this.a);
  factory UnusedUnknownEnumValue.fromJson(Map<String, dynamic> json) =>
      _$UnusedUnknownEnumValueFromJson(json);
  static json.Color parse(Object? value) => json.Color.green;
}
''',
    runtimeCheck: r'''
checkEquals(UnusedUnknownEnumValue.fromJson({'a': ''}).a, json.Color.green);
''',
  ),
  const CodegenCase(
    id: 'nested_converter',
    elementName: 'NestedConverter',
    declarations: r'''
@JsonSerializable()
class NestedConverter {
  @value.boxConverter
  final List<value.Box> a;
  NestedConverter(this.a);
  factory NestedConverter.fromJson(Map<String, dynamic> json) =>
      _$NestedConverterFromJson(json);
  Map<String, dynamic> toJson() => _$NestedConverterToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals(NestedConverter.fromJson({'a': [102]}).a.single.value, 2);
checkEquals(NestedConverter([value.Box(2)]).toJson(), {'a': [102]});
''',
  ),
  const CodegenCase(
    id: 'collection_converter_arguments',
    elementName: 'CollectionArguments',
    declarations: r'''
@JsonSerializable()
class CollectionArguments {
  @v.BoxCodec(e.parseInt, k.Statics.write,
      config: (true, scale: 2.0, offset: null))
  final List<v.Box> items;
  @v.BoxCodec(k.parseInt, e.Statics.write,
      config: (true, scale: 3.0, offset: null))
  final Map<String, v.Box> entries;
  CollectionArguments(this.items, this.entries);
  factory CollectionArguments.fromJson(Map<String, dynamic> json) =>
      _$CollectionArgumentsFromJson(json);
  Map<String, dynamic> toJson() => _$CollectionArgumentsToJson(this);
}
''',
    runtimeCheck: r'''
final decoded = CollectionArguments.fromJson({
  'items': ['5'],
  'entries': {'a': '4'},
});
checkEquals(decoded.toJson(), {
  'items': ['10'],
  'entries': {'a': '12'},
});
''',
  ),
  const CodegenCase(
    id: 'nested_converter_tear_off',
    elementName: 'NestedConverterTearOff',
    declarations: r'''
@JsonSerializable(createFactory: false)
class NestedConverterTearOff {
  @e.boxConverter
  final List<e.Box> a;
  NestedConverterTearOff(this.a);
  Map<String, dynamic> toJson() => _$NestedConverterTearOffToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals(NestedConverterTearOff([e.Box(2)]).toJson(), {'a': [102]});
''',
  ),
  const CodegenCase(
    id: 'to_json_only',
    elementName: 'ToJsonOnly',
    declarations: r'''
@JsonSerializable(createFactory: false)
class ToJsonOnly {
  @JsonKey(
    fromJson: json.parseInt,
    toJson: json.writeInt,
    readValue: json.readUnderscored,
    defaultValue: json.defaultInt,
  )
  final int a;
  @json.boxConverter
  final json.Box b;
  ToJsonOnly(this.a, this.b);
  Map<String, dynamic> toJson() => _$ToJsonOnlyToJson(this);
}
''',
    runtimeCheck: r'''
checkEquals(ToJsonOnly(1, json.Box(2)).toJson(), {'a': '1', 'b': 102});
''',
  ),
  const CodegenCase(
    id: 'from_json_only',
    elementName: 'FromJsonOnly',
    declarations: r'''
@JsonSerializable(createToJson: false)
class FromJsonOnly {
  @JsonKey(
    fromJson: instance.parseInt,
    toJson: instance.writeInt,
    defaultValue: v.defaultInt,
  )
  final int a;
  @e.boxConverter
  final e.Box b;
  FromJsonOnly(this.a, this.b);
  factory FromJsonOnly.fromJson(Map<String, dynamic> json) =>
      _$FromJsonOnlyFromJson(json);
}
''',
    runtimeCheck: r'''
checkEquals(FromJsonOnly.fromJson({'a': '1', 'b': 102}).a, 1);
checkEquals(FromJsonOnly.fromJson({'b': 102}).a, 42);
checkEquals(FromJsonOnly.fromJson({'b': 102}).b.value, 2);
''',
  ),
  const CodegenCase(
    id: 'checked_read_value',
    elementName: 'CheckedReadValue',
    declarations: r'''
@JsonSerializable(checked: true, createToJson: false)
class CheckedReadValue {
  @JsonKey(readValue: v.readUnderscored)
  final int a;
  CheckedReadValue(this.a);
  factory CheckedReadValue.fromJson(Map<String, dynamic> json) =>
      _$CheckedReadValueFromJson(json);
}
''',
    runtimeCheck: r'''
checkEquals(CheckedReadValue.fromJson({'_a': 1}).a, 1);
''',
  ),
];

void main() {
  test('prefixes hidden by names in the generated code', () async {
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: [
        "import 'package:collection/collection.dart';",
        "import 'package:json_annotation/json_annotation.dart';",
        for (final name in _localNames) "import '$name.dart' as $name;",
      ],
      preamble: _checkEquals,
      auxiliaryFiles: {for (final name in _localNames) '$name.dart': _helpers},
      cases: _hiddenPrefixCases,
    );
    expect(report.issues, isEmpty);
    expect(report.passedCases, _hiddenPrefixCases.length);
  });

  test('functions and constants imported with a prefix', () async {
    final report = await verifyGeneratorBatch(
      generator: JsonSerializableGenerator(),
      imports: _imports,
      preamble: _preamble,
      auxiliaryFiles: const {
        'helpers.dart': _helpers,
        'base.dart': _base,
        'presets.dart': _helpers,
      },
      cases: _cases,
    );
    expect(report.issues, isEmpty);
    expect(report.passedCases, _cases.length);
  });
}
