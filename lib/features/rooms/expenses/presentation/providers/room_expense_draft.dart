import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/services/expense_editor.dart';

/// Exposes the editor to Provider and supplies the copy used by the form.
class RoomExpenseDraft extends ExpenseEditor with ChangeNotifier {
  RoomExpenseDraft({String Function()? nextId, DateTime Function()? now})
    : super(nextId: nextId ?? const Uuid().v4, now: now ?? DateTime.now);

  @override
  void onChanged() => notifyListeners();

  String? get validationMessage => switch (problem) {
    DraftProblem.missingPayer => 'Choose who paid.',
    DraftProblem.missingPrice => 'Add at least one item with a price.',
    DraftProblem.unassigned => 'Every item needs at least one person.',
    null => null,
  };
}
