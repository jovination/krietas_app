/// Waits for two things at once. When one fails, its own error comes out, so
/// a page can still tell "offline" from other problems.
Future<(A, B)> both<A, B>(Future<A> a, Future<B> b) async {
  await Future.wait([a, b]);
  return (await a, await b);
}
