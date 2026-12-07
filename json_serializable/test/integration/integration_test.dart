// Copyright (c) 2015, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:json_annotation/json_annotation.dart';
import 'package:test/test.dart';

import '../test_utils.dart';
import 'converter_examples.dart';
import 'create_per_field_to_json_example.dart';
import 'field_map_example.dart';
import 'json_enum_example.dart';
import 'json_keys_example.dart' as js_keys;
import 'json_test_common.dart' show Category, Platform, StatusCode;
import 'json_test_example.dart';
import 'prefixed_json_annotation_example.dart';
import 'schema_example.dart';

Matcher _throwsArgumentError(Object matcher) =>
    throwsA(isArgumentError.having((e) => e.message, 'message', matcher));

void main() {
  group('Person', () {
    void roundTripPerson(Person p) {
      roundTripObject(p, Person.fromJson);
    }

    test('now', () {
      roundTripPerson(
        Person(
          'a',
          'b',
          Category.charmed,
          middleName: 'c',
          dateOfBirth: DateTime.now(),
        ),
      );
    });

    test('now toUtc', () {
      roundTripPerson(
        Person(
          'a',
          'b',
          Category.bottom,
          middleName: 'c',
          dateOfBirth: DateTime.now().toUtc(),
        ),
      );
    });

    test('empty json', () {
      final person = Person.fromJson({
        'firstName': 'a',
        'lastName': 'b',
        '\$house': 'top',
      });
      expect(person.dateOfBirth, isNull);
      roundTripPerson(person);
    });

    test('enum map', () {
      final person = Person('', '', Category.bottom)
        ..houseMap = {'bob': Category.strange}
        ..categoryCounts = {Category.strange: 1};
      expect(person.dateOfBirth, isNull);
      roundTripPerson(person);
    });
  });

  group('Order', () {
    void roundTripOrder(Order p) {
      roundTripObject(p, Order.fromJson);
    }

    test('null', () {
      roundTripOrder(
        Order.custom(Category.charmed)..statusCode = StatusCode.success,
      );
    });

    test('empty', () {
      roundTripOrder(
        Order.custom(Category.strange, const [])
          ..statusCode = StatusCode.success
          ..count = 0
          ..isRushed = false,
      );
    });

    test('simple', () {
      roundTripOrder(
        Order.custom(Category.top, <Item>[
            Item(24)
              ..itemNumber = 42
              ..saleDates = [DateTime.now()],
          ])
          ..statusCode = StatusCode.success
          ..count = 42
          ..isRushed = true,
      );
    });

    test('almost empty json', () {
      final order = Order.fromJson({'category': 'not_discovered_yet'});
      expect(order.items, isEmpty);
      expect(order.category, Category.notDiscoveredYet);
      expect(
        order.statusCode,
        StatusCode.success,
        reason: 'success is the default on an unset value',
      );
      roundTripOrder(order);
    });

    test('required, but missing enum value fails', () {
      expect(
        () => Person.fromJson({'firstName': 'a', 'lastName': 'b'}),
        _throwsArgumentError(
          'A value must be provided. Supported values: '
          'top, bottom, strange, charmed, up, down, not_discovered_yet',
        ),
      );
    });

    test('mismatched enum value fails', () {
      expect(
        () => Order.fromJson({'category': 'weird'}),
        _throwsArgumentError(
          '`weird` is not one of the supported values: '
          'top, bottom, strange, charmed, up, down, not_discovered_yet',
        ),
      );
    });

    test('platform', () {
      final order = Order.custom(Category.charmed)
        ..statusCode = StatusCode.success
        ..platform = Platform.undefined
        ..altPlatforms = {'u': Platform.undefined, 'f': Platform.foo};

      roundTripOrder(order);
    });

    test('homepage', () {
      final order = Order.custom(Category.charmed)
        ..platform = Platform.undefined
        ..statusCode = StatusCode.success
        ..altPlatforms = {'u': Platform.undefined, 'f': Platform.foo}
        ..homepage = Uri.parse('https://dart.dev');

      roundTripOrder(order);
    });

    test('statusCode', () {
      final order = Order.fromJson({
        'category': 'not_discovered_yet',
        'status_code': 404,
      });
      expect(order.statusCode, StatusCode.notFound);
      roundTripOrder(order);
    });

    test('statusCode "500" - weird', () {
      final order = Order.fromJson({
        'category': 'not_discovered_yet',
        'status_code': '500',
      });
      expect(order.statusCode, StatusCode.weird);
      roundTripOrder(order);
    });

    test('statusCode `500` - unknown', () {
      final order = Order.fromJson({
        'category': 'not_discovered_yet',
        'status_code': 500,
      });
      expect(order.statusCode, StatusCode.unknown);
      roundTripOrder(order);
    });

    test('duration toJson', () {
      final order = Order.custom(Category.notDiscoveredYet)
        ..statusCode = StatusCode.success
        ..duration = const Duration(
          days: 2,
          hours: 4,
          minutes: 54,
          seconds: 33,
          milliseconds: 23,
          microseconds: 12,
        );
      expect(order.toJson()['duration'], equals(190473023012));
      roundTripOrder(order);
    });

    test('duration fromJson', () {
      final order = Order.fromJson({
        'category': 'not_discovered_yet',
        'duration': 190473023012,
      });
      expect(
        order.duration,
        equals(
          const Duration(
            days: 2,
            hours: 4,
            minutes: 54,
            seconds: 33,
            milliseconds: 23,
            microseconds: 12,
          ),
        ),
      );
      roundTripOrder(order);
    });
  });

  group('Item', () {
    void roundTripItem(Item p) {
      roundTripObject(p, Item.fromJson);
    }

    test('empty json', () {
      final item = Item.fromJson({});
      expect(item.saleDates, isNull);
      roundTripItem(item);

      expect(
        item.toJson().keys,
        orderedEquals(['price', 'saleDates', 'rates', 'geoPoint']),
        reason: 'Omits null `itemNumber`',
      );
    });

    test('set itemNumber - with custom JSON key', () {
      final item = Item.fromJson({'item-number': 42});
      expect(item.itemNumber, 42);
      roundTripItem(item);

      expect(
        item.toJson().keys,
        orderedEquals([
          'price',
          'item-number',
          'saleDates',
          'rates',
          'geoPoint',
        ]),
        reason: 'Includes non-null `itemNumber` - with custom key',
      );
    });
  });

  group('Numbers', () {
    void roundTripNumber(Numbers p) {
      roundTripObject(p, Numbers.fromJson);
    }

    test('simple', () {
      roundTripNumber(
        Numbers()
          ..nums = [0, 0.0]
          ..doubles = [0.0]
          ..nnDoubles = [0.0]
          ..ints = [0]
          ..duration = const Duration(seconds: 1)
          ..date = DateTime.now(),
      );
    });

    test('custom DateTime', () {
      final instance = Numbers()
        ..date = DateTime.fromMillisecondsSinceEpoch(42);
      final json = instance.toJson();
      expect(json, containsPair('date', 42000));
    });

    test('support ints as doubles', () {
      final value = {
        'doubles': [0, 0.0],
        'nnDoubles': [0, 0.0],
        'doubleAsString': 3,
      };

      final output = roundTripObject(Numbers.fromJson(value), Numbers.fromJson);
      expect(output.doubleAsString, 3.0.toString());
    });

    test('support doubles as ints', () {
      final value = {
        'ints': [3, 3.0, 3.14, 0],
      };

      final output = roundTripObject(Numbers.fromJson(value), Numbers.fromJson);

      // NOTE: all of the double values are truncated
      expect(output.ints, [3, 3, 3, 0]);
    });
  });

  test('MapKeyVariety', () {
    final instance = MapKeyVariety()
      ..bigIntMap = {BigInt.from(1): 1}
      ..dateTimeIntMap = {DateTime.parse('2018-01-01'): 2}
      ..intIntMap = {3: 3}
      ..uriIntMap = {Uri.parse('https://example.com'): 4};

    roundTripObject(instance, MapKeyVariety.fromJson);
  });

  group('MapValueVariety', () {
    test('Map<String, double>', () {
      const value = {
        'stringDoubleMap': {'double': 1.0, 'int': 1},
      };

      final object = MapValueVariety.fromJson(value);
      final encoded = loudEncode(object);

      expect(
        encoded,
        loudEncode({
          'stringDoubleMap': {
            'double': 1.0,
            // Note! Encoded as a double on output!
            'int': 1.0,
          },
          'stringIntMap': null,
          'stringNumMap': null,
          'stringRecordMap': null,
        }),
      );

      final object2 = MapValueVariety.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(loudEncode(object2), encoded);
    });

    test('Map<String, int>', () {
      const value = {
        'stringDoubleMap': null,
        'stringIntMap': {'int': 1},
        'stringNumMap': null,
        'stringRecordMap': null,
      };

      final object = MapValueVariety.fromJson(value);
      final encoded = loudEncode(object);

      expect(encoded, loudEncode(value));

      final object2 = MapValueVariety.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(loudEncode(object2), encoded);
    });

    test('Map<String, num>', () {
      const value = {
        'stringDoubleMap': null,
        'stringIntMap': null,
        'stringNumMap': {'double': 1.0, 'int': 1},
        'stringRecordMap': null,
      };

      final object = MapValueVariety.fromJson(value);
      final encoded = loudEncode(object);

      expect(encoded, loudEncode(value));

      final object2 = MapValueVariety.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(loudEncode(object2), encoded);
    });

    test('Map<String, Record>', () {
      const value = {
        'stringDoubleMap': null,
        'stringIntMap': null,
        'stringNumMap': null,
        'stringRecordMap': {
          'key': {r'$1': 1, r'$2': 'string', 'truth': false},
        },
      };

      final object = MapValueVariety.fromJson(value);
      final encoded = loudEncode(object);

      expect(encoded, loudEncode(value));

      final object2 = MapValueVariety.fromJson(
        jsonDecode(encoded) as Map<String, Object?>,
      );
      expect(loudEncode(object2), encoded);
    });
  });

  test('UnknownEnumValue', () {
    final instance = UnknownEnumValue.fromJson({
      'enumValue': 'nope',
      'enumIterable': ['nope'],
      'enumList': ['nope'],
      'enumSet': ['nope'],
    });

    expect(instance.enumValue, Category.notDiscoveredYet);
    expect(instance.enumIterable, [Category.notDiscoveredYet]);
    expect(instance.enumList, [Category.notDiscoveredYet]);
    expect(instance.enumSet, [Category.notDiscoveredYet]);
  });

  test('PrivateConstructor', () {
    final value = PrivateConstructor('test');

    roundTripObject(value, PrivateConstructor.fromJson);
  });

  test('enum helpers', () {
    expect(standAloneEnumValues, ['a', 'b', 'g', 'd']);
    expect(dayTypeEnumValues, ['no-good', 'rotten', 'very-bad']);
  });

  test('serializing a non-nullable enum as a key in a map should produce a '
      'non-nullable string key', () {
    final cls = Issue1145RegressionA(
      status: {Issue1145RegressionEnum.gamma: true},
    );
    // Due to issue 1145 this resulted in Map<String?, dynamic>
    expect(cls.toJson()['status'], const TypeMatcher<Map<String, dynamic>>());
  });

  test('serializing a nullable enum in a list should produce a list with'
      ' nullable entries', () {
    final cls = Issue1145RegressionB(status: [Issue1145RegressionEnum.gamma]);
    // Issue 1145 should not have affected nullable enums
    expect(cls.toJson()['status'], const TypeMatcher<List<String?>>());
  });

  test('unknown as null for enum', () {
    expect(
      () => Issue559Regression.fromJson({}).status,
      throwsA(isA<MissingRequiredKeysException>()),
    );
    expect(
      () => Issue559Regression.fromJson({'status': null}).status,
      throwsA(isA<DisallowedNullValueException>()),
    );
    expect(
      Issue559Regression.fromJson({'status': 'gamma'}).status,
      Issue559RegressionEnum.gamma,
    );
    expect(Issue559Regression.fromJson({'status': 'bob'}).status, isNull);
  });

  test(r'_$ModelFieldMap', () {
    expect(modelFieldMap, {'firstName': 'first-name', 'lastName': 'LAST_NAME'});
  });

  test(
    r'Generates _$PrivateModelFieldMap instead of __$PrivateModelFieldMap',
    () {
      expect(privateModelFieldMap, {'fullName': 'full-name'});
    },
  );

  test(r'_$ModelPerFieldToJson', () {
    expect(ModelPerFieldToJson.firstName('foo'), 'foo');

    expect(ModelPerFieldToJson.enumValue(EnumValue.first), '1');
    expect(ModelPerFieldToJson.enumValue(EnumValue.second), 'second');

    expect(ModelPerFieldToJson.nested(Nested('foo')), {'value': 'foo'});
    expect(ModelPerFieldToJson.nested(null), null);
    expect(ModelPerFieldToJson.nestedExcludeIfNull(Nested('foo')), {
      'value': 'foo',
    });
    expect(ModelPerFieldToJson.nestedExcludeIfNull(null), null);
    expect(ModelPerFieldToJson.nestedGeneric(GenericFactory(42, {'key': 21})), {
      'value': 42,
      'map': {'key': 21},
    });
  });

  test(r'_$GenericFactoryPerFieldToJson', () {
    expect(
      GenericFactoryPerFieldToJson.value<int>(42, (value) => '$value'),
      '42',
    );
    expect(GenericFactoryPerFieldToJson.value<String>('42', int.tryParse), 42);

    expect(
      GenericFactoryPerFieldToJson.map<int>({'foo': 21}, (value) => '$value'),
      {'foo': '21'},
    );
    expect(
      GenericFactoryPerFieldToJson.map<String>({'key': '42'}, int.tryParse),
      {'key': 42},
    );
  });

  group('classes with converters', () {
    Issue1202RegressionClass roundTripIssue1202RegressionClass(int value) {
      final instance = Issue1202RegressionClass(
        normalNullableValue: value,
        notNullableValueWithConverter: value,
        notNullableValueWithNullableConverter: value,
        value: Issue1202RegressionEnum.normalValue,
        valueWithFunctions: value,
        valueWithNullableFunctions: value,
      );
      return roundTripObject(instance, Issue1202RegressionClass.fromJson);
    }

    test('With default values', () {
      final thing = roundTripIssue1202RegressionClass(42);

      expect(thing.toJson(), {
        'valueWithFunctions': '42',
        'notNullableValueWithConverter': '42',
        'value': 42,
        'normalNullableValue': 42,
      });
    });

    test('With non-default values', () {
      final thing = roundTripIssue1202RegressionClass(43);

      expect(thing.toJson(), {
        'valueWithFunctions': '43',
        'notNullableValueWithConverter': '43',
        'value': 42,
        'normalNullableValue': 43,
        'notNullableValueWithNullableConverter': '43',
        'valueWithNullableFunctions': '43',
      });
    });

    test('enum with null value', () {
      final instance = Issue1202RegressionClass(
        normalNullableValue: 42,
        notNullableValueWithConverter: 42,
        notNullableValueWithNullableConverter: 42,
        value: Issue1202RegressionEnum.nullValue,
        valueWithFunctions: 42,
        valueWithNullableFunctions: 42,
      );

      expect(instance.toJson(), {
        'valueWithFunctions': '42',
        'notNullableValueWithConverter': '42',
        'normalNullableValue': 42,
      });
    });
  });

  test('Issue1226Regression', () {
    final instance = Issue1226Regression(durationType: null);
    expect(instance.toJson(), isEmpty);
  });

  test('Regression1229', () {
    final instance = Regression1229();
    expect(instance.toJson(), isEmpty);
  });

  test('value field index fun', () {
    expect(enumValueFieldIndexValues, [0, 701, 2]);
  });

  test('ModelJsonKeys', () {
    expect(js_keys.keys, {'first-name', 'LAST_NAME'});
  });

  test('nested schema matches standalone schema', () {
    final definitions = SchemaExample.schema[r'$defs'] as Map<String, dynamic>;
    final nestedSchemaFromExample = definitions['ComprehensiveNested'];
    final standaloneSchema = Map<String, dynamic>.from(
      ComprehensiveNested.schema,
    )..remove(r'$schema');
    expect(nestedSchemaFromExample, standaloneSchema);
  });

  group('prefixed json_annotation imports', () {
    test('PrefixedCheckedModel round-trip and validation', () {
      final model = PrefixedCheckedModel.fromJson({
        'name': 'alpha',
        'status': 'active',
        'unknownAsNullStatus': 'not_defined',
        'enumList': ['active', 'unknown', null],
        'mutableNote': 'note',
      });
      expect(model.name, 'alpha');
      expect(model.status, PrefixedStatus.active);
      expect(model.unknownAsNullStatus, isNull);
      expect(model.enumList, [PrefixedStatus.active, null, null]);
      expect(model.mutableNote, 'note');
      expect(model.toJson(), {
        'name': 'alpha',
        'status': 'active',
        'unknownAsNullStatus': null,
        'enumList': ['active', null, null],
        'mutableNote': 'note',
      });

      Matcher checkedWith<T>() => throwsA(
        isA<CheckedFromJsonException>().having(
          (e) => e.innerError,
          'innerError',
          isA<T>(),
        ),
      );
      expect(
        () => PrefixedCheckedModel.fromJson({'status': 'active'}),
        checkedWith<MissingRequiredKeysException>(),
      );
      expect(
        () => PrefixedCheckedModel.fromJson({'name': null, 'status': 'active'}),
        checkedWith<DisallowedNullValueException>(),
      );
      expect(
        () => PrefixedCheckedModel.fromJson({
          'name': 'alpha',
          'status': 'active',
          'extra': 1,
        }),
        checkedWith<UnrecognizedKeysException>(),
      );
    });

    test('PrefixedUncheckedModel round-trip and validation', () {
      final model = PrefixedUncheckedModel.fromJson({
        'name': 'beta',
        'status': 'paused',
        'unknownAsNullStatus': 'bogus',
      });
      expect(model.name, 'beta');
      expect(model.status, PrefixedStatus.paused);
      expect(model.unknownAsNullStatus, isNull);
      expect(
        () => PrefixedUncheckedModel.fromJson({'status': 'paused'}),
        throwsA(isA<MissingRequiredKeysException>()),
      );
      expect(
        () =>
            PrefixedUncheckedModel.fromJson({'name': null, 'status': 'paused'}),
        throwsA(isA<DisallowedNullValueException>()),
      );
      expect(
        () => PrefixedUncheckedModel.fromJson({
          'name': 'beta',
          'status': 'paused',
          'extra': true,
        }),
        throwsA(isA<UnrecognizedKeysException>()),
      );
    });
  });
}
