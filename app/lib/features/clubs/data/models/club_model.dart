import '../../domain/entities/club.dart';

class ClubModel {
  const ClubModel({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
  });

  factory ClubModel.fromJson(Map<String, dynamic> json) => ClubModel(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        ownerId: json['owner'] as String? ?? '',
      );

  final String id;
  final String name;
  final String description;
  final String ownerId;

  Club toEntity() => Club(
        id: id,
        name: name,
        description: description,
        ownerId: ownerId,
      );
}
