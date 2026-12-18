/// What the last saved record used, so the next new one starts there.
///
/// Families tend to enter several deposits at one bank for the same people
/// in one sitting; this saves picking the bank and holders every time. It
/// lasts for the session only.
class FormMemory {
  FormMemory._();

  static int? lastBankId;
  static List<int> lastHolderIds = const [];

  static void remember({required int bankId, required List<int> holderIds}) {
    lastBankId = bankId;
    lastHolderIds = List.unmodifiable(holderIds);
  }

  /// The holders a new record should start with: the only member when there
  /// is just one, otherwise whoever the last record was for.
  static Set<int> defaultHolders(Iterable<int> existingUserIds) {
    final existing = existingUserIds.toSet();

    if (existing.length == 1) return existing;

    return lastHolderIds.where(existing.contains).toSet();
  }

  /// The bank a new record should start with, if it still exists.
  static int? defaultBank(Iterable<int> existingBankIds) {
    final id = lastBankId;

    return id != null && existingBankIds.contains(id) ? id : null;
  }
}
