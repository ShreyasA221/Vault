import 'package:material_ui/material_ui.dart';

import '../constants/app_strings.dart';
import '../models/app_bank.dart';
import '../models/savings_account.dart';
import 'vault_dropdown.dart';

/// Picks the savings account a deposit is linked to.
///
/// Only accounts held by at least one of [selectedHolderIds] are offered: a
/// deposit is normally funded from an account its own holders own. Each
/// option reads as bank and masked account number.
class LinkedAccountField extends StatelessWidget {
  final List<SavingsAccount> accounts;
  final Map<int, Bank> banks;

  /// Holder ids keyed by account id.
  final Map<int, List<int>> holdersByAccount;

  final Set<int> selectedHolderIds;
  final int? value;
  final ValueChanged<int?> onChanged;

  const LinkedAccountField({
    super.key,
    required this.accounts,
    required this.banks,
    required this.holdersByAccount,
    required this.selectedHolderIds,
    required this.value,
    required this.onChanged,
  });

  /// The accounts that may be linked, given who holds this deposit.
  static List<SavingsAccount> selectableFor({
    required List<SavingsAccount> accounts,
    required Map<int, List<int>> holdersByAccount,
    required Set<int> selectedHolderIds,
  }) {
    if (selectedHolderIds.isEmpty) return const [];

    return accounts
        .where(
          (account) =>
              account.id != null &&
              (holdersByAccount[account.id] ?? const <int>[])
                  .any(selectedHolderIds.contains),
        )
        .toList();
  }

  String _optionLabel(SavingsAccount account) {
    final bank = banks[account.bankId];

    return DepositStrings.linkedAccountOption(
      bank?.shortName ?? DepositStrings.unknownBank,
      account.maskedAccountNumber,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectable = selectableFor(
      accounts: accounts,
      holdersByAccount: holdersByAccount,
      selectedHolderIds: selectedHolderIds,
    );

    final hint = selectedHolderIds.isEmpty
        ? DepositStrings.linkedAccountSelectHolders
        : selectable.isEmpty
            ? DepositStrings.linkedAccountNoneForHolders
            : CommonStrings.optional;

    // A stale selection would assert inside the dropdown.
    final safeValue =
        selectable.any((account) => account.id == value) ? value : null;

    return VaultDropdownField<int?>(
      initialValue: safeValue,
      decoration: InputDecoration(
        labelText: DepositStrings.linkedAccount,
        hintText: hint,
        prefixIcon: const Icon(
          Icons.account_balance_wallet_outlined,
          size: 19,
        ),
      ),
      items: [
        const VaultDropdownItem<int?>(
          value: null,
          label: CommonStrings.none,
        ),
        ...selectable.map(
          (account) => VaultDropdownItem<int?>(
            value: account.id,
            label: _optionLabel(account),
          ),
        ),
      ],
      onChanged: selectable.isEmpty ? null : onChanged,
    );
  }
}
