import '../../../core/database/database.dart';

/// A session exercise slot joined with its exercise details.
class SessionItemView {
  const SessionItemView({required this.item, required this.exercise});

  final SessionItem item;
  final Exercise exercise;
}
