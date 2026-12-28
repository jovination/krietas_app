import 'package:integration_test/integration_test.dart';

import '../test/flows/admin_test.dart';
import '../test/flows/brand_test.dart';
import '../test/flows/creator_test.dart';
import '../test/flows/helpers.dart';
import '../test/flows/design_audit_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  auditFlows();
  creatorFlows();
  brandFlows();
  adminFlows();
}
