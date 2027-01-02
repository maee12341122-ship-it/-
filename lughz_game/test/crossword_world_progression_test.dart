import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/bonus_crossword_levels.dart';
import 'package:lughz/src/content.dart';
import 'package:lughz/src/services/remote_content_service.dart';

void main() {
  setUpAll(() {
    RemoteContentService.captureBundledCatalogue();
  });

  test('five crossword challenges are optional and do not relock an unlocked world', () {
    final worldOneBase = levelsForWorld(1)
        .where((level) => level.number <= 50)
        .map((level) => level.id)
        .toSet();

    expect(worldOneBase, hasLength(50));
    expect(isWorldUnlocked(2, worldOneBase), isTrue);

    final firstCrossword = bundledPictureCrosswordLevels
        .singleWhere((level) => level.id == 'W01X01');
    final secondCrossword = bundledPictureCrosswordLevels
        .singleWhere((level) => level.id == 'W01X02');

    expect(isLevelUnlocked(firstCrossword, worldOneBase), isTrue);
    expect(isLevelUnlocked(secondCrossword, worldOneBase), isFalse);

    final afterStandardStage = nextPlayableLevelAfter('W01L50', worldOneBase);
    expect(afterStandardStage, isNotNull,
        reason: 'finishing the original stage 50 must have a next world');
    final standardNext = afterStandardStage!;
    expect(standardNext.world, 2,
        reason: 'finishing the original stage 50 must advance to the next world');
    expect(standardNext.number, 1);

    final afterFirstCrossword = {...worldOneBase, firstCrossword.id};
    expect(isWorldUnlocked(2, afterFirstCrossword), isTrue,
        reason: 'optional crosswords must never relock later worlds');
    expect(isLevelUnlocked(secondCrossword, afterFirstCrossword), isTrue);
    final nextOptionalCrossword =
        nextPlayableLevelAfter(firstCrossword.id, afterFirstCrossword);
    expect(nextOptionalCrossword, isNotNull,
        reason: 'the optional crossword sequence must have a next stage');
    expect(nextOptionalCrossword!.id, secondCrossword.id,
        reason: 'players who enter the optional mode continue through its five stages');

    expect(levelsForWorld(1), hasLength(100));
    expect(levelsForWorld(20), hasLength(100));
  });

  test('the bundled catalogue has exactly 5,000 stages and preserves all original IDs', () {
    expect(levels, hasLength(5000));
    expect(levels.map((level) => level.id).toSet(), hasLength(5000));
    expect(levels.where(isWorldCrosswordBonus), hasLength(100));
    // A regular crossword-mode stage in a new world remains part of its
    // standard 100-stage sequence, even when its number is 51..55.
    final world27Stage51 =
        levelsForWorld(27).singleWhere((level) => level.number == 51);
    expect(world27Stage51.type, PuzzleType.crossword);
    expect(isWorldCrosswordBonus(world27Stage51), isFalse);
    expect(levels.where(isOptionalExpansionStage), hasLength(900));
    expect(worlds.every((world) => world.levelCount == 100), isTrue);
    for (final world in worlds) {
      expect(
        levelsForWorld(world.id).where(isWorldCrosswordBonus),
        hasLength(world.id <= 20 ? 5 : 0),
        reason: 'legacy worlds retain five optional crosswords; new worlds do not invent bonus records',
      );
    }
  });
}
