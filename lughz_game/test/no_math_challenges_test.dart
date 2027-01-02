import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/content.dart';
import 'package:lughz/src/models.dart';
import 'package:lughz/src/services/remote_content_service.dart';

void main() {
  setUpAll(RemoteContentService.captureBundledCatalogue);

  test('the complete 5,000-stage bundled catalogue contains no math challenges', () {
    expect(levels, hasLength(5000));
    expect(levels.where((level) => level.type == PuzzleType.mathChallenge), isEmpty);
    expect(levels.where((level) => level.type == PuzzleType.numberPattern), isEmpty);
    expect(levels.where((level) => level.type == PuzzleType.sequenceChallenge), isEmpty);
    expect(activePuzzleTypes, isNot(contains(PuzzleType.mathChallenge)));
    expect(activePuzzleTypes, isNot(contains(PuzzleType.numberPattern)));
    expect(activePuzzleTypes, isNot(contains(PuzzleType.sequenceChallenge)));
    expect(activePuzzleTypes, hasLength(17));
    for (var world = 1; world <= 50; world++) {
      expect(levels.where((level) => level.world == world), hasLength(100));
    }
  });
}
