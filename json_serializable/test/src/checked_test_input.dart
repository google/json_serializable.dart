// @dart=3.8

part of '_json_serializable_test_input.dart';

@ShouldGenerate(r'''
WithANonCtorGetterChecked _$WithANonCtorGetterCheckedFromJson(
  Map<String, dynamic> json,
) => $checkedCreate('WithANonCtorGetterChecked', json, ($checkedConvert) {
  $checkKeys(
    json,
    allowedKeys: const ['items'],
    requiredKeys: const ['items'],
    disallowNullValues: const ['items'],
  );
  final val = WithANonCtorGetterChecked(
    $checkedConvert(
      'items',
      (v) => (v as List<dynamic>).map((e) => e as String).toList(),
    ),
  );
  return val;
});
''')
@JsonSerializable(
  disallowUnrecognizedKeys: true,
  createToJson: false,
  checked: true,
)
class WithANonCtorGetterChecked {
  @JsonKey(required: true, disallowNullValue: true)
  final List<String> items;

  int get length => items.length;

  WithANonCtorGetterChecked(this.items);
}

@ShouldGenerate(r'''
WithANonCtorGetter _$WithANonCtorGetterFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    allowedKeys: const ['items'],
    requiredKeys: const ['items'],
    disallowNullValues: const ['items'],
  );
  return WithANonCtorGetter(
    (json['items'] as List<dynamic>).map((e) => e as String).toList(),
  );
}
''')
@JsonSerializable(disallowUnrecognizedKeys: true, createToJson: false)
class WithANonCtorGetter {
  @JsonKey(required: true, disallowNullValue: true)
  final List<String> items;

  int get length => items.length;

  WithANonCtorGetter(this.items);
}

class HostedDetails {
  final Object data;

  const HostedDetails(this.data);

  factory HostedDetails.fromJson(Object data) => HostedDetails(data);
}

HostedDetails _hostedFromObject(Object data) => HostedDetails(data);

class GenericObjectBox<T> {
  final T value;

  GenericObjectBox(this.value);

  factory GenericObjectBox.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) fromJsonT,
  ) => GenericObjectBox(fromJsonT(json['value']));
}

class GenericDynamicBox<T> {
  final T value;

  GenericDynamicBox(this.value);

  factory GenericDynamicBox.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json) fromJsonT,
  ) => GenericDynamicBox(fromJsonT(json['value']));
}

@ShouldGenerate(r'''
CheckedObjectFromJson _$CheckedObjectFromJsonFromJson(Map json) =>
    $checkedCreate('CheckedObjectFromJson', json, ($checkedConvert) {
      final val = CheckedObjectFromJson(
        hosted: $checkedConvert(
          'hosted',
          (v) => v == null ? null : HostedDetails.fromJson(v),
        ),
        requiredHosted: $checkedConvert(
          'requiredHosted',
          (v) => HostedDetails.fromJson(v as Object),
        ),
        hostedWithDefault: $checkedConvert(
          'hostedWithDefault',
          (v) => v == null
              ? const HostedDetails('default')
              : HostedDetails.fromJson(v),
        ),
        objectWithDefault: $checkedConvert(
          'objectWithDefault',
          (v) => v ?? 'default',
        ),
        fromJsonNullable: $checkedConvert(
          'fromJsonNullable',
          (v) => v == null ? null : _hostedFromObject(v),
        ),
        hostedList: $checkedConvert(
          'hostedList',
          (v) => (v as List<dynamic>)
              .map(
                (e) => e == null ? null : HostedDetails.fromJson(e as Object),
              )
              .toList(),
        ),
      );
      $checkedConvert(
        'hostedSetter',
        (v) => val.hostedSetter = v == null ? null : HostedDetails.fromJson(v),
      );
      return val;
    });
''')
@JsonSerializable(anyMap: true, checked: true, createToJson: false)
class CheckedObjectFromJson {
  final HostedDetails? hosted;
  final HostedDetails requiredHosted;
  final HostedDetails hostedWithDefault;
  @JsonKey(defaultValue: 'default')
  final Object objectWithDefault;
  @JsonKey(fromJson: _hostedFromObject)
  final HostedDetails? fromJsonNullable;
  final List<HostedDetails?> hostedList;
  HostedDetails? hostedSetter;

  CheckedObjectFromJson({
    this.hosted,
    required this.requiredHosted,
    this.hostedWithDefault = const HostedDetails('default'),
    required this.objectWithDefault,
    this.fromJsonNullable,
    required this.hostedList,
  });
}

@ShouldGenerate(r'''
UncheckedObjectFromJson _$UncheckedObjectFromJsonFromJson(
  Map<String, dynamic> json,
) => UncheckedObjectFromJson(
  hosted: json['hosted'] == null
      ? null
      : HostedDetails.fromJson(json['hosted'] as Object),
  objectWithDefault: json['objectWithDefault'] as Object? ?? 'default',
  genericNullable: GenericObjectBox<HostedDetails?>.fromJson(
    json['genericNullable'] as Map<String, dynamic>,
    (value) => value == null ? null : HostedDetails.fromJson(value),
  ),
  genericDynamicNullable: GenericDynamicBox<HostedDetails?>.fromJson(
    json['genericDynamicNullable'] as Map<String, dynamic>,
    (value) => value == null ? null : HostedDetails.fromJson(value as Object),
  ),
  genericShadowed: GenericObjectBox<GenericObjectBox<HostedDetails>?>.fromJson(
    json['genericShadowed'] as Map<String, dynamic>,
    (value) => value == null
        ? null
        : GenericObjectBox<HostedDetails>.fromJson(
            value as Map<String, dynamic>,
            (value) => HostedDetails.fromJson(value as Object),
          ),
  ),
);
''')
@JsonSerializable(createToJson: false)
class UncheckedObjectFromJson {
  final HostedDetails? hosted;
  @JsonKey(defaultValue: 'default')
  final Object objectWithDefault;
  final GenericObjectBox<HostedDetails?> genericNullable;
  final GenericDynamicBox<HostedDetails?> genericDynamicNullable;
  final GenericObjectBox<GenericObjectBox<HostedDetails>?> genericShadowed;

  UncheckedObjectFromJson({
    this.hosted,
    required this.objectWithDefault,
    required this.genericNullable,
    required this.genericDynamicNullable,
    required this.genericShadowed,
  });
}
