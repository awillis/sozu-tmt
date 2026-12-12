import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/models/template.dart';

/// Represents a step in the Project Wizard.
enum WizardStep {
  goalSelection,
  templateSelection,
  completed,
}

/// Model for the selected goal.
class UserGoal {
  final String id;
  final String title;
  final String description;

  const UserGoal({
    required this.id,
    required this.title,
    required this.description,
  });
}

/// The state of the current Project Wizard session.
class WizardSession {
  UserGoal? selectedGoal;
  Template? selectedTemplate;
  WizardStep currentStep = WizardStep.goalSelection;

  // The SozuModel that will be populated upon completion.
  SozuModel? finalModel;
}
