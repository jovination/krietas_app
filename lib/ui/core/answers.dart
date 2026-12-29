import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../domain/repositories/repositories.dart';

/// True when it was done. When it was not, the app already said why.
Future<bool> worked(Future<void> work) async {
  try {
    await work;
    return true;
  } on ApiException {
    return false;
  } on OfflineException {
    return false;
  }
}

/// Whether the app shows the made-up people and numbers of the design.
bool isSample(BuildContext context) =>
    Provider.of<AppData?>(context, listen: false)?.isSample ?? true;
