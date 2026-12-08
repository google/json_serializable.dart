// Copyright (c) 2018, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:meta/meta_meta.dart';

import 'allowed_keys_helpers.dart';
import 'json_serializable.dart';

/// An annotation used to specify how a field is serialized.
///
/// This annotation can be used on both class properties and constructor
/// parameters.
@Target({TargetKind.field, TargetKind.getter, TargetKind.parameter})
class JsonKey {
  /// The value to use if the source JSON does not contain this key or if the
  /// value is `null`.
  ///
  /// Also supported: a top-level or static [Function] or a constructor with no
  /// required parameters and a return type compatible with the field being
  /// assigned.
  final Object? defaultValue;

  /// If `true`, generated code will throw a [DisallowedNullValueException] if
  /// the corresponding key exists, but its value is `null`.
  ///
  /// Note: this value does not affect the behavior of a JSON map *without* the
  /// associated key.
  ///
  /// If [disallowNullValue] is `true`, [includeIfNull] will be treated as
  /// `false` to ensure consistency between `toJson` and `fromJson`.
  ///
  /// If both [includeIfNull] and [disallowNullValue] are set to `true` on the
  /// same field, an exception will be thrown during code generation.
  final bool? disallowNullValue;

  /// Enables PATCH-style tri-state semantics for this field.
  ///
  /// When `true`, generated `toJson` omits the JSON key only when the **Dart**
  /// field is `null`, but still writes `"key": null` when the field is
  /// non-null and serialization yields JSON `null`.
  ///
  /// Generated `fromJson` uses [Map.containsKey] to distinguish a missing key
  /// (typically decoded as Dart `null` on a nullable field) from an explicit
  /// JSON `null` (decoded via the field's `fromJson` path with a `null`
  /// argument). The field type must be nullable, and any custom [fromJson]
  /// function must accept a nullable JSON input for the explicit-`null` case.
  ///
  /// Cannot be combined with [disallowNullValue], [required], [defaultValue],
  /// or [readValue]. Setting this flag to `true` overrides [includeIfNull].
  final bool? explicitJsonNullWhenNonNullField;

  /// A [Function] to use when decoding the associated JSON value to the
  /// annotated field.
  ///
  /// Must be a top-level or static [Function] or a constructor that accepts one
  /// positional argument mapping a JSON literal to a value compatible with the
  /// type of the annotated field.
  ///
  /// When creating a class that supports both `toJson` and `fromJson`
  /// (the default behavior), it is recommended to also set [toJson] if
  /// [fromJson] is set. Values returned by [toJson] should "round-trip"
  /// through [fromJson].
  final Function? fromJson;

  /// `true` if the generator should ignore this field completely.
  ///
  /// If `null` (the default) or `false`, the field will be considered for
  /// serialization.
  ///
  /// This field is DEPRECATED; use [includeFromJson] and [includeToJson]
  /// instead.
  @Deprecated(
    'Use `includeFromJson` and `includeToJson` with a value of `false` '
    'instead.',
  )
  final bool? ignore;

  /// Determines whether a field should be included (or excluded) when decoding
  /// an object from JSON.
  ///
  /// - `null` (the default): public fields with a getter that can be populated
  ///   via a constructor parameter or setter are decoded; private fields are
  ///   excluded. Setting [includeToJson] to `false` does not exclude a field
  ///   from `fromJson`.
  /// - `true`: allows the field to be decoded even if it is private. When
  ///   [includeToJson] is `null`, the field is also included in `toJson` if it
  ///   is included in `fromJson` (or when [JsonSerializable.createFactory] is
  ///   `false`).
  /// - `false`: prevents the field from being decoded. When [includeToJson] is
  ///   `null`, the field is also omitted from `toJson` (and generated JSON
  ///   schemas). To exclude a field from `fromJson` while still encoding it in
  ///   `toJson`, explicitly set both `includeFromJson: false` and
  ///   `includeToJson: true`.
  final bool? includeFromJson;

  /// Specifies whether fields with `null` values should be included in the
  /// serialized output.
  ///
  /// If `true`, the field will be included in the serialized output even if its
  /// value is `null`.
  ///
  /// The default value, `null`, indicates that the behavior should be
  /// acquired from the [JsonSerializable.includeIfNull] annotation on the
  /// enclosing class.
  ///
  /// If [disallowNullValue] is `true`, this value is treated as `false` to
  /// ensure compatibility between `toJson` and `fromJson`.
  ///
  /// If both [includeIfNull] and [disallowNullValue] are set to `true` on the
  /// same field, an exception will be thrown during code generation.
  ///
  /// If [explicitJsonNullWhenNonNullField] is `true`, this value is ignored
  /// because `null` Dart fields are always omitted from the serialized output.
  final bool? includeIfNull;

  /// Determines whether a field should be included (or excluded) when encoding
  /// an object to JSON (and when generating JSON schemas with
  /// [JsonSerializable.createJsonSchema]).
  ///
  /// - `null` (the default): inherits inclusion from [includeFromJson] and
  ///   field visibility:
  ///   - If [includeFromJson] is `false`, the field is also omitted from
  ///     `toJson`.
  ///   - Otherwise, public fields (and private fields with
  ///     `includeFromJson: true`) that are included in `fromJson`, or all such
  ///     fields with a getter when [JsonSerializable.createFactory] is `false`,
  ///     are encoded. Read-only getters and non-constructor `final` fields are
  ///     excluded when [JsonSerializable.createFactory] is `true`.
  /// - `true`: forces the field or getter to always be encoded, even if it is
  ///   private, read-only, or has `includeFromJson: false`.
  /// - `false`: prevents the field from being encoded. Unlike
  ///   `includeFromJson: false`, setting [includeToJson] to `false` does not
  ///   exclude the field from `fromJson`.
  final bool? includeToJson;

  /// The key to use in the JSON map when reading and writing values for the
  /// annotated field.
  ///
  /// If `null`, the field name will be used as the key.
  final String? name;

  /// Customizes how a value is read from the source JSON map.
  ///
  /// Typically, the value corresponding to a given key is read directly from
  /// the JSON map using `map[key]`. At times it's convenient to customize this
  /// behavior to support alternative names or to support logic that requires
  /// accessing multiple values at once.
  ///
  /// The provided [Function] must be either a top-level function or a static
  /// method within the class.
  ///
  /// Note: using this feature does not change any of the subsequent decoding
  /// logic for the field. For instance, if the field is of type [DateTime] we
  /// expect the function provided here to return a [String].
  ///
  /// Cannot be combined with [explicitJsonNullWhenNonNullField].
  final Object? Function(Map, String)? readValue;

  /// If `true`, generated code for `fromJson` will verify that the source JSON
  /// map contains the associated key.
  ///
  /// If the key is missing, a [MissingRequiredKeysException] will be thrown.
  ///
  /// Note: only the existence of the key is checked. A key with a `null` value
  /// is considered valid.
  final bool? required;

  /// A [Function] to use when encoding the annotated field to JSON.
  ///
  /// Must be a top-level or static [Function] or a constructor that accepts one
  /// positional argument compatible with the field being serialized that
  /// returns a JSON-compatible value.
  ///
  /// When creating a class that supports both `toJson` and `fromJson`
  /// (the default behavior), it is recommended to also set [fromJson] if
  /// [toJson] is set. Values returned by [toJson] should "round-trip" through
  /// [fromJson].
  final Function? toJson;

  /// The value to use for an enum field when the provided value does not match
  /// any of the values in the source enum.
  ///
  /// Valid only on enum fields with a compatible enum value.
  ///
  /// To use `null` for unknown values, use [JsonKey.nullForUndefinedEnumValue].
  /// This is only valid for nullable enum fields.
  final Enum? unknownEnumValue;

  /// Creates a new [JsonKey] instance.
  ///
  /// Use this constructor when the default behavior is not desired.
  const JsonKey({
    @Deprecated('Has no effect') bool? nullable,
    this.defaultValue,
    this.disallowNullValue,
    this.explicitJsonNullWhenNonNullField,
    this.fromJson,
    @Deprecated(
      'Use `includeFromJson` and `includeToJson` with a value of `false` '
      'instead.',
    )
    this.ignore,
    this.includeFromJson,
    this.includeIfNull,
    this.includeToJson,
    this.name,
    this.readValue,
    this.required,
    this.toJson,
    this.unknownEnumValue,
  });

  /// Sentinel value for use with [unknownEnumValue].
  ///
  /// Read the documentation on [unknownEnumValue] for more details.
  static const Enum nullForUndefinedEnumValue = _NullAsDefault.value;
}

enum _NullAsDefault { value }
