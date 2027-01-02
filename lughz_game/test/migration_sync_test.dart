import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lughz/src/content.dart';
import 'package:lughz/src/models.dart';
import 'package:lughz/src/services/relation_logic.dart';

void main() {
  test('the latest content migration matches the bundled catalogue corrections', () {
    final sql = File('supabase/migrations/015_catalogue_content_sync.sql')
        .readAsStringSync();
    const correctedIds = {'W01L08', 'W02L48'};
    final correctedLevels = levels
        .where((level) => correctedIds.contains(level.id))
        .toList();

    expect(correctedLevels.map((level) => level.id).toSet(), correctedIds);
    expect(levelById('W01L08')?.type, PuzzleType.logicRiddle);
    for (final level in correctedLevels) {
      expect(sql, contains("'${level.id}'"), reason: level.id);
      expect(sql, contains(level.title), reason: level.id);
      expect(sql, contains(level.clue), reason: level.id);
      final answer = serverAnswerFor(level);
      expect(answer, isNotNull, reason: level.id);
      expect(sql, contains(answer!), reason: level.id);
    }
    expect(sql, isNot(contains('math_challenge')));
  });

  test('every bundled level ID is represented in the database migrations', () {
    final sql = StringBuffer();
    for (final name in [
      '003_full_game_systems.sql',
      '004_phase4_relations_admin.sql',
      '006_world_mode_expansion.sql',
      '007_catalogue_1000.sql',
      '014_remove_math_challenges.sql',
      '015_catalogue_content_sync.sql',
      '030_expand_catalogue_worlds_to_5000.sql',
      '031_expand_catalogue_stages_to_5000_part_01.sql',
      '032_expand_catalogue_stages_to_5000_part_02.sql',
      '033_expand_catalogue_stages_to_5000_part_03.sql',
      '034_expand_catalogue_stages_to_5000_part_04.sql',
    ]) {
      sql.write(File('supabase/migrations/$name').readAsStringSync());
    }
    final text = sql.toString();
    for (final level in levels) {
      expect(text.contains("'${level.id}'"), isTrue, reason: level.id);
    }
  });
}
