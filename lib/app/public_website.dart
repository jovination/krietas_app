import 'package:flutter/services.dart';

typedef OpenWebsite = Future<bool> Function(Uri uri);
Future<bool> openInBrowser(Uri uri) async =>
    await const MethodChannel('krietas/browser')
        .invokeMethod<bool>('open', uri.toString()) ??
    false;
