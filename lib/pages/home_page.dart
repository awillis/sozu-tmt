import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/template.dart';
import 'package:sozu_tmt/services/template_loader.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/persistence_manager.dart';
import 'package:sozu_tmt/pages/project_wizard_page.dart';

/// The main \"One-Page\" UI for the TMT Open tool.
/// It provides a gallery of \"Golden Path\" templates and a workspace for the selected model.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Template> _templates = [];
  SozuModel? _selectedModel;
  String? _selectedDiagramId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    setState(() => _isLoading = true);
    try {
      final templates = await TemplateLoader.fetchTemplates();
      setState(() {
        _templates = templates;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading templates: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _selectTemplate(Template template) async {
    final model = template.model;
    // Save the new model to persistence
    await PersistenceManager().saveModel(model);
    
    setState(() {
      _selectedModel = model;
      _isLoading = false;
    });
    debugPrint('Selected model: ${model.name}');
  }

  Future<void> _startWizard() async {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProjectWizardPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sozu TMT Open'),
        actions: [
          if (_selectedModel != null)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () async {
                await PersistenceManager().saveModel(_selectedModel!);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Model saved successfully')),
                );
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _selectedModel == null
              ? _buildDiscoveryMode()
              : _buildWorkspace(),
    );
  }

  Widget _buildDiscoveryMode() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Welcome to Sozu TMT',
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Let\'s build your model. Choose a path below to get started.',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 32),
          
          // Featured Section
          const Text(
            'Featured Starter Kits',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildFeaturedTemplates(),
          
          const Divider(height: 48),
          
          // Wizard Section
          const Text(
            'Need a custom path?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Use our guided Wizard to build a unique architecture from the ground up.',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _startWizard,
            icon: const Icon(Icons.construction),
            label: const Text('Start Guided Wizard'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 32),
              backgroundColor: Colors.blueAccent,
              foregroundColor: Colors.white,
            ),
          ),
          
          const SizedBox(height: 48),
          const Text(
            'Explore All Templates',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildTemplateGallery(),
        ],
      ),
    );
  }

  Widget _buildFeaturedTemplates() {
    // Look for specific templates to feature
    final featuredIds = ['gp-high-availability-web', 'gp-secure-data-warehouse', 'gp-edge-computing-node'];
    final featured = _templates.where((t) => featuredIds.contains(t.id)).toList();

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: featured.map((template) {
        return Card(
          elevation: 4,
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(template.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(template.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                const Spacer(),
                TextButton(
                  onPressed: () => _selectTemplate(template),
                  child: const Text('Select Template'),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTemplateGallery() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _templates.length,
      itemBuilder: (context, index) {
        final template = _templates[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: ListTile(
            title: Text(template.name),
            subtitle: Text(template.description),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () => _selectTemplate(template),
          ),
        );
      },
    );
  }

  String? _selectedDiagramId;

  Widget _buildWorkspace() {
    if (_selectedModel == null) return const SizedBox();
    
    return Row(
      children: [
        // Sidebar - Diagram Navigation
        Container(
          width: 250,
          color: Colors.grey[50],
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Diagrams', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _selectedModel!.diagrams.length,
                  itemBuilder: (context, index) {
                    final diagram = _selectedModel!.diagrams[index];
                    return ListTile(
                      title: Text(diagram.name),
                      selected: _selectedDiagramId == diagram.id,
                      onTap: () => setState(() => _selectedDiagramId = diagram.id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        // Main Canvas
        Expanded(
          child: Container(
            color: Colors.white,
            child: _selectedDiagramId == null
                ? Center(
                    child: Text('Select a diagram from the sidebar to begin'),
                  )
                : DiagramCanvas(
                    diagram: _selectedModel!.diagrams.firstWhere(
                      (d) => d.id == _selectedDiagramId!,
                      orElse: () => _selectedModel!.diagrams.first,
                    ),
                    onFlowCreated: (flow) {
                      setState(() {
                        _selectedModel!.diagrams.firstWhere(
                          (d) => d.id == _selectedDiagramId!,
                        ).flows.add(flow);
                      });
                    },
                  ),
                  ),
        ),
      ],
    );
  }
}