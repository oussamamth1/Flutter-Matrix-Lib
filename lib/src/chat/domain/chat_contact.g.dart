// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_contact.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$ChatContactImpl _$$ChatContactImplFromJson(Map<String, dynamic> json) =>
    _$ChatContactImpl(
      id: json['id'] as String,
      userId: json['userId'] as String?,
      fullName: json['fullName'] as String,
      email: json['email'] as String?,
      picture: json['picture'] as String?,
      code: json['code'] as String?,
      kind: $enumDecodeNullable(_$ChatContactKindEnumMap, json['kind']) ??
          ChatContactKind.unknown,
    );

Map<String, dynamic> _$$ChatContactImplToJson(_$ChatContactImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'userId': instance.userId,
      'fullName': instance.fullName,
      'email': instance.email,
      'picture': instance.picture,
      'code': instance.code,
      'kind': _$ChatContactKindEnumMap[instance.kind]!,
    };

const _$ChatContactKindEnumMap = {
  ChatContactKind.traveller: 'traveller',
  ChatContactKind.guide: 'guide',
  ChatContactKind.unknown: 'unknown',
};
