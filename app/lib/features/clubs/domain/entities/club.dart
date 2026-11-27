import 'package:equatable/equatable.dart';

class Club extends Equatable {
  const Club({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
  });

  final String id;
  final String name;
  final String description;
  final String ownerId;

  @override
  List<Object?> get props => [id, name, description, ownerId];
}
