import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/services/interest_service.dart';
import '../../constants/app_strings.dart';
import '../../data/providers/account_balances_provider.dart';
import '../../data/providers/bank_provider.dart';
import '../../data/providers/fixed_deposits_provider.dart';
import '../../data/providers/recurring_deposits_provider.dart';
import '../../data/providers/savings_accounts_provider.dart';
import '../../data/providers/user_providers.dart';
import '../../shared/feedback.dart';
import 'portfolio_data.dart';

/// Writes every member's estimated interest for [year], one line per
/// deposit or account, as a CSV that opens in Excel.
///
/// One line per record, rather than per bank, so each FD can be ticked off
/// against the bank's interest certificate and Form 26AS.
Future<void> exportInterestCsv(
  BuildContext context,
  WidgetRef ref,
  FinancialYear year,
) async {
  final path = await FilePicker.platform.saveFile(
    dialogTitle: InterestExportStrings.dialogTitle,
    fileName: InterestExportStrings.fileName(year.label),
    type: FileType.custom,
    allowedExtensions: const ['csv'],
  );

  if (path == null || !context.mounted) return;

  try {
    final csv = await _buildCsv(ref, year);
    final target = path.toLowerCase().endsWith('.csv') ? path : '$path.csv';

    // A byte-order mark tells Excel the file is UTF-8, so names stay intact.
    await File(target).writeAsString('﻿$csv');

    if (!context.mounted) return;

    showAppMessage(context, InterestExportStrings.saved(target));
  } catch (e) {
    if (!context.mounted) return;

    showAppMessage(context, InterestExportStrings.failed(e), isError: true);
  }
}

Future<String> _buildCsv(WidgetRef ref, FinancialYear year) async {
  final users = await ref.read(usersProvider.future);
  final banks = await ref.read(banksProvider.future);
  final fdHolders = await ref.read(fixedDepositHoldersMapProvider.future);
  final rdHolders = await ref.read(recurringDepositHoldersMapProvider.future);
  final accountHolders =
      await ref.read(savingsAccountHoldersMapProvider.future);
  final rdRepository =
      await ref.read(recurringDepositRepositoryProvider.future);
  final balanceRepository =
      await ref.read(accountBalanceRepositoryProvider.future);

  final bankById = {
    for (final bank in banks)
      if (bank.id != null) bank.id!: bank,
  };

  final rows = <List<String>>[
    InterestExportStrings.header,
  ];

  String rupees(int paise) => (paise / 100).toStringAsFixed(2);

  void add({
    required String member,
    required int bankId,
    required String type,
    required String name,
    required String? number,
    required int interest,
    required bool countsForTds,
    required bool joint,
  }) {
    if (interest == 0) return;

    final bank = bankById[bankId];

    rows.add([
      year.label,
      member,
      bank?.bankName ?? '',
      bank?.branchName ?? '',
      type,
      name,
      number ?? '',
      rupees(interest),
      countsForTds ? InterestExportStrings.yes : InterestExportStrings.no,
      joint ? InterestExportStrings.yes : InterestExportStrings.no,
    ]);
  }

  for (final user in users) {
    final holdings = await ref.read(personHoldingsProvider(user.id).future);

    for (final d in holdings.fixedDeposits) {
      add(
        member: user.name,
        bankId: d.bankId,
        type: InterestExportStrings.fd,
        name: d.fdName,
        number: d.fdNumber,
        interest: InterestService.fixedDepositInterest(
          d,
          from: year.start,
          to: year.end,
        ),
        countsForTds: true,
        joint: (fdHolders[d.id] ?? const []).length > 1,
      );
    }

    for (final d in holdings.recurringDeposits) {
      final installments = await rdRepository.getInstallments(d.id!);

      add(
        member: user.name,
        bankId: d.bankId,
        type: InterestExportStrings.rd,
        name: d.rdName,
        number: d.rdNumber,
        interest: InterestService.recurringDepositInterest(
          d,
          installments,
          from: year.start,
          to: year.end,
        ),
        countsForTds: true,
        joint: (rdHolders[d.id] ?? const []).length > 1,
      );
    }

    for (final a in holdings.accounts) {
      if (a.interestRate == null) continue;

      final history = await balanceRepository.getHistory(a.id!);

      add(
        member: user.name,
        bankId: a.bankId,
        type: InterestExportStrings.savings,
        name: a.accountName,
        number: a.maskedAccountNumber,
        interest: InterestService.savingsInterest(
          a,
          history,
          from: year.start,
          to: year.end,
        ),
        countsForTds: false,
        joint: (accountHolders[a.id] ?? const []).length > 1,
      );
    }
  }

  return '${rows.map((row) => row.map(_cell).join(',')).join('\r\n')}\r\n';
}

/// Quotes a value when it holds a comma, quote or line break.
String _cell(String value) {
  if (!value.contains(RegExp(r'[",\r\n]'))) return value;

  return '"${value.replaceAll('"', '""')}"';
}
