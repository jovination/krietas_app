/// An entry of the activity log without ids and system words.
String plainLog(String text) {
  final short = const {
    'An outgoing message appeared in the mailbox.': 'Email sent',
    'Mailbox received an email.': 'Email received',
    'An incoming email was filtered.': 'Email filtered',
    'An administrator opened an identity document': 'Identity document opened',
  }[text];
  if (short != null) return short;
  final hook = RegExp(r'^Snippe webhook: ([a-z_.]+) \(flow=([a-z_]*)')
      .firstMatch(text);
  if (hook != null) {
    final what = switch (hook[2]) {
      'kyc_fee' => 'Badge payment',
      'escrow_fund' => 'Project funding',
      'earn_fund' => 'Create and earn funding',
      'creator_withdraw' => 'Withdrawal',
      'test_payment' => 'Test payment',
      _ => 'Payment',
    };
    return '$what ${hook[1]!.split('.').last.replaceAll('_', ' ')}';
  }
  final joined = RegExp(r'^New (\w+) account registered: (.+) \([^()]*\)$')
      .firstMatch(text);
  if (joined != null) return '${joined[2]!.trim()} joined as a ${joined[1]}';
  final checked = RegExp(
    r'^Admin (verified|unverified|deleted) (\w+?)(?: account)? '
    r'[0-9a-f]{8}-[0-9a-f-]{27}$',
  ).firstMatch(text);
  if (checked != null) {
    final who = checked[2]!;
    final name = '${who[0].toUpperCase()}${who.substring(1)}';
    return switch (checked[1]) {
      'verified' => '$name verified',
      'unverified' => '$name verification removed',
      _ => '$name account deleted',
    };
  }
  return text
      .replaceAll(RegExp(r' ?\b[0-9a-f]{8}-[0-9a-f-]{27}\b'), '')
      .replaceAll('profile fields: ', 'profile: ')
      .trim();
}
