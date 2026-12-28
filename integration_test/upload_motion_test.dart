import 'package:integration_test/integration_test.dart';

import '../test/flows/helpers.dart';
import '../test/flows/creator_price_save_test.dart';
import '../test/flows/report_outcome_test.dart';
import '../test/flows/attachment_restart_test.dart';

import 'package:flutter_test/flutter_test.dart';

import '../test/flows/upload_motion_test.dart';
import '../test/flows/upload_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  group('Private attachment store', attachmentRestartChecks);
  creatorPriceChecks();
  reportOutcomeChecks();
  uploadMotionChecks();
  uploadChecks();
  uploadDetailChecks();
}
