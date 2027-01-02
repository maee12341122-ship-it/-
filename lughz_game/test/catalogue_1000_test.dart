import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/content.dart';
import 'package:lughz/src/generated_catalogue_1000.dart';
import 'package:lughz/src/generated_catalogue_5000_additions.dart';
import 'package:lughz/src/services/remote_content_service.dart';
import 'package:lughz/src/models.dart';
import 'package:lughz/src/services/relation_logic.dart';

bool _hasMazePath(PuzzleLevel level) {
  final pending = <int>[level.mazeStart];
  final visited = <int>{level.mazeStart};
  while (pending.isNotEmpty) {
    final current = pending.removeAt(0);
    if (current == level.mazeEnd) return true;
    final row = current ~/ level.mazeCols;
    final col = current % level.mazeCols;
    final neighbours = <int>[
      if (row > 0) current - level.mazeCols,
      if (row + 1 < level.mazeRows) current + level.mazeCols,
      if (col > 0) current - 1,
      if (col + 1 < level.mazeCols) current + 1,
    ];
    for (final next in neighbours) {
      if (!level.mazeBlocked.contains(next) && visited.add(next)) {
        pending.add(next);
      }
    }
  }
  return false;
}

void main() {
  setUpAll(RemoteContentService.captureBundledCatalogue);

  group('LUGHZ global catalogue — 5,000 stages including optional crosswords', () {
    test('has exactly 50 worlds and 5,000 unique stable stage IDs', () {
      expect(worlds.length, 50);
      expect(levels.length, 5000);
      expect(levels.map((level) => level.id).toSet().length, 5000);
      expect(worlds.map((world) => world.id).toSet(),
          {for (var id = 1; id <= 50; id++) id});
    });

    test('every world has 100 standard stages without changing original slots', () {
      for (final world in worlds) {
        final stages = levelsForWorld(world.id);
        expect(world.levelCount, 100, reason: world.name);
        expect(stages.length, 100, reason: world.name);
        final expectedNumbers = <int>{for (var number = 1; number <= 100; number++) number};
        expect(stages.map((stage) => stage.number).toSet(),
            expectedNumbers, reason: world.name);
      }
    });

    test('adds exactly 3,900 levels with balanced modes and difficulty per world', () {
      expect(generatedCatalogue5000Additions.length, 3900);
      expect(generatedCatalogue5000Additions.map((stage) => stage.id).toSet().length, 3900);
      for (final world in worlds) {
        final added = generatedCatalogue5000Additions.where((stage) => stage.world == world.id).toList();
        expect(added.length, world.id <= 20 ? 45 : 100, reason: world.name);
        final modeCounts = <PuzzleType, int>{};
        for (final stage in added) {
          modeCounts.update(stage.type, (count) => count + 1, ifAbsent: () => 1);
        }
        expect(modeCounts.keys.toSet(), activePuzzleTypes, reason: world.name);
        final counts = modeCounts.values;
        expect(counts.reduce((a, b) => a > b ? a : b) - counts.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(1), reason: world.name);
        final difficultyCounts = <int, int>{for (var d = 1; d <= 5; d++) d: added.where((s) => s.difficulty == d).length};
        expect(difficultyCounts, {for (var d = 1; d <= 5; d++) d: world.id <= 20 ? 9 : 20}, reason: world.name);
      }
    });

    test('keeps every pre-existing stage ID and stage number intact', () {
      final addedIds = generatedCatalogue5000Additions.map((stage) => stage.id).toSet();
      final baseIds = levels.where((stage) => !addedIds.contains(stage.id)).map((stage) => stage.id).toSet();
      expect(baseIds.length, 1100, reason: '1,000 original stages + 100 bundled crosswords remain intact');
      expect(baseIds.intersection(addedIds), isEmpty);
      for (var world = 1; world <= 20; world++) {
        final original = levels.where((stage) => stage.world == world && stage.number <= 50).toList();
        expect(original.map((stage) => stage.number).toSet(),
            {for (var number = 1; number <= 50; number++) number});
      }
    });

    test('every world has beginner, intermediate and hard stages', () {
      for (final world in worlds) {
        final stages = levelsForWorld(world.id);
        expect(stages.any((stage) => stage.difficulty <= 2), isTrue,
            reason: '${world.name} has no beginner stages');
        expect(stages.any((stage) => stage.difficulty == 3), isTrue,
            reason: '${world.name} has no intermediate stages');
        expect(stages.any((stage) => stage.difficulty >= 4), isTrue,
            reason: '${world.name} has no hard stages');
      }
    });

    test('World 16 difficulty progresses from beginner to hard without changing stage IDs', () {
      final stages = levelsForWorld(16)
        ..sort((a, b) => a.number.compareTo(b.number));
      expect(stages.length, 100);
      for (final stage in stages.where((stage) => stage.number <= 50)) {
        final expected = 1 + ((stage.number - 1) ~/ 10);
        expect(stage.difficulty, expected, reason: stage.id);
      }
    });

    test('every world contains all 17 non-math engines at least twice', () {
      for (final world in worlds) {
        final counts = <PuzzleType, int>{};
        for (final level in levelsForWorld(world.id)) {
          counts.update(level.type, (value) => value + 1, ifAbsent: () => 1);
        }
        expect(counts.keys.toSet(), activePuzzleTypes,
            reason: world.name);
        for (final mode in activePuzzleTypes) {
          expect(counts[mode] ?? 0, greaterThanOrEqualTo(2),
              reason: '${world.name}: ${mode.label}');
        }
      }
    });

    test('all stages have unique IDs, progressive difficulty and two hints', () {
      for (final level in levels) {
        expect(level.id.trim(), isNotEmpty, reason: level.id);
        expect(level.difficulty, inInclusiveRange(1, 5), reason: level.id);
        expect(level.title.trim(), isNotEmpty, reason: level.id);
        expect(level.clue.trim(), isNotEmpty, reason: level.id);
        expect(level.hint.trim(), isNotEmpty, reason: level.id);
        expect(level.secondHint.trim(), isNotEmpty, reason: level.id);
        expect(level.secondHint, isNot(level.hint), reason: level.id);
        expect(levelsForWorld(level.world).contains(level), isTrue,
            reason: level.id);
      }
    });

    test('generated questions are direct and do not repeat country branding', () {
      final generated = generatedCatalogueLevels;
      for (final level in generated) {
        expect(level.clue.length, lessThanOrEqualTo(120), reason: level.id);
        expect(level.clue, isNot(contains('رحلة السعودية')), reason: level.id);
        expect(level.title, isNot(contains('السعودية')), reason: level.id);
      }
    });

    test('choice modes point to a real option as the correct answer', () {
      const modes = {
        PuzzleType.visualPattern,
        PuzzleType.quickChoice,
        PuzzleType.logicRiddle,
        PuzzleType.oddOneOut,
        PuzzleType.pictureLogic,
        PuzzleType.commonLink,
      };
      for (final level in levels.where((item) => modes.contains(item.type))) {
        expect(level.options.length, greaterThanOrEqualTo(4), reason: level.id);
        expect(level.correctChoice, inInclusiveRange(0, level.options.length - 1),
            reason: level.id);
        expect(level.options[level.correctChoice], level.answer,
            reason: level.id);
      }
    });

    test('memory decks contain complete pairs and maze endpoints are reachable', () {
      for (final level in levels.where((item) => item.type == PuzzleType.memoryMatch)) {
        expect(level.memoryCards.length, greaterThanOrEqualTo(8), reason: level.id);
        expect(level.memoryCards.length.isEven, isTrue, reason: level.id);
        for (final card in level.memoryCards.toSet()) {
          expect(level.memoryCards.where((item) => item == card).length, 2,
              reason: level.id);
        }
      }
      for (final level in levels.where((item) => item.type == PuzzleType.mazePath)) {
        expect(level.mazeRows * level.mazeCols, greaterThan(0), reason: level.id);
        expect(level.mazeBlocked.contains(level.mazeStart), isFalse,
            reason: level.id);
        expect(level.mazeBlocked.contains(level.mazeEnd), isFalse,
            reason: level.id);
        expect(_hasMazePath(level), isTrue, reason: level.id);
      }
    });

    test('relationship puzzles have consistent internal answers', () {
      for (final level in levels.where((item) => item.type == PuzzleType.connectPairs)) {
        expect(level.pairs.length, inInclusiveRange(4, 6), reason: level.id);
        expect(level.pairs.map((pair) => pair.left).toSet().length,
            level.pairs.length, reason: level.id);
        expect(level.pairs.map((pair) => pair.right).toSet().length,
            level.pairs.length, reason: level.id);
        expect(level.answer, pairsAnswer(level.pairs), reason: level.id);
      }
      for (final level in levels.where((item) => item.type == PuzzleType.multiSelect)) {
        expect(level.groupItems.toSet().length, level.groupItems.length,
            reason: level.id);
        expect(level.correctIndexes.toSet().length, level.correctIndexes.length,
            reason: level.id);
        expect(level.correctIndexes.length, greaterThanOrEqualTo(2),
            reason: level.id);
        for (final index in level.correctIndexes) {
          expect(index, inInclusiveRange(0, level.groupItems.length - 1),
              reason: level.id);
        }
        expect(level.answer, selectionAnswer(level.groupItems, level.correctIndexes),
            reason: level.id);
      }
      for (final level in levels.where((item) => item.type == PuzzleType.sequenceOrder)) {
        expect(level.groupItems.length, greaterThanOrEqualTo(4),
            reason: level.id);
        expect(level.groupItems.toSet().length, level.groupItems.length,
            reason: level.id);
        expect(level.answer, orderAnswer(level.groupItems), reason: level.id);
      }
    });
  });
}
