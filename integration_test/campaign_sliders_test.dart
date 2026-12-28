import 'package:integration_test/integration_test.dart';

import '../test/flows/campaign_sliders_test.dart';
import '../test/flows/creator_filter_slider_test.dart';
import '../test/flows/helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;
  campaignSliderFlows();
  creatorFilterFlows();
}
