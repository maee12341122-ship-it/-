#!/usr/bin/env python3
"""Dependency-free preflight for the LUGHZ recovery/reward/picture-crossword release.

This supplements (never replaces) flutter analyze, flutter test, and applying SQL
migrations to a staging Supabase project.
"""
from __future__ import annotations

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
checks: list[tuple[str, bool, str]] = []


def record(name: str, ok: bool, detail: str = "") -> None:
    checks.append((name, ok, detail))


def read(path: str) -> str:
    file = ROOT / path
    if not file.is_file():
        raise FileNotFoundError(path)
    return file.read_text(encoding="utf-8")


def transaction_ok(sql: str) -> bool:
    return (
        len(re.findall(r"^\s*begin\s*;", sql, re.I | re.M)) == 1
        and len(re.findall(r"^\s*commit\s*;", sql, re.I | re.M)) == 1
        and sql.count("$$") % 2 == 0
    )


try:
    progress = read("lib/src/services/progress_service.dart")
    sessions = read("lib/src/services/level_session_service.dart")
    sync = read("lib/src/services/sync_service.dart")
    profile = read("lib/src/screens/profile_screen.dart")
    economy = read("lib/src/widgets/player_economy_bar.dart")
    puzzle = read("lib/src/screens/puzzle_screen.dart")
    remote_puzzle = read("lib/src/screens/remote_puzzle_screen.dart")
    remote_content = read("lib/src/services/remote_content_service.dart")
    ads = read("lib/src/services/rewarded_hint_ads.dart")
    competition = read("lib/src/screens/competition_screen.dart")
    crosswords = read("lib/src/bonus_crossword_levels.dart")
    models = read("lib/src/models.dart")
    home = read("lib/src/screens/home_screen.dart")
    main_dart = read("lib/main.dart")
    root_codemagic = (ROOT.parent / "codemagic.yaml").read_text(encoding="utf-8")
    sql021 = read("supabase/migrations/021_rewards_recovery_sessions.sql")
    sql022 = read("supabase/migrations/022_picture_crossword_stages.sql")
    sql023 = read("supabase/migrations/023_distributed_crossword_worlds.sql")
    sql024 = read("supabase/migrations/024_leaderboard_security_hardening.sql")
    sql025 = read("supabase/migrations/025_database_performance_indexes.sql")
    sql026 = read("supabase/migrations/026_profile_rls_with_check_initplan.sql")
    sql027 = read("supabase/migrations/027_merge_published_admin_read_policies.sql")
    sql028 = read("supabase/migrations/028_admin_cms_game_types_alignment.sql")
    sql029 = read("supabase/migrations/029_rebalance_puzzle_mode_distribution.sql")
    sql030 = read("supabase/migrations/030_expand_catalogue_worlds_to_5000.sql")
    sql031_034 = [
        read(f"supabase/migrations/{version:03d}_expand_catalogue_stages_to_5000_part_{part:02d}.sql")
        for part, version in enumerate(range(31, 35), start=1)
    ]
    sql_stage_batches = "\n".join(sql031_034)
    sql035_038 = [
        read(f"supabase/migrations/{version:03d}_refresh_new_catalogue_content_part_{part:02d}.sql")
        for part, version in enumerate(range(35, 39), start=1)
    ]
    sql_refresh_text = "\n".join(sql035_038)
    expansion_script = read("tool/generate_catalogue_5000.py")
    expansion_dart = read("lib/src/generated_catalogue_5000_additions.dart")
    expansion_worlds = read("lib/src/content_expansion_worlds.dart")
    expansion_csv = read("docs/CATALOGUE_5000_ADDITIONS.csv")
    catalogue = read("lib/src/content.dart")
    puzzle_screen = read("lib/src/screens/puzzle_screen.dart")
    remote_puzzle_screen = read("lib/src/screens/remote_puzzle_screen.dart")
    pubspec = read("pubspec.yaml")
    codemagic = read("codemagic.yaml")
    readme = read("README.md")
    build_guide = read("docs/BUILD_AND_PUBLISH_AR.md")
    gitignore = read(".gitignore")
    cloud = read("lib/src/services/cloud_service.dart")
    cloud_tests = read("test/cloud_service_config_test.dart")
    progress_tests = read("test/hint_progress_test.dart")
    android_manifest = read("android/app/src/main/AndroidManifest.xml")
    crossword_engine = read("lib/src/screens/crossword_grid_engine.dart")
    world_detail = read("lib/src/screens/world_detail_screen.dart")

    record("021 reward/recovery migration is transactional", transaction_ok(sql021))
    record("022 picture crossword migration is transactional", transaction_ok(sql022))
    record("024 leaderboard hardening is transactional", transaction_ok(sql024))
    record("024 uses an invoker-security leaderboard without public profile names",
           "security_invoker = true" in sql024
           and "null::text as display_name" in sql024
           and "get_competition_player_names_secure" in sql024)
    record("024 revokes direct API execution of Auth trigger functions",
           all(f"revoke all on function public.{name}()" in sql024
               for name in ["on_user_created", "on_lughz_user_created_stats", "lughz_account_bootstrap_v1"]))
    record("025 performance migration is transactional", transaction_ok(sql025))
    record("025 indexes all 29 previously unindexed foreign keys",
           len(re.findall(r"(?im)^create index if not exists idx_", sql025)) == 29)
    record("025 optimizes 18 existing RLS policies without deleting player data",
           len(re.findall(r"(?im)^alter policy ", sql025)) == 18
           and "select auth.uid()" in sql025
           and "delete from public." not in sql025.lower())
    record("026 applies the RLS init-plan optimization to both profile UPDATE checks",
           transaction_ok(sql026)
           and "using (id = (select auth.uid()))" in sql026
           and "with check (id = (select auth.uid()))" in sql026)
    record("027 merges public/admin SELECT policies without granting writes",
           transaction_ok(sql027)
           and all(name in sql027 for name in ["public.worlds", "public.levels", "public.seasons", "public.game_events"])
           and sql027.count("to anon") == 4
           and "public.is_lughz_admin()" in sql027
           and not re.search(r"(?im)^grant\s+(insert|update|delete|all)", sql027))
    cms_new_allowlist = sql028.split("$new$", 2)[1] if "$new$" in sql028 else ""
    record("028 CMS type allowlist is transactional and excludes retired game modes",
           transaction_ok(sql028)
           and all(f"'{name}'" in cms_new_allowlist for name in [
               "picture_word", "letter_grid", "proverb", "crossword", "treasure",
               "password", "memory_match", "visual_pattern", "quick_choice",
               "logic_riddle", "maze_path", "odd_one_out", "picture_logic",
               "connect_pairs", "common_link", "multi_select", "sequence_order",
           ])
           and all(f"'{name}'" not in cms_new_allowlist for name in [
               "number_pattern", "math_challenge", "sequence_challenge",
           ]))
    level_values_029 = sql029.split(
        ") as r(id, game_type, difficulty, title, clue, public_payload, hint_first, hint_second)",
        1,
    )[0]
    answer_values_029 = sql029.split("insert into private.level_answers", 1)[-1].split(
        ") as seed(id, answer)", 1,
    )[0]
    record("029 rebalances generated active puzzle modes in a forward-only transaction",
           transaction_ok(sql029)
           and len(re.findall(r"(?im)^\s*\('W\d{2}L\d{2}'", level_values_029)) == 867
           and len(re.findall(r"(?im)^\s*\('W\d{2}L\d{2}'", answer_values_029)) == 867
           and "is_live_managed = false" in sql029
           and "private.level_answers" in sql029)
    record("029 never deletes player progress or changes stable IDs/level slots",
           "delete from" not in sql029.lower()
           and not re.search(r"(?im)^\s*set\s+(id|level_number)\s*=", sql029))
    world_seed_030 = sql030.split("insert into _lughz_5000_world_seed values", 1)[-1].split(";", 1)[0]
    world_ids_030 = re.findall(r"\((2[1-9]|[34][0-9]|50),", world_seed_030)
    stage_ids_031_034 = re.findall(r"\('W\d{2}L\d{2,3}',\s*\d+,\s*\d+", sql_stage_batches)
    record("030 adds 30 new published worlds in an additive transaction",
           transaction_ok(sql030)
           and len(world_ids_030) == 30
           and len(set(world_ids_030)) == 30
           and "insert into public.worlds" in sql030
           and "on conflict(id) do nothing" in sql030.lower()
           and "delete from" not in sql030.lower()
           and "update public.worlds" not in sql030.lower())
    record("031-034 add exactly 3,900 stages in bounded, individually atomic migrations",
           len(sql031_034) == 4
           and len(stage_ids_031_034) == 3900
           and len(set(stage_ids_031_034)) == 3900
           and all(transaction_ok(batch) for batch in sql031_034)
           and all((ROOT / f"supabase/migrations/{version:03d}_expand_catalogue_stages_to_5000_part_{part:02d}.sql").stat().st_size < 900_000
                   for part, version in enumerate(range(31, 35), start=1)))
    record("stage answers remain private and no player economy/progress is touched",
           all("insert into private.level_answers" in batch for batch in sql031_034)
           and all("on conflict(id) do nothing" in batch.lower() for batch in sql031_034)
           and all("delete from" not in batch.lower() for batch in sql031_034)
           and all("update public.levels" not in batch.lower() for batch in sql031_034)
           and all("update public.worlds" not in batch.lower() for batch in sql031_034)
           and all("wallet_ledger" not in batch and "player_progress" not in batch for batch in sql031_034)
           and "accepted_answer" not in sql030
           and "private.level_answers" not in sql030)
    refresh_stage_ids = re.findall(r"\('W\d{2}L\d{2,3}',\s*\d+,\s*\d+,", sql_refresh_text)
    record("035-038 refresh exactly the 3,900 added prompts in bounded atomic batches",
           len(sql035_038) == 4
           and len(refresh_stage_ids) == 3900
           and len(set(refresh_stage_ids)) == 3900
           and all(transaction_ok(batch) for batch in sql035_038)
           and all((ROOT / f"supabase/migrations/{version:03d}_refresh_new_catalogue_content_part_{part:02d}.sql").stat().st_size < 900_000
                   for part, version in enumerate(range(35, 39), start=1)))
    record("035-038 abort on progress or wallet activity and update only new-stage content",
           all("join public.player_progress" in batch for batch in sql035_038)
           and all("join public.wallet_ledger" in batch for batch in sql035_038)
           and all("update public.levels" in batch and "update private.level_answers" in batch for batch in sql035_038)
           and all("is_live_managed=false" in batch for batch in sql035_038)
           and all("world_id between 1 and 20 and s.level_number between 56 and 100" in batch for batch in sql035_038)
           and all("world_id between 21 and 50 and s.level_number between 1 and 100" in batch for batch in sql035_038)
           and all("update public.player_progress" not in batch.lower()
                   and "update public.wallets" not in batch.lower()
                   and "update public.wallet_ledger" not in batch.lower()
                   and "delete from" not in batch.lower() for batch in sql035_038)
           and all("public_payload ?|" in batch for batch in sql035_038))
    record("5000-stage generator enforces unique prompts across every substantive mode",
           "QUICK_CASES.extend(build_extra_quick_cases_50())" in expansion_script
           and "PICTURE_CASES.extend(EXTRA_PICTURE_CASES_63)" in expansion_script
           and '"pictureWord": 190' in expansion_script
           and '"letterGrid": 190' in expansion_script
           and '"crossword": 190' in expansion_script
           and '"treasure": 190' in expansion_script
           and '"password": 190' in expansion_script
           and '"visualPattern": 180' in expansion_script
           and '"logicRiddle": 180' in expansion_script
           and '"connectPairs": 180' in expansion_script
           and '"quickChoice": 75' in expansion_script
           and '"pictureLogic": 70' in expansion_script
           and '"proverb": 70' in expansion_script
           and '"oddOneOut": 75' in expansion_script
           and '"commonLink": 75' in expansion_script
           and '"multiSelect": 75' in expansion_script
           and '"sequenceOrder": 75' in expansion_script
           and "len(memory_decks) < 200" in expansion_script
           and "len(maze_layouts) < 200" in expansion_script
           and "len(pair_configurations) < 180" in expansion_script
           and "catalogue_stage_rank(world, number)" in expansion_script)
    dart_stage_ids = re.findall(r"""(?m)^\s*id:\s*["'](W\d{2}L\d{2,3})["']""", expansion_dart)
    record("local offline bundle contains 3,900 unique generated stage IDs",
           len(dart_stage_ids) == 3900
           and len(set(dart_stage_ids)) == 3900
           and expansion_dart.count("PuzzleLevel(") == 3900)
    record("30 additional worlds are bundled locally and catalogue source is balanced",
           expansion_worlds.count("WorldInfo(") == 30
           and "len(stages) != 3900" in expansion_script
           and "ACTIVE_TYPE_ORDER" in expansion_script
           and len(expansion_csv.splitlines()) == 3901)
    record("the app registers the 5,000-stage additions and retains optional crosswords",
           "generatedCatalogue5000Additions" in catalogue
           and "expansionWorlds" in catalogue
           and "isOptionalExpansionStage" in catalogue
           and "if (isWorldCrosswordBonus(level)) continue;" in catalogue)
    record("cloud refresh preserves the packaged expansion until migrations 030-034 are published",
           "world.id >= 21 && world.id <= 50" in remote_content
           and "isOptionalExpansionStage(level)" in remote_content
           and "level.world >= 21 && level.world <= 50" in remote_content)
    record("app progression orders main stages by difficulty and keeps bonus crosswords last",
           "levelsForWorld(int worldId)" in catalogue
           and "_compareWorldProgression" in catalogue
           and "isWorldCrosswordBonus" in catalogue
           and "int levelSequenceNumber(PuzzleLevel level)" in catalogue)
    record("difficulty reordering preserves previously unlocked player stages",
           "wasUnlockedBefore" in catalogue
           and "legacyPrevious.every" in catalogue)
    record("only one Google sign-in implementation is declared",
           cloud.count("static Future<void> signInWithGoogle()") == 1)
    record("Google audience errors explain the exact OAuth ID correction",
           "unacceptable audience" in cloud.lower()
           and "GOOGLE_SERVER_CLIENT_ID" in cloud
           and "Web OAuth Client ID" in cloud
           and "Android OAuth Client ID" in cloud
           and "Unacceptable audience" in cloud_tests
           and "Android OAuth Client ID" in cloud_tests)
    record("wallet cache refresh is isolated from other cloud snapshot reads",
           "await _refreshWalletSnapshot(client, ownerId)" in sync
           and "Future<void> _refreshWalletSnapshot(" in sync
           and "cloudCoins: coins" in sync
           and "cloudCoins: (wallet?['coins'] as num?)" not in sync
           and "WALLET SNAPSHOT DEFERRED" in sync)
    record("server wallet snapshot behavior has a regression test",
           "OFFLINE-COINS-1" in progress_tests
           and "cloudCoins: 42" in progress_tests
           and "server-confirmed" in progress_tests)
    record("local and remote stage headers show the new progression sequence",
           "levelSequenceNumber(level)" in puzzle_screen
           and "levelSequenceNumber(level)" in remote_puzzle_screen)
    record("README and build guide document the migration sequence through 038",
           "001" in readme and "038" in readme and "038" in build_guide)
    record("Flutter gitignore is at the project root and excludes local configuration",
           (ROOT / ".gitignore").is_file()
           and "android/local.properties" in gitignore
           and "*.keystore" in gitignore)
    record("both OTP request and verification surface actionable Supabase errors",
           profile.count("CloudService.authErrorForUi(error)") >= 2)
    record("Google native account chooser exchanges tokens with Supabase and has an OAuth fallback",
           "GoogleSignIn.instance" in cloud
           and "GOOGLE_SERVER_CLIENT_ID" in cloud
           and "google.authenticate()" in cloud
           and "authorizationForScopes(emailScopes)" in cloud
           and "authorizeScopes(emailScopes)" in cloud
           and "accessToken: accessToken" in cloud
           and "البريد المختلف قد يفتح حساباً مستقلاً." in profile
           and "signInWithIdToken" in cloud
           and "OAuthProvider.google" in cloud
           and 'android:scheme="io.supabase.flutter"' in android_manifest
           and 'android:host="login-callback"' in android_manifest
           and "_signInWithGoogle" in profile
           and "GOOGLE_SERVER_CLIENT_ID" in codemagic
           and "GOOGLE_SERVER_CLIENT_ID" in root_codemagic)
    record("Google sign-in recovers guest progress without deleting its local backup",
           "_recoverProgressAfterSignIn" in profile
           and "restoreGuestProgressToAccount" in profile
           and "mergeGuestSessionToAccount" in profile
           and "restoreCloudSession" in profile)
    record("world stage list exposes all three difficulty bands",
           all(token in world_detail for token in [
               "_WorldDifficultyFilter.beginner",
               "_WorldDifficultyFilter.intermediate",
               "_WorldDifficultyFilter.hard",
           ]))
    crossword_build = crossword_engine[crossword_engine.rfind("Widget build(BuildContext context)"):]
    record("crossword stage uses a responsive no-scroll gameplay layout",
           "return LayoutBuilder(" in crossword_build
           and "SingleChildScrollView(" not in crossword_build
           and "_board(cellSize: cellSize)" in crossword_build
           and "_letterBank(keySize:" in crossword_build
           and "_hintControls(compact: compact)" in crossword_build
           and "_activeClue(compact: compact)" in crossword_build
           and crossword_engine.rstrip().endswith("}\n}"))
    record("crossword layout supplies all required responsive widget arguments",
           "Widget _letterBank({required double keySize})" in crossword_engine
           and "Widget _hintControls({required bool compact})" in crossword_engine
           and "Widget _activeClue({bool compact = false})" in crossword_engine
           and "_letterBank(keySize:" in crossword_build
           and "_hintControls(compact:" in crossword_build)

    record("021 pays stage coins from server-owned reward_coins", "l.reward_coins" in sql021 and "level_completion" in sql021 and "already_completed" in sql021)
    record("021 avoids client-supplied XP and coin payouts", "p_xp" not in sql021 and "p_coins" not in sql021)
    record("guest import validates text answers and interaction proofs", "private.level_answers" in sql021 and "private.lughz_validate_interaction" in sql021)
    record("guest import is idempotent per account and batch", "player_progress_import_batches" in sql021 and "on conflict (player_id, batch_id) do nothing" in sql021)
    record("cloud session save/restore/clear RPCs exist", all(name in sql021 for name in ["save_player_game_session_secure", "get_player_game_session_secure", "clear_player_game_session_secure"]))
    record("guest progress is copied locally without deleting its source", "mergeGuestProgressLocally" in progress and "guest_device" in progress and "remove(_guestImportPendingKey)" in progress)
    record("pending guest import retries after auth/network recovery", "syncGuestProgressImport" in progress and "import_guest_progress_secure" in progress and "SyncService().syncPending" in profile)
    record("profile auth flow restores guest progression and active session", all(name in profile for name in ["restoreGuestProgressToAccount", "mergeGuestSessionToAccount", "restoreCloudSession"]))
    record("cloud session restores only newer snapshots", "cloudUpdated.isBefore(localUpdated)" in sessions)
    record("app lifecycle flushes pending local draft writes",
           "flushPendingLocalWrites" in sessions
           and "flushPendingLocalWrites" in read("lib/src/lughz_app.dart")
           and "pending local draft writes flush before the app backgrounds" in read("test/account_recovery_merge_test.dart"))
    record("offline session clear cannot resurrect old cloud stage", "_pendingCloudClearKey" in sessions and "clear_player_game_session_secure" in sessions)
    record("session cloud writes are serialized", "_cloudWriteTail" in sessions)
    record("sync restores guest data before cloud snapshot", "mergeGuestProgressLocally" in sync and "restoreCloudSession" in sync)
    record("wallet/XP bar is mounted in both puzzle shells", "PlayerEconomyBar" in puzzle and "PlayerEconomyBar" in remote_puzzle)
    record("local reward changes notify the live UI", progress.count("progressRevisionNotifier.value++") >= 3)
    record("season reward claim refreshes local wallet cache", "SyncService().syncPending()" in competition and "SEASON REWARD SNAPSHOT DEFERRED" in competition)
    record("competition sections load independently", "_safeRows" in competition and "seasons (migration 019)" in competition)
    record("ads default to disabled and interstitial cadence is ten stages", "defaultValue: false" in ads and "interstitialEveryCompletedLevels = 10" in ads)
    record("remote crossword publishes answer length but not answer", "answerLength" in models and "solutionLength" in models and "answerLength:" in remote_content and "answer: '', // The accepted answer is only kept in private.level_answers." in remote_content)

    # The 2026 catalogue replaced the three original 022 image names with 100
    # bundled JPG boards. Validate the actual packaged source of truth instead
    # of searching for obsolete PNG names in the Dart catalogue.
    bundled_ids = re.findall(r"^\s*id:\s*'((?:W\d{2}X\d{2}))'\s*,", crosswords, re.M)
    image_paths = re.findall(r"imageUrl:\s*'([^']+)'", crosswords)
    valid_image_paths = [
        path for path in image_paths
        if (ROOT / path).is_file() and (ROOT / path).stat().st_size > 2048
    ]
    record(
        "all 100 bundled crossword boards have packaged offline images",
        len(bundled_ids) == 100 and len(set(bundled_ids)) == 100
        and len(image_paths) == 100 and len(valid_image_paths) == 100,
        f"stages={len(bundled_ids)}, image_refs={len(image_paths)}, valid_images={len(valid_image_paths)}",
    )
    record(
        "crossword bonus stages are registered before app startup for offline play",
        all(stage in bundled_ids for stage in ["W20X01", "W20X02", "W20X03", "W20X04", "W20X05"])
        and "...bundledPictureCrosswordLevels" in remote_content
        and "captureBundledCatalogue" in remote_content
        and "RemoteContentService.captureBundledCatalogue();" in main_dart
        and main_dart.index("RemoteContentService.captureBundledCatalogue();") < main_dart.index("runApp("),
    )
    record(
        "023 replaces legacy W20X01 image with its bundled offline board",
        '"imageUrl":"assets/images/crossword/cw_20_01.jpg"' in sql023
        and "public_payload = excluded.public_payload" in sql023,
    )
    record(
        "023 replaces legacy W20X02 image with its bundled offline board",
        '"imageUrl":"assets/images/crossword/cw_20_02.jpg"' in sql023
        and "public_payload = excluded.public_payload" in sql023,
    )
    record(
        "023 replaces legacy W20X03 image with its bundled offline board",
        '"imageUrl":"assets/images/crossword/cw_20_03.jpg"' in sql023
        and "public_payload = excluded.public_payload" in sql023,
    )
    record("home restores a remote active stage before choosing a fallback", "RemoteContentService.refresh()" in home and "levelById(activeId) == null" in home)
    record("root and project Codemagic workflows are identical", root_codemagic == codemagic)
    record("crossword server seed contains three protected answers", all(stage in sql022 for stage in ["W20X01", "W20X02", "W20X03"]) and "private.level_answers" in sql022)
    record("image asset directory is declared", "- assets/images/" in pubspec)
    record("new regression tests are present", all((ROOT / f"test/{name}").is_file() for name in ["picture_crossword_stages_test.dart", "ads_disabled_by_default_test.dart", "recovery_reward_migrations_test.dart"]))
    record("Codemagic runs the additive preflight", "validate_release_additions.py" in codemagic)
except Exception as exc:
    print(f"PREFLIGHT COULD NOT RUN: {exc}")
    raise SystemExit(2)

failed = [item for item in checks if not item[1]]
for name, ok, detail in checks:
    print(f"{'PASS' if ok else 'FAIL'} | {name}" + (f" | {detail}" if detail else ""))
print(f"LUGHZ ADDITIONAL PREFLIGHT: {len(checks) - len(failed)}/{len(checks)} passed; {len(failed)} failed")
raise SystemExit(1 if failed else 0)
