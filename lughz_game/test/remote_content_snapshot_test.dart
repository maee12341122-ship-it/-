import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/content.dart';
import 'package:lughz/src/bonus_crossword_levels.dart';
import 'package:lughz/src/services/remote_content_service.dart';

void main() {
  test('packaged catalogue is captured intact before any cloud refresh', () {
    final worldCount = worlds.length;
    final levelCount = levels.length;
    expect(worldCount, greaterThan(0));
    expect(levelCount, greaterThan(0));

    // Regression: the snapshot used to be taken after the lists were cleared,
    // which left the game with no worlds and no levels (grey screen).
    RemoteContentService.captureBundledCatalogue();

    expect(worlds.length, worldCount);
    expect(levels.length, levelCount + bundledPictureCrosswordLevels.length);
    expect(
      levels.where((level) => bundledCrosswordStageIds.contains(level.id)).length,
      bundledPictureCrosswordLevels.length,
    );
    // Every old world now has 50 original stages, five preserved crosswords,
    // and 45 additions. New worlds contain 100 stages each.
    expect(levelsForWorld(20), hasLength(100));
  });

  test('nextPlayableLevel always returns a level', () {
    expect(nextPlayableLevel(<String>{}).id, isNotEmpty);
  });
}
