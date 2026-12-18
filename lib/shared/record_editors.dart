/// Opening a record's form, saving what comes back and reporting how it went.
///
/// The list pages and the portfolio views both edit the same records, so the
/// whole sequence lives here rather than being written out per page. Each
/// function is a no-op when the dialog is dismissed.
///
/// `context.mounted` is checked after every await: these run from a widget
/// that may be disposed while a dialog or a write is in flight.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_strings.dart';
import '../data/providers/bank_provider.dart';
import '../data/providers/fixed_deposits_provider.dart';
import '../data/providers/recurring_deposits_provider.dart';
import '../data/providers/savings_accounts_provider.dart';
import '../data/providers/user_providers.dart';
import '../features/accounts/savings_accounts_form.dart';
import '../features/configuration/banks/bank_form.dart';
import '../features/configuration/users/user_form_dialog.dart';
import '../features/fixed_deposits/fixed_deposit_form.dart';
import '../features/recurring_deposits/recurring_deposit_form.dart';
import '../models/app_bank.dart';
import '../models/fixed_deposit.dart';
import '../models/recurring_deposit.dart';
import '../app/services/date_time_service.dart';
import '../models/savings_account.dart';
import 'feedback.dart';
import 'form_memory.dart';

/// Asks when a deposit was closed early. Interest stops on this day.
///
/// Null when the user cancels.
Future<DateTime?> _pickClosingDate(
  BuildContext context, {
  required DateTime startDate,
  required DateTime maturityDate,
}) {
  final today = DateTimeService.today();
  final last = maturityDate.isBefore(today) ? maturityDate : today;
  final first = startDate.isAfter(last) ? last : startDate;

  return showDatePicker(
    context: context,
    helpText: DepositStrings.closedOnPrompt,
    initialDate: last,
    firstDate: first,
    lastDate: last,
    initialEntryMode: DatePickerEntryMode.input,
  );
}

// ---------------------------------------------------------------------------
// Banks and family members
//
// Both can be added from the Configuration pages or from inside any account
// or deposit form, so the form never has to be abandoned to add one.
// ---------------------------------------------------------------------------

/// Adds a bank, or edits [bank]. Returns the bank's id, or null when the
/// dialog is dismissed or the save fails.
Future<int?> editBank(
  BuildContext context,
  WidgetRef ref, {
  Bank? bank,
}) async {
  final existing = ref.read(banksProvider).value ?? const <Bank>[];
  final names = existing.map((b) => b.bankName).toSet().toList()..sort();

  final result = await showDialog<Bank>(
    context: context,
    builder: (_) => BankFormDialog(bank: bank, existingNames: names),
  );

  if (result == null || !context.mounted) return null;

  try {
    final notifier = ref.read(banksProvider.notifier);
    final ifsc = result.ifscCode;

    if (ifsc != null &&
        await notifier.isIfscInUse(ifsc, excludeBankId: result.id)) {
      if (context.mounted) {
        showAppMessage(context, BankStrings.duplicateIfsc, isError: true);
      }
      return null;
    }

    final isNew = result.id == null;
    final id = isNew ? await notifier.addBank(result) : result.id!;

    if (!isNew) await notifier.updateBank(result);

    if (context.mounted) {
      showAppMessage(
        context,
        isNew ? BankStrings.added : BankStrings.updated,
      );
    }

    return id;
  } catch (e) {
    if (context.mounted) {
      showAppMessage(context, BankStrings.saveFailed(e), isError: true);
    }
    return null;
  }
}

/// Adds a family member. Returns their id, or null when the dialog is
/// dismissed or the save fails.
Future<int?> addFamilyMember(BuildContext context, WidgetRef ref) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const UserFormDialog(),
  );

  if (name == null || !context.mounted) return null;

  try {
    final id = await ref.read(usersProvider.notifier).addUser(name);

    if (context.mounted) showAppMessage(context, MemberStrings.added);

    return id;
  } catch (e) {
    if (context.mounted) {
      showAppMessage(context, MemberStrings.saveFailed(e), isError: true);
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// Savings accounts
// ---------------------------------------------------------------------------

Future<void> editSavingsAccount(
  BuildContext context,
  WidgetRef ref, {
  SavingsAccount? account,
}) async {
  var holderIds = <int>[];

  if (account != null) {
    holderIds = await ref
        .read(savingsAccountsProvider.notifier)
        .getAccountHolderIds(account.id!);

    if (!context.mounted) return;
  }

  // "Save & add another" reopens a fresh form after each save.
  while (true) {
    final result = await showDialog<SavingsAccountFormResult>(
      context: context,
      builder: (_) => SavingsAccountFormDialog(
        account: account,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(savingsAccountsProvider.notifier);
      final isNew = result.account.id == null;

      if (isNew) {
        await notifier.addAccount(result.account, result.holderIds);
      } else {
        await notifier.updateAccount(result.account, result.holderIds);
      }

      FormMemory.remember(
        bankId: result.account.bankId,
        holderIds: result.holderIds,
      );

      if (!context.mounted) return;

      showAppMessage(
        context,
        isNew ? AccountStrings.added : AccountStrings.updated,
      );
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(context, AccountStrings.saveFailed(e), isError: true);
      return;
    }

    if (!result.addAnother) return;

    account = null;
    holderIds = <int>[];
  }
}

Future<void> closeSavingsAccount(
  BuildContext context,
  WidgetRef ref,
  SavingsAccount account,
) async {
  final confirmed = await confirm(
    context,
    title: AccountStrings.closeTitle,
    message: AccountStrings.closeMessage(account.accountName),
    confirmLabel: AccountStrings.closeConfirm,
  );

  if (!confirmed || !context.mounted) return;

  try {
    await ref
        .read(savingsAccountsProvider.notifier)
        .closeAccount(account.id!);

    if (!context.mounted) return;

    showAppMessage(context, AccountStrings.closedMessage);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, AccountStrings.closeFailed(e), isError: true);
  }
}

Future<void> deleteSavingsAccount(
  BuildContext context,
  WidgetRef ref,
  SavingsAccount account,
) async {
  final confirmed = await confirm(
    context,
    title: AccountStrings.deleteTitle,
    message: AccountStrings.deleteMessage(account.accountName),
    confirmLabel: CommonStrings.delete,
    isDestructive: true,
  );

  if (!confirmed || !context.mounted) return;

  try {
    await ref
        .read(savingsAccountsProvider.notifier)
        .deleteAccount(account.id!);

    if (!context.mounted) return;

    showAppMessage(context, AccountStrings.deleted);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, AccountStrings.deleteFailed, isError: true);
  }
}

// ---------------------------------------------------------------------------
// Fixed deposits
// ---------------------------------------------------------------------------

Future<void> editFixedDeposit(
  BuildContext context,
  WidgetRef ref, {
  FixedDeposit? deposit,
}) async {
  var holderIds = <int>[];

  if (deposit != null) {
    holderIds = await ref
        .read(fixedDepositsProvider.notifier)
        .getHolderIds(deposit.id!);

    if (!context.mounted) return;
  }

  // "Save & add another" reopens a fresh form after each save.
  while (true) {
    final result = await showDialog<FixedDepositFormResult>(
      context: context,
      builder: (_) => FixedDepositFormDialog(
        deposit: deposit,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(fixedDepositsProvider.notifier);
      final isNew = result.deposit.id == null;

      if (isNew) {
        await notifier.addFixedDeposit(result.deposit, result.holderIds);
      } else {
        await notifier.updateFixedDeposit(result.deposit, result.holderIds);
      }

      FormMemory.remember(
        bankId: result.deposit.bankId,
        holderIds: result.holderIds,
      );

      if (!context.mounted) return;

      showAppMessage(
        context,
        isNew ? FixedDepositStrings.added : FixedDepositStrings.updated,
      );
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        FixedDepositStrings.saveFailed(e),
        isError: true,
      );
      return;
    }

    if (!result.addAnother) return;

    deposit = null;
    holderIds = <int>[];
  }
}

/// Starts a new FD from a maturing one, and marks the old one matured once
/// the new one is saved.
Future<void> renewFixedDeposit(
  BuildContext context,
  WidgetRef ref,
  FixedDeposit old,
) async {
  final holderIds =
      await ref.read(fixedDepositsProvider.notifier).getHolderIds(old.id!);

  if (!context.mounted) return;

  final result = await showDialog<FixedDepositFormResult>(
    context: context,
    builder: (_) => FixedDepositFormDialog(
      renewalOf: old,
      initialHolderIds: holderIds,
    ),
  );

  if (result == null || !context.mounted) return;

  try {
    final notifier = ref.read(fixedDepositsProvider.notifier);

    await notifier.addFixedDeposit(result.deposit, result.holderIds);

    if (old.isActive) {
      await notifier.updateStatus(old.id!, FixedDepositStatus.matured);
    }

    if (!context.mounted) return;

    showAppMessage(context, FixedDepositStrings.renewed);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, FixedDepositStrings.saveFailed(e), isError: true);
  }
}

Future<void> changeFixedDepositStatus(
  BuildContext context,
  WidgetRef ref,
  FixedDeposit deposit,
  FixedDepositStatus status,
) async {
  DateTime? closedOn;

  if (status == FixedDepositStatus.prematurelyClosed) {
    closedOn = await _pickClosingDate(
      context,
      startDate: deposit.startDate,
      maturityDate: deposit.maturityDate,
    );

    if (closedOn == null || !context.mounted) return;
  }

  try {
    await ref
        .read(fixedDepositsProvider.notifier)
        .updateStatus(deposit.id!, status, closedOn: closedOn);

    if (!context.mounted) return;

    showAppMessage(
      context,
      DepositStrings.statusChanged(deposit.fdName, status.label),
    );
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, DepositStrings.statusFailed(e), isError: true);
  }
}

Future<void> removeFixedDeposit(
  BuildContext context,
  WidgetRef ref,
  FixedDeposit deposit,
) async {
  final confirmed = await confirm(
    context,
    title: FixedDepositStrings.deleteTitle,
    message: FixedDepositStrings.deleteMessage(deposit.fdName),
    confirmLabel: CommonStrings.delete,
    isDestructive: true,
  );

  if (!confirmed || !context.mounted) return;

  try {
    await ref
        .read(fixedDepositsProvider.notifier)
        .deleteFixedDeposit(deposit.id!);

    if (!context.mounted) return;

    showAppMessage(context, FixedDepositStrings.deleted);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, FixedDepositStrings.deleteFailed(e), isError: true);
  }
}

// ---------------------------------------------------------------------------
// Recurring deposits
// ---------------------------------------------------------------------------

Future<void> editRecurringDeposit(
  BuildContext context,
  WidgetRef ref, {
  RecurringDeposit? deposit,
}) async {
  var holderIds = <int>[];

  if (deposit != null) {
    holderIds = await ref
        .read(recurringDepositsProvider.notifier)
        .getHolderIds(deposit.id!);

    if (!context.mounted) return;
  }

  // "Save & add another" reopens a fresh form after each save.
  while (true) {
    final result = await showDialog<RecurringDepositFormResult>(
      context: context,
      builder: (_) => RecurringDepositFormDialog(
        deposit: deposit,
        initialHolderIds: holderIds,
      ),
    );

    if (result == null || !context.mounted) return;

    try {
      final notifier = ref.read(recurringDepositsProvider.notifier);
      final isNew = result.deposit.id == null;

      if (isNew) {
        await notifier.addRecurringDeposit(result.deposit, result.holderIds);
      } else {
        await notifier.updateRecurringDeposit(
          result.deposit,
          result.holderIds,
        );
      }

      FormMemory.remember(
        bankId: result.deposit.bankId,
        holderIds: result.holderIds,
      );

      if (!context.mounted) return;

      showAppMessage(
        context,
        isNew
            ? RecurringDepositStrings.added
            : RecurringDepositStrings.updated,
      );
    } catch (e) {
      if (!context.mounted) return;

      showAppMessage(
        context,
        RecurringDepositStrings.saveFailed(e),
        isError: true,
      );
      return;
    }

    if (!result.addAnother) return;

    deposit = null;
    holderIds = <int>[];
  }
}

Future<void> changeRecurringDepositStatus(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
  RecurringDepositStatus status,
) async {
  DateTime? closedOn;

  if (status == RecurringDepositStatus.prematurelyClosed) {
    closedOn = await _pickClosingDate(
      context,
      startDate: deposit.startDate,
      maturityDate: deposit.maturityDate,
    );

    if (closedOn == null || !context.mounted) return;
  }

  try {
    await ref
        .read(recurringDepositsProvider.notifier)
        .updateStatus(deposit.id!, status, closedOn: closedOn);

    if (!context.mounted) return;

    showAppMessage(
      context,
      DepositStrings.statusChanged(deposit.rdName, status.label),
    );
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, DepositStrings.statusFailed(e), isError: true);
  }
}

Future<void> removeRecurringDeposit(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
) async {
  final confirmed = await confirm(
    context,
    title: RecurringDepositStrings.deleteTitle,
    message: RecurringDepositStrings.deleteMessage(deposit.rdName),
    confirmLabel: CommonStrings.delete,
    isDestructive: true,
  );

  if (!confirmed || !context.mounted) return;

  try {
    await ref
        .read(recurringDepositsProvider.notifier)
        .deleteRecurringDeposit(deposit.id!);

    if (!context.mounted) return;

    showAppMessage(context, RecurringDepositStrings.deleted);
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(
      context,
      RecurringDepositStrings.deleteFailed(e),
      isError: true,
    );
  }
}
