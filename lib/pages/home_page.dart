import 'package:flutter/material.dart';
import 'package:sozu_tmt/models/template.dart';
import 'package:sozu_tmt/services/template_loader.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/persistence/persistence_manager.dart';

/// The main "One-Page" UI for the TMT Open tool.
/// It provides a gallery of "Golden Path" templates and a workspace for the selected model.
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
              ? _buildTemplateGallery()
              : _buildWorkspace(),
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

  // ... (keep everything else the same until _buildWorkspace)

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