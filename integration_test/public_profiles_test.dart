import 'package:integration_test/integration_test.dart';

import '../test/flows/helpers.dart';
import '../test/flows/public_profiles_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  publicProfileFlows();
}
