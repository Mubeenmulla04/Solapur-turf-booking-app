import 'package:integration_test/integration_test.dart';
import '../test/multi_role_workflow_test.dart' as workflow;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  workflow.registerMultiRoleWorkflowTests();
}
