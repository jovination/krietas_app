import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/uploads/upload.dart';
import 'package:krietas/domain/use_cases/format.dart';

void main() {
  test('web addresses are short', () {
    expect(shortSite('https://www.krietas.com/'), 'krietas.com');
    expect(shortSite('azaniafoods.co.tz'), 'azaniafoods.co.tz');
  });
  test('file names are short and keep their ending', () {
    const names = {
      'kyc/c2060cec-d7ef-442b-9098-aa69691f70f7_markup_109786 (1).jpg':
          'markup_109786….jpg',
      '1cb42c48-75b4-4257-b25d-6f571be4d318_20250506_190300 (1).jpg':
          '20250506_19030….jpg',
      'file:///private/nida-card.jpg': 'nida-card.jpg',
      'Version 2': 'Version 2',
    };
    names.forEach((from, to) => expect(shortFile(from), to));
    expect(shortFile(null), '');
  });
}
