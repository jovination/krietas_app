import 'package:integration_test/integration_test.dart';

import '../test/flows/design_audit_test.dart';
import '../test/flows/design_context_test.dart';
import '../test/flows/helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  auditFlows();
  contextFlows();
}
