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
import '../data/providers/fixed_deposits_provider.dart';
import '../data/providers/recurring_deposits_provider.dart';
import '../data/providers/savings_accounts_provider.dart';
import '../features/accounts/savings_accounts_form.dart';
import '../features/fixed_deposits/fixed_deposit_form.dart';
import '../features/recurring_deposits/recurring_deposit_form.dart';
import '../models/fixed_deposit.dart';
import '../models/recurring_deposit.dart';
import '../models/savings_account.dart';
import 'feedback.dart';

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

    if (!context.mounted) return;

    showAppMessage(
      context,
      isNew ? AccountStrings.added : AccountStrings.updated,
    );
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, AccountStrings.saveFailed(e), isError: true);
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

    if (!context.mounted) return;

    showAppMessage(
      context,
      isNew ? FixedDepositStrings.added : FixedDepositStrings.updated,
    );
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
  try {
    await ref
        .read(fixedDepositsProvider.notifier)
        .updateStatus(deposit.id!, status);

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
      await notifier.updateRecurringDeposit(result.deposit, result.holderIds);
    }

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
  }
}

Future<void> changeRecurringDepositStatus(
  BuildContext context,
  WidgetRef ref,
  RecurringDeposit deposit,
  RecurringDepositStatus status,
) async {
  try {
    await ref
        .read(recurringDepositsProvider.notifier)
        .updateStatus(deposit.id!, status);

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
