import 'package:supademy_mobile/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ActionFailure.language = 'en');

  test('a refusal the database is known to send is shown in the person\'s language', () {
    const e = ActionFailure('No class has that code. Check it with your teacher.');
    expect(e.message, e.raw);
    ActionFailure.language = 'am';
    expect(e.message, startsWith('በዚህ ኮድ'));
    ActionFailure.language = 'om';
    expect(e.message, startsWith('Koodii sanaan'));
    expect(e.raw, startsWith('No class')); // what is kept or compared stays as sent
  });

  test('other words stay as they are', () {
    ActionFailure.language = 'am';
    expect(const ActionFailure('notOpen').message, 'notOpen');
    expect(const ActionFailure('Something new').message, 'Something new');
  });
}
