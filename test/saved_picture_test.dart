import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/saved_picture.dart';

void main() {
  const post =
      'https://krietas.com/api/v1/media/social-thumbnail?url=https%3A%2F%2Fa.cdninstagram.com%2Fx%3Fa%3D1%26b%3D2&v=3';

  test('a post picture is asked for in the size it is shown', () {
    final small = Uri.parse(smallPicture(post, 640)!);
    expect(small.path, '/_next/image');
    expect(small.queryParameters, {'url': post, 'w': '640', 'q': '75'});
    expect(webPicture(post, large: false), const SavedPicture(post, 640));
  });

  test('only public pictures stay on the phone', () {
    for (final private in [
      'https://kyc.t3.tigrisfiles.io/id.jpg?X-Amz-Signature=1',
      'https://kyc.t3.storage.dev/id.jpg',
      'https://example.com/a.jpg',
    ]) {
      expect(webPicture(private, large: false), isA<NetworkImage>());
    }
  });
}
