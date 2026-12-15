import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database.dart';

/// Root DI: the single [AppDatabase] instance for the app's lifetime.
///
/// Tests / previews override this with an in-memory database:
/// `ProviderScope(overrides: [appDatabaseProvider.overrideWithValue(db)])`.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
