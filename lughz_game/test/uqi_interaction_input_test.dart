import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/services/uqi_interaction_input.dart';

void main() {
  group('UqiInteractionInput.parseItems', () {
    test('keeps only items with stable ids and nonempty labels', () {
      final items = UqiInteractionInput.parseItems([
        {'id': 'a', 'text': 'العنصر أ'},
        {'id': '', 'text': 'بدون معرّف'},
        {'id': 'c', 'text': '  '},
        {'id': 'b', 'text': 'العنصر ب'},
        'not-an-item',
      ]);

      expect(items.map((item) => item['id']), ['a', 'b']);
    });

    test('returns an empty list for a missing payload', () {
      expect(UqiInteractionInput.parseItems(null), isEmpty);
    });
  });

  group('UqiInteractionInput.matchingAnswer', () {
    final left = [
      {'id': 'a', 'text': 'المثلث'},
      {'id': 'b', 'text': 'المربع'},
      {'id': 'c', 'text': 'الخماسي'},
    ];
    final right = [
      {'id': '3', 'text': 'ثلاثة أضلاع'},
      {'id': '4', 'text': 'أربعة أضلاع'},
      {'id': '5', 'text': 'خمسة أضلاع'},
    ];

    test('serializes a complete one-to-one mapping in left-item order', () {
      expect(
        UqiInteractionInput.matchingAnswer(
          leftItems: left,
          rightItems: right,
          selections: {'a': '3', 'b': '4', 'c': '5'},
        ),
        'a=3,b=4,c=5',
      );
    });

    test('rejects incomplete selections', () {
      expect(
        UqiInteractionInput.matchingAnswer(
          leftItems: left,
          rightItems: right,
          selections: {'a': '3', 'b': '4'},
        ),
        isNull,
      );
    });

    test('rejects duplicate right-side assignments', () {
      expect(
        UqiInteractionInput.matchingAnswer(
          leftItems: left,
          rightItems: right,
          selections: {'a': '3', 'b': '3', 'c': '5'},
        ),
        isNull,
      );
    });

    test('rejects an unknown right-side id', () {
      expect(
        UqiInteractionInput.matchingAnswer(
          leftItems: left,
          rightItems: right,
          selections: {'a': '3', 'b': '4', 'c': 'x'},
        ),
        isNull,
      );
    });
  });

  group('UqiInteractionInput.sequenceAnswer', () {
    test('serializes the visible order using stable ids', () {
      expect(
        UqiInteractionInput.sequenceAnswer([
          {'id': 'second', 'text': 'الخطوة الثانية'},
          {'id': 'first', 'text': 'الخطوة الأولى'},
          {'id': 'third', 'text': 'الخطوة الثالثة'},
        ]),
        'second,first,third',
      );
    });

    test('rejects repeated item ids', () {
      expect(
        UqiInteractionInput.sequenceAnswer([
          {'id': 'one', 'text': 'الأولى'},
          {'id': 'one', 'text': 'مكررة'},
        ]),
        isNull,
      );
    });

    test('rejects a sequence with fewer than two items', () {
      expect(
        UqiInteractionInput.sequenceAnswer([
          {'id': 'one', 'text': 'الأولى'},
        ]),
        isNull,
      );
    });
  });
}
