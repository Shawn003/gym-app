import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/di/providers.dart';
import '../data/template_repository.dart';
import '../domain/template_view.dart';

final templateRepositoryProvider = Provider<TemplateRepository>((ref) {
  return TemplateRepository(ref.watch(appDatabaseProvider));
});

final templateSummariesProvider = StreamProvider<List<TemplateSummary>>((ref) {
  return ref.watch(templateRepositoryProvider).watchSummaries();
});

final templateProvider = StreamProvider.family<Template?, int>((ref, id) {
  return ref.watch(templateRepositoryProvider).watchTemplate(id);
});

final templateItemsProvider =
    StreamProvider.family<List<TemplateItemView>, int>((ref, templateId) {
      return ref.watch(templateRepositoryProvider).watchItems(templateId);
    });
