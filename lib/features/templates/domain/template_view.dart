import '../../../core/database/database.dart';

/// A template row plus how many exercises it contains (for the list screen).
class TemplateSummary {
  const TemplateSummary({required this.template, required this.itemCount});

  final Template template;
  final int itemCount;
}

/// One exercise slot in a template, joined with its exercise details.
class TemplateItemView {
  const TemplateItemView({required this.item, required this.exercise});

  final TemplateItem item;
  final Exercise exercise;
}
