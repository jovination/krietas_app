import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin_page.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/widgets/pill_slider.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  campaignSliderFlows();
}

final _slider = find.byType(PillSlider);

Offset _point(WidgetTester t, double value) {
  final model = t.widget<PillSlider>(_slider);
  final rect = t.getRect(_slider);
  return Offset.lerp(
    rect.centerLeft + Offset(model.centerInset, 0),
    rect.centerRight - Offset(model.centerInset, 0),
    (value - model.min) / (model.max - model.min),
  )!;
}

// Inspect the real screen during the gesture as well as after release.
Future<void> _drag(
  Robot r, {
  required bool lower,
  required double to,
  required double snapped,
}) async {
  final t = r.t;
  await t.ensureVisible(_slider);
  await r.settle();
  final model = t.widget<PillSlider>(_slider);
  final boxes = find.descendant(
    of: _slider,
    matching: find.byType(DecoratedBox),
  );
  final pills = boxes
      .evaluate()
      .where(
        (e) =>
            ((e.widget as DecoratedBox).decoration as BoxDecoration)
                .boxShadow !=
            null,
      )
      .toList();
  expect(pills.length, model.startLabel == null ? 1 : 2);
  for (final e in boxes.evaluate()) {
    final box = e.widget as DecoratedBox;
    final style = box.decoration as BoxDecoration;
    final size = t.getSize(find.byWidget(box));
    if (style.boxShadow == null) {
      expect(size.height, 10);
      expect(style.borderRadius, BorderRadius.circular(5));
    } else {
      expect(size, const Size(42, 28));
      expect(style.color, Colors.white);
      expect(style.border, isNull);
      expect(
        style.boxShadow!.single,
        const BoxShadow(
          color: Color(0x1F000000),
          offset: Offset(0, 2),
          blurRadius: 4,
        ),
      );
    }
  }
  expect(t.getSize(_slider).height, 44);
  final values = model.values;
  final touch = await t.startGesture(
    _point(t, lower ? values.start : values.end),
  );
  final target = _point(t, to);
  await touch.moveTo(target);
  await t.pump();
  final active = lower ? pills.first : pills.last;
  expect(t.getCenter(find.byWidget(active.widget)).dx, closeTo(target.dx, 1));
  final expected = lower
      ? RangeValues(snapped, values.end)
      : RangeValues(values.start, snapped);
  expect(t.widget<PillSlider>(_slider).values, expected);
  await touch.up();
  await t.pump();
  expect(
    t.getCenter(find.byWidget(active.widget)).dx,
    closeTo(_point(t, snapped).dx, 1),
  );
}

class _BoundaryCampaigns extends SampleRepositories {
  _BoundaryCampaigns() : super(delay: Duration.zero);

  @override
  Future<AdminPage<AnyCampaign>> campaigns([
    AdminSearch search = everything,
  ]) async {
    final sample = (await super.campaigns()).first.hire!;
    return AdminPage.whole([
      for (final max in [400000, 400001, 1400000])
        (
          hire: BrandCampaign(
            id: 'case$max',
            stage: CampaignStage.open,
            campaign: sample.campaign.copyWith(
              title: 'Budget case $max',
              min: 50000,
              max: max,
            ),
          ),
          earn: null,
        ),
    ]);
  }
}

void campaignSliderFlows() {
  flow(
    'Post campaign budget and minimum followers keep their discrete values',
    Role.brand,
    '/b/post',
    (r) async {
      await r.type('Slider verification');
      await r.tap('Continue');
      await r.type('An original campaign brief for creators.');
      await r.tap('Continue');
      expect(
        r.t.widget<PillSlider>(_slider).values,
        const RangeValues(200000, 600000),
      );
      await _drag(r, lower: true, to: 342000, snapped: 350000);
      r.sees('TZS 350K – 600K');
      await r.tap('Continue');
      await r.tap('Continue');
      expect(r.t.widget<PillSlider>(_slider).values.end, 2);
      await _drag(r, lower: false, to: 3.8, snapped: 4);
      r.sees('50,000');
      final model = r.t.widget<PillSlider>(_slider);
      expect(model.format(model.values.end), '50,000 followers');
    },
  );
  flow(
    'Edit campaign updates the budget',
    Role.brand,
    '/b/campaigns/ramadan/edit',
    (r) async {
      await r.tap('Continue');
      await _drag(r, lower: false, to: 841000, snapped: 850000);
      r.sees('850K');
    },
  );
  for (final (role, path) in [
    (Role.creator, '/c/campaigns'),
    (null, '/guest/campaigns'),
  ]) {
    flow('Campaign filters at $path apply, reopen and clear', role, path, (
      r,
    ) async {
      await r.tap('Filters');
      await _drag(r, lower: true, to: 207000, snapped: 200000);
      r.sees('TZS 200K – TZS 1M');
      final show = find.textContaining(RegExp(r'^Show \d+ results?$'));
      await r.tap(r.t.widget<Text>(show).data!);
      await r.tap('Filters, on');
      r.sees('TZS 200K – TZS 1M');
      await r.tap('Clear');
      expect(
        r.t.widget<PillSlider>(_slider).values,
        const RangeValues(50000, 1000000),
      );
    });
  }
  testWidgets('Proposal price updates the fee and net payout', (t) async {
    final r = Robot(t);
    await r.open(
      Role.creator,
      '/c/campaigns/ocean/apply',
      data: SampleRepositories(delay: Duration.zero, jobs: []),
    );
    await _drag(r, lower: false, to: 752000, snapped: 750000);
    r.sees('TZS 750,000');
    r.sees('37,500');
    r.sees('712,500');
    await r.close();
  });
  flow(
    'Profile price range adjusts with reduced motion',
    Role.creator,
    '/c/price',
    (r) async {
      final dispatcher = r.t.view.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      await r.t.pump();
      expect(
        r.t.widget<PillSlider>(_slider).values,
        const RangeValues(200000, 700000),
      );
      await _drag(r, lower: false, to: 1390000, snapped: 1400000);
      r.sees('200K – 1.4M');
    },
  );

  testWidgets(
    'Admin range filters campaign maxima and retains strict open-ended presets',
    (t) async {
      final r = Robot(t);
      await r.open(Role.admin, '/a/campaigns', data: _BoundaryCampaigns());
      await r.tap('Filter');
      expect(
        t.widget<PillSlider>(_slider).values,
        const RangeValues(0, 1450000),
      );
      await r.tap('Up to TZS 400K');
      await r.tap('Show results');
      r.sees('Budget case 400000');
      r.misses('Budget case 400001');
      r.misses('Budget case 1400000');
      await r.tap('Filter');
      await r.tap('Above TZS 400K');
      await t.tapAt(_point(t, 400001));
      await t.pump();
      expect(t.widget<PillSlider>(_slider).values.start, 400001);
      await r.tap('Show results');
      r.misses('Budget case 400000');
      r.sees('Budget case 400001');
      r.sees('Budget case 1400000');
      await r.tap('Filter');
      await _drag(r, lower: false, to: 713000, snapped: 700000);
      expect(t.widget<PillSlider>(_slider).values.start, 400001);
      await _drag(r, lower: true, to: 207000, snapped: 200000);
      await r.tap('Show results');
      r.sees('Budget case 400000');
      r.sees('Budget case 400001');
      r.misses('Budget case 1400000');
      await r.tap('Filter');
      await r.tap('Up to TZS 400K');
      await t.tapAt(const Offset(5, 72));
      await r.settle();
      await r.tap('Filter');
      expect(
        t.widget<PillSlider>(_slider).values,
        const RangeValues(200000, 700000),
      );
      await r.tap('Clear');
      r.sees('Budget case 1400000');
      await r.close();
    },
  );
}
