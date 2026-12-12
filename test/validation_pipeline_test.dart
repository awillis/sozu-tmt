import 'package:flutter_test/flutter_test.dart';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/policy_validator.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';
import 'package:sozu_tmt/services/validation_dispatcher.dart';
import 'package:sozu_tmt/services/validation_engine.dart';

void main() {
  group('SozuCoreBridge, RegoEvaluator & PolicyValidator', () {
    test('serializes canonical toCoreJson with FlowCategory and 32-bit classification', () {
      final pii = const DataClassification(0)
          .copyWith(sensitivity: 3)
          .withCaveat(DataClassification.caveatPii);

      final diagram = Diagram(
        id: 'd-core',
        name: 'Core Payload',
        nodes: [
          NodeStencil.server(id: 'n1', name: 'API'),
          NodeStencil(
            id: 'n2',
            type: StencilType.database,
            name: 'PII DB',
            classification: pii,
          ),
        ],
        flows: [
          FlowStencil(
            id: 'f1',
            type: StencilType.dataFlow,
            name: 'Write PII',
            sourceNodeId: 'n1',
            targetNodeId: 'n2',
            authRequired: true,
            categories: const [FlowCategory(value: 100, label: 'pii-write')],
            classification: pii,
          ),
        ],
        boundaries: [
          BoundaryStencil.perimeter(id: 'b1', name: 'VPC'),
        ],
      );

      final coreJson = diagram.toCoreJson();
      final flows = coreJson['flows'] as List<dynamic>;
      final flowAttrs = (flows.first as Map<String, dynamic>)['attributes']
          as Map<String, dynamic>;
      final categories = flowAttrs['categories'] as List<dynamic>;

      expect(flowAttrs['classification'], pii.value);
      expect(categories, hasLength(1));
      expect((categories.first as Map<String, dynamic>)['value'], 100);
      expect((categories.first as Map<String, dynamic>)['label'], 'pii-write');
    });

    test('PolicyValidator catches missing endpoints, dangling references, and self-loops', () {
      final diagram = Diagram(
        id: 'd-struct',
        name: 'Structural',
        nodes: [NodeStencil.server(id: 'n1')],
        flows: [
          FlowStencil.dataFlow(id: 'f-no-src', sourceNodeId: '', targetNodeId: 'n1'),
          FlowStencil.dataFlow(id: 'f-self', sourceNodeId: 'n1', targetNodeId: 'n1'),
          FlowStencil.dataFlow(id: 'f-dangling', sourceNodeId: 'n1', targetNodeId: 'missing'),
        ],
      );

      final errors = PolicyValidator.validate(diagram);
      expect(errors, anyElement(contains('missing a source node')));
      expect(errors, anyElement(contains("cannot connect node 'n1' to itself")));
      expect(errors, anyElement(contains("references unknown target node 'missing'")));
    });

    test('RegoEvaluator evaluates through SozuCoreBridge when native library is present', () async {
      final pii = const DataClassification(0)
          .copyWith(sensitivity: 3)
          .withCaveat(DataClassification.caveatPii);

      final diagram = Diagram(
        id: 'd-rego',
        name: 'Rego Eval',
        nodes: [
          NodeStencil(
            id: 'db',
            type: StencilType.database,
            name: 'PII DB',
            classification: pii,
          ),
          NodeStencil.client(id: 'client', name: 'Browser'),
        ],
        flows: [
          FlowStencil(
            id: 'f-leak',
            type: StencilType.dataFlow,
            sourceNodeId: 'db',
            targetNodeId: 'client',
            authRequired: false,
          ),
        ],
      );

      final evaluator = RegoEvaluator();
      final violations = await evaluator.evaluateStructured(diagram);
      if (SozuCoreBridge.instance.isAvailable) {
        expect(
          violations.map((v) => v.ruleId),
          contains('classification_security.unauthenticated_sensitive_flow'),
        );
      } else {
        expect(violations, isEmpty);
      }
    });

    test('FeedbackManager maps structured PolicyViolations by canonical ruleId', () {
      final manager = FeedbackManager();
      final messages = manager.getMentorMessagesFromViolations(const [
        PolicyViolation(
          ruleId: 'connection_integrity.missing_source',
          packageName: 'data.sozu.policies.connection_integrity',
          entityId: 'f1',
          severity: 'error',
          message: "Flow 'f1' is missing a source node.",
        ),
        PolicyViolation(
          ruleId: 'classification_security.unauthenticated_sensitive_flow',
          packageName: 'data.sozu.policies.classification_security',
          entityId: 'f2',
          severity: 'critical',
          message: "Flow 'f2' carries sensitive data without authentication.",
        ),
      ]);

      expect(messages.length, 2);
      expect(messages[0].title, 'Missing Source Node');
      expect(messages[1].title, 'Unauthenticated Sensitive Data Flow');
      expect(messages[1].severity, 'critical');
    });

    test('ValidationDispatcher emits results and mentor feedback in FIFO order', () async {
      final dispatcher = ValidationDispatcher(engine: SynchronousValidationEngine());
      final receivedErrors = <List<String>>[];
      final receivedMentor = <List<MentorMessage>>[];

      final sub1 = dispatcher.results.listen(receivedErrors.add);
      final sub2 = dispatcher.mentorResults.listen(receivedMentor.add);

      final broken = Diagram(
        id: 'd1',
        name: 'Broken',
        nodes: [NodeStencil.server(id: 'n1')],
        flows: [FlowStencil.dataFlow(id: 'f1', sourceNodeId: '', targetNodeId: 'n1')],
      );

      await dispatcher.dispatch(
        const ModelChangeEvent(type: ChangeType.flowAdded, id: 'f1'),
        broken,
      );
      await Future<void>.delayed(Duration.zero);

      expect(receivedErrors, hasLength(1));
      expect(receivedErrors.first, isNotEmpty);
      expect(receivedMentor, hasLength(1));
      expect(receivedMentor.first.first.title, 'Missing Source Node');

      await sub1.cancel();
      await sub2.cancel();
      dispatcher.dispose();
    });
  });
}
