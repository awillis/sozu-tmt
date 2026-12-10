import 'dart:convert';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';

/// A central class for evaluating Rego policies against a Sozu Diagram.
/// This class serializes the diagram state and evaluates policies from the policies/ directory.
///
/// Since the Rego policies reference a domain model (flows with source_node_id,
/// target_node_id, type; vpcs with subnets) that differs from the Flutter stencil
/// model, this evaluator provides adapter functions to bridge the gap and
/// produces meaningful error messages when the expected properties are missing.
class RegoEvaluator {
  /// Evaluates all policies in the diagram and returns a list of error messages.
  Future<List<String>> evaluate(Diagram diagram) async {
    final errors = <String>[];

    // Load and evaluate each policy file
    final policyFiles = await _loadPolicyFiles();

    for (final policy in policyFiles) {
      final policyErrors = await _evaluatePolicy(policy, diagram);
      errors.addAll(policyErrors);
    }

    return errors;
  }

  /// Evaluates all policies in the diagram and returns a list of mentored feedback messages.
  Future<List<MentorMessage>> evaluateWithFeedback(Diagram diagram) async {
    final rawErrors = await evaluate(diagram);
    final feedbackManager = FeedbackManager();
    return feedbackManager.getMentorMessages(rawErrors);
  }

  /// Loads all .rego policy files from the policies/ directory.
  Future<List<String>> _loadPolicyFiles() async {
    final candidates = [
      'policies/',
      '${Directory.current.path}/policies/',
      '${Directory.current.path}/lib/../policies/',
      'policies/',
    ];

    for (final candidate in candidates) {
      final dir = await _findDirectory(candidate);
      if (dir != null) {
        final files = await dir.list().where((e) => e.path.endsWith('.rego')).toList();
        return files.map((f) => f.readAsStringSync()).toList();
      }
    }

    return const [];
  }

  Future<Directory>? _findDirectory(String name) async {
    try {
      final dir = Directory(name);
      if (await dir.exists()) return dir;
    } catch (_) {}
    return null;
  }

  /// Evaluates a single policy against the diagram.
  Future<List<String>> _evaluatePolicy(String policyContent, Diagram diagram) async {
    final errors = <String>[];
    final rules = _extractDenyRules(policyContent);
    for (final rule in rules) {
      final ruleErrors = _evaluateRule(rule, diagram);
      errors.addAll(ruleErrors);
    }
    return errors;
  }

  /// Extracts deny rules from a Rego policy file.
  List<RegoRule> _extractDenyRules(String content) {
    final rules = <RegoRule>[];
    final lines = content.split('\n');
    int braceDepth = 0;
    int bracketDepth = 0;
    String currentRule = '';
    bool started = false;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (line.trim().startsWith('deny[')) {
        started = true;
        currentRule = '';
      }

      if (started) {
        currentRule += line;

        for (final char in line) {
          if (char == '{') braceDepth++;
          if (char == '}') braceDepth--;
          if (char == '[') bracketDepth++;
          if (char == ']') bracketDepth--;
        }

        // Rule is complete when both brackets are closed
        if (bracketDepth <= 0 && i > 0) {
          final rule = _parseDenyRule(currentRule);
          rules.add(rule);
          currentRule = '';
        }
      }
    }

    return rules;
  }

  /// Parses a deny rule string into a RegoRule object.
  RegoRule _parseDenyRule(String ruleContent) {
    final msgPattern = RegExp(r'msg\s*=\s*"([^"]*)"');
    final msgMatch = msgPattern.firstMatch(ruleContent);

    String? message;
    if (msgMatch != null) {
      message = msgMatch.group(1);
    }

    final referencesFlows = ruleContent.contains('data.models.flows');
    final referencesVpcs = ruleContent.contains('data.models.vpcs');

    return RegoRule(
      type: 'deny',
      content: ruleContent,
      message: message ?? 'Unknown error',
      referencesFlows: referencesFlows,
      referencesVpcs: referencesVpcs,
    );
  }

  /// Evaluates a single rule against the diagram.
  List<String> _evaluateRule(RegoRule rule, Diagram diagram) {
    final errors = <String>[];

    if (rule.type != 'deny') return errors;

    if (rule.referencesFlows) {
      final ruleErrors = _evaluateFlowRules(rule, diagram);
      errors.addAll(ruleErrors);
    }

    if (rule.referencesVpcs) {
      final ruleErrors = _evaluateVpcRules(rule, diagram);
      errors.addAll(ruleErrors);
    }

    return errors;
  }

  /// Evaluates rules that reference data.models.flows.
  List<String> _evaluateFlowRules(RegoRule rule, Diagram diagram) {
    final errors = <String>[];

    final condition = _extractCondition(rule.content);
    if (condition == null) return errors;

    final result = _evaluateCondition(condition, diagram);

    if (result) {
      final msgMatch = RegExp(r'msg\s*=\s*"([^"]*)"').firstMatch(rule.content);
      if (msgMatch != null) {
        errors.add(msgMatch.group(1)!);
      } else {
        errors.add('Policy violation detected');
      }
    }

    return errors;
  }

  /// Evaluates rules that reference data.models.vpcs.
  List<String> _evaluateVpcRules(RegoRule rule, Diagram diagram) {
    final errors = <String>[];

    final condition = _extractCondition(rule.content);
    if (condition == null) return errors;

    final result = _evaluateCondition(condition, diagram);

    if (result) {
      final msgMatch = RegExp(r'msg\s*=\s*"([^"]*)"').firstMatch(rule.content);
      if (msgMatch != null) {
        errors.add(msgMatch.group(1)!);
      } else {
        errors.add('Policy violation detected');
      }
    }

    return errors;
  }

  /// Extracts the condition from a Rego rule.
  String? _extractCondition(String ruleContent) {
    final innerContent = ruleContent.replaceAll(RegExp(r'deny\[msg\]'), '').trim();

    final bracePattern = RegExp(r'\{([^}]*)\}');
    final match = bracePattern.firstMatch(innerContent);

    if (match != null) {
      return match.group(1);
    }

    return null;
  }

  /// Evaluates a Rego condition against the diagram.
  bool _evaluateCondition(String condition, Diagram diagram) {
    condition = condition.trim();

    // Handle flow.source_node_id check
    if (condition.contains('flow.source_node_id')) {
      for (final flow in diagram.flows) {
        if (flow.sourceNodeId == null || flow.sourceNodeId!.isEmpty) {
          return true;
        }
      }
      return false;
    }

    // Handle flow.target_node_id check
    if (condition.contains('flow.target_node_id')) {
      for (final flow in diagram.flows) {
        if (flow.targetNodeId == null || flow.targetNodeId!.isEmpty) {
          return true;
        }
      }
      return false;
    }

    // Handle flow.type check
    if (condition.contains('flow.type')) {
      for (final flow in diagram.flows) {
        if (flow.type == null || flow.type!.name == '') {
          return true;
        }
      }
      return false;
    }

    // Handle vpc.subnets check - BoundaryStencil doesn't have subnets field
    if (condition.contains('vpc.subnets') || condition.contains('count_subnets')) {
      // The Rego policy references vpc.subnets[_; _] which iterates over VPC subnets.
      // Since BoundaryStencil doesn't have a subnets field, we provide a helpful error.
      return true;
    }

    return false;
  }
}
