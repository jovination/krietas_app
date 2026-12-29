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
    expect(webPicture(post, side: 500), SavedPicture(post, 640));
  });

  test('only public pictures stay on the phone', () {
    for (final private in [
      'https://kyc.t3.tigrisfiles.io/id.jpg?X-Amz-Signature=1',
      'https://kyc.t3.storage.dev/id.jpg',
      'https://example.com/a.jpg',
    ]) {
      expect(webPicture(private, side: 500), isA<NetworkImage>());
    }
  });

  test('a face asks for less than a cover', () {
    final sizes = [
      for (final side in [46.0 * 2.6, 200.0 * 2.6, 402.0 * 3])
        (webPicture(post, side: side) as SavedPicture).width,
    ];
    expect(sizes, [256, 640, 1200]);
  });

  test('a new signature is the same picture, another post is not', () {
    String at(String path, String sign) =>
        'https://krietas.com/api/v1/media/social-thumbnail?url='
        '${Uri.encodeQueryComponent('https://p16.tiktokcdn.com/$path?dr=1&x-expires=$sign&x-signature=$sign')}&v=3';
    final one = SavedPicture(at('a.webp', '1'), 640);
    expect(SavedPicture(at('a.webp', '2'), 640), one);
    expect(SavedPicture(at('a.webp', '2'), 640).hashCode, one.hashCode);
    expect(SavedPicture(at('b.webp', '1'), 640), isNot(one));
    expect(SavedPicture(at('a.webp', '1'), 256), isNot(one));
  });

  test('only our public videos get a still', () {
    const at = 'https://krietas-platform-portfolio.t3.tigrisfiles.io/a/b.mp4';
    expect(isPublicVideo(at), isTrue);
    expect(webPicture(at, side: 500), SavedPicture(at, 640));
    for (final other in [
      '$at?X-Amz-Signature=1',
      'https://example.com/b.mp4',
      'https://krietas-platform-portfolio.t3.tigrisfiles.io/a/b.jpg',
    ]) {
      expect(isPublicVideo(other), isFalse);
    }
  });
}
