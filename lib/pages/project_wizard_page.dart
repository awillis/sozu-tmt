import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/onboarding_models.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/onboarding/project_wizard_service.dart';
import 'package:sozu_tmt/services/template_loader.dart';

/// A page for the guided Project Wizard.
class ProjectWizardPage extends StatefulWidget {
  const ProjectWizardPage({super.key});

  @override
  State<ProjectWizardPage> createState() => _ProjectWizardPageState();
}

class _ProjectWizardPageState extends State<ProjectWizardPage> {
  final ProjectWizardService _wizardService = ProjectWizardService();
  List<Template> _templates = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initWizard();
  }

  Future<void> _initWizard() async {
    setState(() => _isLoading = true);
    _templates = await _wizardService.initialize();
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Build Your Model'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _wizardService.session.currentStep == WizardStep.goalSelection
              ? _buildGoalSelection()
              : _wizardService.session.currentStep == WizardStep.templateSelection
                  ? _buildTemplateSelection()
                  : _buildCompletionPage(),
    );
  }

  Widget _buildGoalSelection() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Step 1: Define Your Goal',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mentor Note: "Start by identifying the primary objective of your project. " "A clear goal ensures that the resulting model is focused and useful for identifying relevant risks."',
                style: TextStyle(color: Colors.blueGrey, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _wizardService.goals.length,
            itemBuilder: (context, index) {
              final goal = _wizardService.goals[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  title: Text(goal.title),
                  subtitle: Text(goal.description),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    _wizardService.selectGoal(goal);
                    setState(() {});
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTemplateSelection() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Step 2: Select a Template',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Mentor Note: "Think of templates as architectural blueprints. " "They provide a baseline for your infrastructure, allowing you to focus on the unique details of your specific implementation."',
                style: TextStyle(color: Colors.blueGrey, fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _templates.length,
            itemBuilder: (context, index) {
              final template = _templates[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  title: Text(template.name),
                  subtitle: Text(template.description),
                  trailing: const Icon(Icons.check_circle, color: Colors.green),
                  onTap: () async {
                    final model = await _wizardService.selectTemplate(template.id);
                    if (mounted) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => _WorkspacePage(model: model),
                        ),
                      );
                    }
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCompletionPage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_circle, size: 80, color: Colors.green),
          const SizedBox(height: 16),
          const Text(
            'Wizard Completed',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const Text(
            'Mentor Note: "Congratulations! You now have a foundational Sozu model. " "Next, explore the diagrams to identify attack surfaces, or use the validation engine to check against organizational policies."',
            style: TextStyle(color: Colors.blueGrey, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Go to Workspace'),
          ),
        ],
      ),
    );
  }
}

/// A dummy workspace page to represent the result of the wizard.
class _WorkspacePage extends StatelessWidget {
  final SozuModel model;
  const _WorkspacePage({required this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(model.name)),
      body: Center(child: Text('Welcome to your workspace: ${model.name}')),
    );
  }
}