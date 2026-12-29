import 'package:integration_test/integration_test.dart';

import '../test/flows/design_audit_test.dart';
import '../test/flows/helpers.dart';
import '../test/flows/upload_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  uploadChecks();
  auditFlows();
}
