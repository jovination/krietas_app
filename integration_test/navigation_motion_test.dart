import 'package:integration_test/integration_test.dart';

import '../test/flows/helpers.dart';
import '../test/flows/motion_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  motionFlows();
  navigationMotionFlows();
}
