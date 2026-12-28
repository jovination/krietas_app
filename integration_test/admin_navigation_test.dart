import 'package:integration_test/integration_test.dart';

import '../test/flows/admin_navigation_test.dart';
import '../test/flows/helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  adminNavigationFlows();
}
