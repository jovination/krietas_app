// The same flows as test/flows, on a real phone or simulator:
// flutter test integration_test -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/flows/account_test.dart';
import '../test/flows/admin_test.dart';
import '../test/flows/brand_test.dart';
import '../test/flows/creator_test.dart';
import '../test/flows/helpers.dart';
import '../test/flows/instant_messages_test.dart';
import '../test/flows/motion_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  group('creators', creatorFlows);
  group('accounts', accountFlows);
  group('messages', instantMessageFlows);
  group('brands', brandFlows);
  group('admin', adminFlows);
  motionFlows();
}
