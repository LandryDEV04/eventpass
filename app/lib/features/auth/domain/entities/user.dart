import 'package:equatable/equatable.dart';

enum UserRole { participant, organizer, staff, admin }

class User extends Equatable {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.requestedRole,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final UserRole? requestedRole;
  final bool isActive;

  @override
  List<Object?> get props => [id, name, email, role, requestedRole, isActive];
}
