import 'package:sozu_tmt/models/onboarding_models.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/template_loader.dart';

/// Service for handling the guided Project Wizard.
/// This manages the flow of questions and eventually populates the SozuModel.
class ProjectWizardService {
  /// List of predefined goals for the user to choose from.
  final List<UserGoal> goals = [
    UserGoal(
      id: 'public_web_app',
      title: 'Public Web App',
      description: 'Create a publicly accessible web application with high-security standards.',
    ),
    UserGoal(
      id: 'internal_data_pipeline',
      title: 'Internal Data Pipeline',
      description: 'Build a secure pipeline for internal data processing and storage.',
    ),
    UserGoal(
      id: 'legacy_migration',
      title: 'Legacy Migration',
      description: 'Migrate existing on-premise infrastructure to a secure cloud environment.',
    ),
  ];

  final WizardSession _session = WizardSession();

  /// Gets the current session state.
  WizardSession get session => _session;

  /// Gets the current step of the wizard.
  WizardStep get currentStep => _session.currentStep;

  /// Initializes the wizard by fetching available templates.
  Future<List<Template>> initialize() async {
    debugPrint('Initializing Project Wizard...');
    return await TemplateLoader.fetchTemplates();
  }

  /// Advances the wizard by selecting a user goal.
  void selectGoal(UserGoal goal) {
    _session.selectedGoal = goal;
    _session.currentStep = WizardStep.templateSelection;
    debugPrint('Goal selected: ${goal.title}');
  }

  /// Completes the wizard by selecting a template and populating the SozuModel.
  Future<SozuModel> selectTemplate(String templateId) async {
    final templates = await TemplateLoader.fetchTemplates();
    final template = templates.firstWhere((t) => t.id == templateId);
    
    _session.selectedTemplate = template;
    _session.currentStep = WizardStep.completed;

    final model = SozuModel();
    await TemplateLoader.applyTemplate(model, template);
    
    _session.finalModel = model;
    debugPrint('Project Wizard completed. Model populated.');
    
    return model;
  }
}
