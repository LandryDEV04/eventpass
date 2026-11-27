import '../../domain/entities/user.dart';

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.requestedRole,
    this.isActive = true,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        role: UserRole.values.byName(json['role'] as String),
        requestedRole: json['requestedRole'] is String
            ? UserRole.values.byName(json['requestedRole'] as String)
            : null,
        isActive: json['isActive'] as bool? ?? true,
      );

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final UserRole? requestedRole;
  final bool isActive;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'requestedRole': requestedRole?.name,
        'isActive': isActive,
      };

  User toEntity() => User(
        id: id,
        name: name,
        email: email,
        role: role,
        requestedRole: requestedRole,
        isActive: isActive,
      );
}
