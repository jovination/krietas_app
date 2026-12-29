import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';

/// The code for a step that 2-step verification protects. It is empty when
/// that is off, and null when the person stopped.
Future<String?> askTwoStep(BuildContext context) async {
  if (isSample(context)) return '';
  var on = false;
  final known = await worked(() async {
    on = (await context.read<AccountRepository>().account()).twoStep;
  }());
  if (!context.mounted) return null;
  if (!known) {
    toast(context, 'That didn’t work. Please try again.', icon: KIcons.help);
    return null;
  }
  return on ? askCode(context) : '';
}

/// Asks for a code from the authenticator app, or a backup code.
Future<String?> askCode(BuildContext context) =>
    showSheet<String>(context, 'Confirm it’s you', (sheet) {
      var code = '';
      return StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          KText(
            'From your authenticator app, or a backup code.',
            r(14),
            color: sheet.k.muted,
          ),
          Field(
            'Code',
            hint: '000000',
            keyboard: TextInputType.visiblePassword,
            onChanged: (v) => set(() => code = v.trim()),
          ),
          Btn(
            'Continue',
            () => Navigator.pop(sheet, code),
            enabled: code.length >= 6,
          ),
        ]),
      );
    });
