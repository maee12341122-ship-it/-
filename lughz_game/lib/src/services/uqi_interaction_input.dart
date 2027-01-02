/// Safe serializers for UQI interactive answers.
///
/// The client sends stable item IDs only. Correct mappings/order remain in the
/// private UQI question record and are never copied into the player payload.
class UqiInteractionInput {
  const UqiInteractionInput._();

  static List<Map<String, dynamic>> parseItems(Object? raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) =>
            (item['id']?.toString().trim().isNotEmpty ?? false) &&
            (item['text']?.toString().trim().isNotEmpty ?? false))
        .toList(growable: false);
  }

  /// Returns a canonical "leftId=rightId,..." mapping in left-item order.
  /// A null result means the selection is incomplete or not one-to-one.
  static String? matchingAnswer({
    required List<Map<String, dynamic>> leftItems,
    required List<Map<String, dynamic>> rightItems,
    required Map<String, String> selections,
  }) {
    if (leftItems.length < 2 || leftItems.length != rightItems.length) {
      return null;
    }

    final leftIds = leftItems.map((item) => item['id'].toString()).toList();
    final rightIds = rightItems.map((item) => item['id'].toString()).toSet();
    if (leftIds.toSet().length != leftIds.length ||
        rightIds.length != rightItems.length ||
        selections.length != leftIds.length ||
        !selections.keys.toSet().containsAll(leftIds)) {
      return null;
    }

    final selectedRightIds = leftIds.map((id) => selections[id]).toList();
    if (selectedRightIds.any((id) => id == null || !rightIds.contains(id)) ||
        selectedRightIds.toSet().length != rightIds.length) {
      return null;
    }

    return [
      for (var index = 0; index < leftIds.length; index++)
        '${leftIds[index]}=${selectedRightIds[index]}',
    ].join(',');
  }

  /// Returns a canonical comma-separated ordering of stable item IDs.
  /// The answer key itself remains on the UQI server.
  static String? sequenceAnswer(List<Map<String, dynamic>> orderedItems) {
    if (orderedItems.length < 2) return null;
    final ids = orderedItems.map((item) => item['id'].toString()).toList();
    if (ids.any((id) => id.trim().isEmpty) ||
        ids.toSet().length != ids.length ||
        orderedItems.any((item) =>
            item['text']?.toString().trim().isNotEmpty != true)) {
      return null;
    }
    return ids.join(',');
  }
}
