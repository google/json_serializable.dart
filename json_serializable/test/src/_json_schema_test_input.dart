// Copyright (c) 2018, the Dart project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:json_annotation/json_annotation.dart';
import 'package:source_gen_test/annotations.dart';

@ShouldGenerate(r'''
const _$JsonSchemaDocsTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'name': {'type': 'string', 'description': 'The name of the item'},
  },
  'required': ['name'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaDocsTest {
  /// The name of the item
  final String name;

  JsonSchemaDocsTest(this.name);
}

@ShouldGenerate(r'''
const _$JsonSchemaCollectionsTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'tags': {
      'type': 'array',
      'items': {'type': 'string'},
    },
    'metadata': {
      'type': 'object',
      'additionalProperties': {'type': 'integer'},
    },
  },
  'required': ['tags', 'metadata'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaCollectionsTest {
  final List<String> tags;
  final Map<String, int> metadata;

  JsonSchemaCollectionsTest(this.tags, this.metadata);
}

@ShouldGenerate(r'''
JsonSchemaDefaultsTest _$JsonSchemaDefaultsTestFromJson(
  Map<String, dynamic> json,
) => JsonSchemaDefaultsTest(
  (json['propAnnotatedDefaultValue'] as num?)?.toInt() ?? 42,
  propCtorDefaultValue: (json['propCtorDefaultValue'] as num?)?.toInt() ?? 42,
);

const _$JsonSchemaDefaultsTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'propAnnotatedDefaultValue': {'type': 'integer', 'default': 42},
    'propCtorDefaultValue': {
      'type': 'integer',
      'description': 'Default value is still required',
      'default': 42,
    },
  },
};
''')
@JsonSerializable(createJsonSchema: true, createToJson: false)
class JsonSchemaDefaultsTest {
  @JsonKey(defaultValue: 42)
  final int propAnnotatedDefaultValue;

  /// Default value is still required
  final int propCtorDefaultValue;

  JsonSchemaDefaultsTest(
    this.propAnnotatedDefaultValue, {
    this.propCtorDefaultValue = 42,
  });
}

@ShouldGenerate(r'''
JsonSchemaNullableTest _$JsonSchemaNullableTestFromJson(
  Map<String, dynamic> json,
) => JsonSchemaNullableTest(json['nullableStillRequired'] as String?);

const _$JsonSchemaNullableTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'nullableStillRequired': {
      'type': ['string', 'null'],
      'description': 'Nullable field is still required!',
    },
  },
  'required': ['nullableStillRequired'],
};
''')
@JsonSerializable(createJsonSchema: true, createToJson: false)
class JsonSchemaNullableTest {
  /// Nullable field is still required!
  final String? nullableStillRequired;

  JsonSchemaNullableTest(this.nullableStillRequired);
}

@ShouldGenerate(r'''
const _$JsonSchemaNestedTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'inner': {r'$ref': r'#/$defs/InnerClass'},
  },
  'required': ['inner'],
  r'$defs': {
    'InnerClass': {
      'type': 'object',
      'properties': {
        'value': {'type': 'integer'},
      },
      'required': ['value'],
    },
  },
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaNestedTest {
  final InnerClass inner;

  JsonSchemaNestedTest(this.inner);
}

@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class InnerClass {
  final int value;

  InnerClass(this.value);
}

@ShouldGenerate(r'''
const _$JsonSchemaNonCollectionTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'intField': {
      'type': ['integer', 'null'],
    },
    'doubleField': {
      'type': ['number', 'null'],
    },
    'numField': {
      'type': ['number', 'null'],
    },
    'boolField': {
      'type': ['boolean', 'null'],
    },
    'stringField': {
      'type': ['string', 'null'],
    },
    'dateTimeField': {
      'type': ['string', 'null'],
      'format': 'date-time',
    },
    'uriField': {
      'type': ['string', 'null'],
      'format': 'uri',
    },
    'bigIntField': {
      'type': ['integer', 'null'],
    },
  },
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaNonCollectionTest {
  final int? intField;
  final double? doubleField;
  final num? numField;
  final bool? boolField;
  final String? stringField;
  final DateTime? dateTimeField;
  final Uri? uriField;
  final BigInt? bigIntField;

  JsonSchemaNonCollectionTest({
    this.intField,
    this.doubleField,
    this.numField,
    this.boolField,
    this.stringField,
    this.dateTimeField,
    this.uriField,
    this.bigIntField,
  });
}

@ShouldGenerate(r'''
const _$JsonSchemaNullableNestedTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'inner': {
      'anyOf': [
        {r'$ref': r'#/$defs/InnerClass'},
        {'type': 'null'},
      ],
    },
    'category': {
      'enum': ['fruit', 'vegetable', 'grain', null],
    },
    'items': {
      'type': ['array', 'null'],
      'items': {
        'type': ['integer', 'null'],
      },
    },
    'values': {
      'type': 'object',
      'additionalProperties': {
        'type': ['string', 'null'],
      },
    },
    'nullableValue': {
      'enum': [null, 'known'],
      'description': 'Already encodes `null`, so `null` is not added again',
    },
  },
  'required': ['inner', 'category', 'items', 'values', 'nullableValue'],
  r'$defs': {
    'InnerClass': {
      'type': 'object',
      'properties': {
        'value': {'type': 'integer'},
      },
      'required': ['value'],
    },
  },
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaNullableNestedTest {
  final InnerClass? inner;
  final JsonSchemaCategory? category;
  final List<int?>? items;
  final Map<String, String?> values;

  /// Already encodes `null`, so `null` is not added again
  final JsonSchemaNullableValue? nullableValue;

  JsonSchemaNullableNestedTest(
    this.inner,
    this.category,
    this.items,
    this.values,
    this.nullableValue,
  );
}

@ShouldGenerate(r'''
const _$JsonSchemaDisallowNullValueTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'name': {'type': 'string'},
    'inner': {r'$ref': r'#/$defs/InnerClass'},
    'category': {
      'enum': ['fruit', 'vegetable', 'grain'],
    },
    'items': {
      'type': 'array',
      'items': {
        'type': ['integer', 'null'],
      },
      'description': 'Only the field rejects `null`, not its items',
    },
  },
  r'$defs': {
    'InnerClass': {
      'type': 'object',
      'properties': {
        'value': {'type': 'integer'},
      },
      'required': ['value'],
    },
  },
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaDisallowNullValueTest {
  @JsonKey(disallowNullValue: true)
  final String? name;

  @JsonKey(disallowNullValue: true)
  final InnerClass? inner;

  @JsonKey(disallowNullValue: true)
  final JsonSchemaCategory? category;

  /// Only the field rejects `null`, not its items
  @JsonKey(disallowNullValue: true)
  final List<int?>? items;

  JsonSchemaDisallowNullValueTest({
    this.name,
    this.inner,
    this.category,
    this.items,
  });
}

@ShouldGenerate(r'''
const _$JsonSchemaGetterTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'renamed_name': {'type': 'string'},
  },
  'required': ['renamed_name'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaGetterTest {
  @JsonKey(name: 'renamed_name')
  final String name;

  // This getter should NOT be in the schema
  int get length => name.length;

  JsonSchemaGetterTest(this.name);
}

@ShouldGenerate(r'''
const _$JsonSchemaRecursiveListTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'children': {
      'type': 'array',
      'items': {r'$ref': '#'},
    },
  },
  'required': ['children'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaRecursiveListTest {
  final List<JsonSchemaRecursiveListTest> children;

  JsonSchemaRecursiveListTest(this.children);
}

@ShouldGenerate(r'''
const _$JsonSchemaRecursiveListIssueJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'alternates': {
      'type': 'array',
      'items': {r'$ref': r'#/$defs/JsonSchemaRecursiveListIssueA'},
    },
  },
  'required': ['alternates'],
  r'$defs': {
    'JsonSchemaRecursiveListIssueA': {
      'type': 'object',
      'properties': {
        'children': {
          'type': 'array',
          'items': {r'$ref': r'#/$defs/JsonSchemaRecursiveListIssueA'},
        },
      },
      'required': ['children'],
    },
  },
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaRecursiveListIssue {
  final List<JsonSchemaRecursiveListIssueA> alternates;

  JsonSchemaRecursiveListIssue(this.alternates);
}

class JsonSchemaRecursiveListIssueA {
  final List<JsonSchemaRecursiveListIssueA> children;

  JsonSchemaRecursiveListIssueA(this.children);
}

enum JsonSchemaCategory { fruit, vegetable, grain }

enum JsonSchemaPriority {
  @JsonValue(1)
  low,
  @JsonValue(2)
  medium,
  @JsonValue(3)
  high,
}

enum JsonSchemaNullableValue {
  @JsonValue(null)
  unknown,
  @JsonValue('known')
  known,
}

@ShouldGenerate(r'''
const _$JsonSchemaEnumTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'category': {
      'enum': ['fruit', 'vegetable', 'grain'],
    },
    'categories': {
      'type': 'array',
      'items': {
        'enum': ['fruit', 'vegetable', 'grain'],
      },
    },
    'priority': {
      'enum': [1, 2, 3],
      'description': 'Encoded with `@JsonValue` overrides',
    },
    'nullableValue': {
      'enum': [null, 'known'],
      'description': '`@JsonValue(null)` is a valid member',
    },
    'priorityWithDefault': {
      'enum': [1, 2, 3],
      'description': 'Default uses the encoded value, respecting `@JsonValue`',
      'default': 2,
    },
  },
  'required': ['category', 'categories', 'priority', 'nullableValue'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaEnumTest {
  final JsonSchemaCategory category;
  final List<JsonSchemaCategory> categories;

  /// Encoded with `@JsonValue` overrides
  final JsonSchemaPriority priority;

  /// `@JsonValue(null)` is a valid member
  final JsonSchemaNullableValue nullableValue;

  /// Default uses the encoded value, respecting `@JsonValue`
  @JsonKey(defaultValue: JsonSchemaPriority.medium)
  final JsonSchemaPriority priorityWithDefault;

  JsonSchemaEnumTest(
    this.category,
    this.categories,
    this.priority,
    this.nullableValue,
    this.priorityWithDefault,
  );
}

@ShouldGenerate(r'''
const _$JsonSchemaAccessorDocsTestJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'viaAccessors': {
      'type': 'string',
      'description': 'Declared with a getter and setter',
    },
    'viaSetterDoc': {
      'type': 'string',
      'description': 'Documented only on the setter',
    },
    'bullets': {
      'type': 'string',
      'description': 'Options:\n\n* first\n* second',
    },
    'block': {'type': 'string', 'description': 'Block comment\n* item'},
    'inlineBlock': {'type': 'string', 'description': '*Important* field'},
  },
  'required': ['viaAccessors', 'viaSetterDoc'],
};
''')
@JsonSerializable(
  createJsonSchema: true,
  createFactory: false,
  createToJson: false,
)
class JsonSchemaAccessorDocsTest {
  String _viaAccessors = '';

  /// Declared with a getter and setter
  String get viaAccessors => _viaAccessors;

  set viaAccessors(String value) => _viaAccessors = value.trim();

  String _viaSetterDoc = '';

  String get viaSetterDoc => _viaSetterDoc;

  /// Documented only on the setter
  set viaSetterDoc(String value) => _viaSetterDoc = value.trim();

  /// Options:
  ///
  /// * first
  /// * second
  String bullets = '';

  // ignore: slash_for_doc_comments
  /**
   * Block comment
   * * item
   */
  String block = '';

  // ignore: slash_for_doc_comments
  /** *Important* field */
  String inlineBlock = '';
}
