import '../data/api/api_creator.dart' show appRoute;
import '../domain/models/models.dart';

/// The page of the app for a page of krietas.com that opened it. Null when
/// [uri] is already an address of the app. The Android manifest and the
/// website's lib/app-links.ts list the same pages.
String? webLink(Uri uri, Role? role) {
  final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
  return switch (parts) {
    ['r', final code, ...] =>
      role == null
          ? Uri(path: '/invited', queryParameters: {'code': code}).toString()
          : '/',
    ['creator', 'campaigns', final id, ...] =>
      '/campaigns/${Uri.encodeComponent(id)}',
    ['creator', 'brands', final id, ...] =>
      '/people/${Uri.encodeComponent(id)}',
    ['creator' || 'brand' || 'admin', ...] =>
      role == null ? '/welcome' : appRoute(role, '$uri'),
    _ => null,
  };
}
