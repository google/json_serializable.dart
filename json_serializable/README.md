<!-- This content is generated. See tool/readme/readme_template.md -->
[![Pub Package](https://img.shields.io/pub/v/json_serializable.svg)](https://pub.dev/packages/json_serializable)

Provides [Dart Build System] builders for handling JSON.

The builders generate code when they find members annotated with classes defined
in [package:json_annotation].

- To generate to/from JSON code for a class, annotate it with
  [`JsonSerializable`]. You can provide arguments to [`JsonSerializable`] to
  configure the generated code. You can also customize individual fields by
  annotating them with [`JsonKey`] and providing custom arguments. See the
  table below for details on the [annotation values](#annotation-values).

- To generate a Dart field with the contents of a file containing JSON, use the
  [`JsonLiteral`] annotation.

## Setup

To configure your project for the latest released version of
`json_serializable`, see the [example].

## Example

Given a library `example.dart` with an `Person` class annotated with
[`JsonSerializable`]:

```dart
import 'package:json_annotation/json_annotation.dart';

part 'example.g.dart';

@JsonSerializable(createJsonSchema: true)
class Person {
  final String firstName, lastName;

  final DateTime? dateOfBirth;

  Person({required this.firstName, required this.lastName, this.dateOfBirth});

  /// Connect the generated [_$PersonFromJson] function to the `fromJson`
  /// factory.
  factory Person.fromJson(Map<String, dynamic> json) => _$PersonFromJson(json);

  /// Connect the generated [_$PersonToJson] function to the `toJson` method.
  Map<String, dynamic> toJson() => _$PersonToJson(this);

  /// The JSON Schema for this class.
  static const jsonSchema = _$PersonJsonSchema;
}
```

Building creates the corresponding part `example.g.dart`:

```dart
part of 'example.dart';

Person _$PersonFromJson(Map<String, dynamic> json) => Person(
  firstName: json['firstName'] as String,
  lastName: json['lastName'] as String,
  dateOfBirth: json['dateOfBirth'] == null
      ? null
      : DateTime.parse(json['dateOfBirth'] as String),
);

Map<String, dynamic> _$PersonToJson(Person instance) => <String, dynamic>{
  'firstName': instance.firstName,
  'lastName': instance.lastName,
  'dateOfBirth': instance.dateOfBirth?.toIso8601String(),
};

const _$PersonJsonSchema = {
  r'$schema': 'https://json-schema.org/draft/2020-12/schema',
  'type': 'object',
  'properties': {
    'firstName': {'type': 'string'},
    'lastName': {'type': 'string'},
    'dateOfBirth': {'type': 'string', 'format': 'date-time'},
  },
  'required': ['firstName', 'lastName'],
};
```

# Running the code generator

Once you have added the annotations to your code you then need to run the code
generator to generate the missing `.g.dart` generated dart files.

Run `dart run build_runner build` in the package directory.

# Annotation values

The only annotation required to use this package is [`JsonSerializable`]. When
applied to a class (in a correctly configured package), `toJson` and `fromJson`
code will be generated when you build. There are three ways to control how code
is generated:

1. Setting properties on [`JsonKey`] annotating the target field.
1. Set properties on [`JsonSerializable`] annotating the target type.
1. Add configuration to `build.yaml` – [see below](#build-configuration).

Every [`JsonSerializable`] field is configurable via `build.yaml`. If you find
you want all or most of your classes with the same configuration, it may be
easier to specify values once in the YAML file. Values set explicitly on
[`JsonSerializable`] take precedence over settings in `build.yaml`.

There is some overlap between settings on [`JsonKey`] and
[`JsonSerializable`]. In these cases, the property on [`JsonKey`] takes
precedence over any value set on [`JsonSerializable`].

<!-- TODO: add an example! -->

## Enums

Annotate `enum` types with [`JsonEnum`] (new in `json_annotation` 4.2.0) to:

1. Specify the default rename logic for each enum value using `fieldRename`. For
   instance, use `fieldRename: FieldRename.kebab` to encode `enum` value
   `noGood` as `"no-good"`.
1. Force the generation of the `enum` helpers, even if the `enum` is not
   referenced in code. This is an edge scenario, but useful for some.

Annotate `enum` values with [`JsonValue`] to specify the encoded value to map
to target `enum` entries. Values can be of type [`String`] or [`int`].

```dart
enum StatusCode {
  @JsonValue(200)
  success,
  @JsonValue(301)
  movedPermanently,
  @JsonValue(302)
  found,
  @JsonValue(500)
  internalServerError,
}
```

If you are annotating an
[enhanced enum](https://dart.dev/guides/language/language-tour#declaring-enhanced-enums),
you can use [`JsonEnum.valueField`] to specify the field to use for the
serialized value.

```dart
@JsonEnum(valueField: 'code')
enum StatusCodeEnhanced {
  success(200),
  movedPermanently(301),
  found(302),
  internalServerError(500);

  const StatusCodeEnhanced(this.code);
  final int code;
}
```

To rename the values of every `enum`, set `enum_field_rename` in `build.yaml` –
[see below](#build-configuration). It applies to every `enum` that is used in
the generated code of your package, also if the `enum` is from another package.
[`JsonValue`], a `valueField` on [`JsonEnum`], and a `fieldRename` other than
`FieldRename.none` take precedence.

To use the names of the values without a change for one `enum`, annotate it with
`@JsonEnum(valueField: 'name')`. If the `enum` declares its own `name`, use
[`JsonValue`] on each value instead.

The output of `createJsonSchema` can't include the `enum_field_rename` option of
another package. If you nest a class from a package that sets it, set the
`fieldRename` of the `enum` in that package.

# Supported types

Out of the box, `json_serializable` supports many common types in the
[dart:core](https://api.dart.dev/dart-core/dart-core-library.html)
library: 
[`BigInt`], [`bool`], [`DateTime`], [`double`], [`Duration`], [`Enum`], [`int`],
[`Iterable`], [`List`], [`Map`], [`num`], [`Object`], [`Record`], [`Set`],
[`String`], [`Uri`]

The collection types –
[`Iterable`], [`List`], [`Map`], [`Record`], [`Set`]
– can contain values of all the above types.

For [`Map`], the key value must be one of
[`BigInt`], [`DateTime`], [`Enum`], [`int`], [`Object`], [`String`], [`Uri`]

## `int` and `double` fields

JSON has a single number type, so a value decoded for an `int` field may
arrive as a Dart `double` – for example `42.0` or `1e5`, or any number that
crossed untyped JS interop on `dart2wasm`. To accept these, generated code
decodes `int` fields with `(json['field'] as num).toInt()` and `double` fields
with `(json['field'] as num).toDouble()`.

Because `double.toInt()` truncates toward zero and clamps out-of-range values,
this is more permissive than `json['field'] as int`:

- A non-integral value is truncated: `1.9` decodes to `1`, and `-1.9` to `-1`.
- On native platforms, a value outside the 64-bit range is clamped: `1e26`
  decodes to `9223372036854775807`.
- On the web, numbers are JavaScript numbers: large values are not clamped,
  and integers beyond ±2<sup>53</sup> lose precision when parsed.

If you need strict validation – for example rejecting `1.9` or out-of-range
values – provide your own conversion with [`JsonKey.fromJson`] or a
[`JsonConverter`] (see
[Custom types and custom encoding](#custom-types-and-custom-encoding)):

```dart
@JsonSerializable()
class Sample5 {
  Sample5(this.value);

  factory Sample5.fromJson(Map<String, dynamic> json) =>
      _$Sample5FromJson(json);

  // Rejects non-integral and out-of-range values instead of truncating or
  // clamping them.
  @JsonKey(fromJson: _strictInt)
  final int value;

  Map<String, dynamic> toJson() => _$Sample5ToJson(this);

  static int _strictInt(Object? value) {
    if (value is int) return value;
    if (value is double &&
        value == value.truncateToDouble() &&
        value >= -9223372036854775808.0 &&
        value < 9223372036854775808.0) {
      return value.toInt();
    }
    throw ArgumentError.value(value, 'value', 'Not an integer');
  }
}
```

On `dart2js`, `value is int` is also true for integral values beyond
±2<sup>53</sup> (such as `1e26`); add a bound of `±9007199254740991` if the
check must reject them on the web too.

# Custom types and custom encoding

If you want to use types that are not supported out-of-the-box or if you want to
customize the encoding/decoding of any type, you have a few options.

1. If you own/control the desired type, add a `fromJson` constructor and/or a
   `toJson()` function to the type. Note: while you can use `json_serializable`
   for these types, you don't have to! The generator code only looks for these
   methods. It doesn't care how they were created.

    ```dart
    @JsonSerializable()
    class Sample1 {
      Sample1(this.value);

      factory Sample1.fromJson(Map<String, dynamic> json) =>
          _$Sample1FromJson(json);

      // Sample2 is NOT annotated with @JsonSerializable(), but that's okay
      // The class has a `fromJson` constructor and a `toJson` method, which is
      // all that is required.
      final Sample2 value;

      Map<String, dynamic> toJson() => _$Sample1ToJson(this);
    }

    class Sample2 {
      Sample2(this.value);

      // The convention is for `fromJson` to take a single parameter of type
      // `Map<String, dynamic>` but any JSON-compatible type is allowed.
      factory Sample2.fromJson(int value) => Sample2(value);
      final int value;

      // The convention is for `toJson` to take return a type of
      // `Map<String, dynamic>` but any JSON-compatible type is allowed.
      int toJson() => value;
    }
    ```

1. Use the [`JsonKey.toJson`] and [`JsonKey.fromJson`] properties to specify
   custom conversions on the annotated field. The functions specified must be
   top-level or static. See the documentation of these properties for details.

    ```dart
    @JsonSerializable()
    class Sample3 {
      Sample3(this.value);

      factory Sample3.fromJson(Map<String, dynamic> json) =>
          _$Sample3FromJson(json);

      @JsonKey(toJson: _toJson, fromJson: _fromJson)
      final DateTime value;

      Map<String, dynamic> toJson() => _$Sample3ToJson(this);

      static int _toJson(DateTime value) => value.millisecondsSinceEpoch;
      static DateTime _fromJson(int value) =>
          DateTime.fromMillisecondsSinceEpoch(value);
    }
    ```

1. Create an implementation of [`JsonConverter`] and annotate either the
   corresponding field or the containing class. [`JsonConverter`] is convenient
   if you want to use the same conversion logic on many fields. It also allows
   you to support a type within collections. Check out
   [these examples](https://github.com/google/json_serializable.dart/blob/master/example/lib/json_converter_example.dart).

    ```dart
    @JsonSerializable()
    class Sample4 {
      Sample4(this.value);

      factory Sample4.fromJson(Map<String, dynamic> json) =>
          _$Sample4FromJson(json);

      @EpochDateTimeConverter()
      final DateTime value;

      Map<String, dynamic> toJson() => _$Sample4ToJson(this);
    }

    class EpochDateTimeConverter implements JsonConverter<DateTime, int> {
      const EpochDateTimeConverter();

      @override
      DateTime fromJson(int json) => DateTime.fromMillisecondsSinceEpoch(json);

      @override
      int toJson(DateTime object) => object.millisecondsSinceEpoch;
    }
    ```

# JSON Schema Generation

You can generate [JSON Schema](https://json-schema.org/) definitions for your annotated classes. This is useful for validation, documentation, or defining APIs.

To enable this feature, set `createJsonSchema: true` on the [`JsonSerializable`] annotation:

```dart
@JsonSerializable(createJsonSchema: true)
class Person {
  // ...
  /// The JSON Schema for this class.
  static const jsonSchema = _$PersonJsonSchema;
}
```

The generator will create a `static const` field named `_$ClassNameJsonSchema` containing the schema as a `Map<String, dynamic>`.

Key features of the generated schema:
*   **Separation of Concerns:** The schema generation logic is handled by a dedicated `JsonSchemaGenerator`.
*   **Idiomatic Dart:** The output uses single quotes (`'`) for string literals.
*   **Type Mapping:**
    *   [`int`] maps to `integer`.
    *   [`DateTime`] maps to `string` with `format: date-time`.
    *   [`List`]/[`Set`] map to `array`.
    *   [`Map`] maps to `object`.
    *   Nested objects use `$ref` to reference their schema definitions.
*   **Documentation:** Comments (`///`) on fields are included as `description` fields in the schema.
*   **Defaults:** `defaultValue` from [`JsonKey`] is reflected in the schema.

See the [Example](#example) above for a complete code sample.

# Build configuration

Aside from setting arguments on the associated annotation classes, you can also
configure code generation by setting values in `build.yaml`.

```yaml
targets:
  $default:
    builders:
      json_serializable:
        options:
          # Options configure how source code is generated for every
          # `@JsonSerializable`-annotated class in the package.
          #
          # The default value for each is listed.
          any_map: false
          checked: false
          constructor: ""
          create_factory: true
          create_field_map: false
          create_json_keys: false
          create_json_schema: false
          create_per_field_to_json: false
          create_to_json: true
          date_time_utc: false
          disallow_unrecognized_keys: false
          enum_field_rename: none
          explicit_to_json: false
          field_rename: none
          generic_argument_factories: false
          ignore_unannotated: false
          include_if_null: true
```

To exclude generated files from coverage, you can further configure `build.yaml`.

```yaml
targets:
  $default:
    builders:
      source_gen:combining_builder:
        options:
          preamble: |
            // coverage:ignore-file
```

[example]: https://github.com/google/json_serializable.dart/tree/master/example
[dart build system]: https://github.com/dart-lang/build
[package:json_annotation]: https://pub.dev/packages/json_annotation
[`BigInt`]: https://api.dart.dev/dart-core/BigInt-class.html
[`bool`]: https://api.dart.dev/dart-core/bool-class.html
[`DateTime`]: https://api.dart.dev/dart-core/DateTime-class.html
[`double`]: https://api.dart.dev/dart-core/double-class.html
[`Duration`]: https://api.dart.dev/dart-core/Duration-class.html
[`Enum`]: https://api.dart.dev/dart-core/Enum-class.html
[`int`]: https://api.dart.dev/dart-core/int-class.html
[`Iterable`]: https://api.dart.dev/dart-core/Iterable-class.html
[`JsonConverter`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonConverter-class.html
[`JsonEnum.valueField`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonEnum/valueField.html
[`JsonEnum`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonEnum-class.html
[`JsonKey.fromJson`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonKey/fromJson.html
[`JsonKey.toJson`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonKey/toJson.html
[`JsonKey`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonKey-class.html
[`JsonLiteral`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonLiteral-class.html
[`JsonSerializable`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonSerializable-class.html
[`JsonValue`]: https://pub.dev/documentation/json_annotation/latest/json_annotation/JsonValue-class.html
[`List`]: https://api.dart.dev/dart-core/List-class.html
[`Map`]: https://api.dart.dev/dart-core/Map-class.html
[`num`]: https://api.dart.dev/dart-core/num-class.html
[`Object`]: https://api.dart.dev/dart-core/Object-class.html
[`Record`]: https://api.dart.dev/dart-core/Record-class.html
[`Set`]: https://api.dart.dev/dart-core/Set-class.html
[`String`]: https://api.dart.dev/dart-core/String-class.html
[`Uri`]: https://api.dart.dev/dart-core/Uri-class.html
