import 'package:flutter/foundation.dart';

/// كيان المؤسسة (سياق العمل المستقل وفق R01 و04_ERD_DATABASE).
@immutable
class Organization {
  const Organization({
    required this.id,
    required this.name,
    this.description,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.taskCount = 0,
  });

  final int id;
  final String name;
  final String? description;
  final bool isActive;
  final String createdAt;
  final String updatedAt;
  final int taskCount;

  Organization copyWith({
    int? id,
    String? name,
    String? description,
    bool? isActive,
    String? createdAt,
    String? updatedAt,
    int? taskCount,
  }) {
    return Organization(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      taskCount: taskCount ?? this.taskCount,
    );
  }
}
