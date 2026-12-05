/// Every user-visible string in Vault.
///
/// Nothing outside this file should hold display text. Strings that embed a
/// value are functions rather than constants, so the sentence stays in one
/// piece and reads correctly.
///
/// Domain wording that belongs to a value - a status, an account type, an
/// interest payout - lives on that enum's `label` instead, next to the
/// database value it pairs with.
library;

/// App-wide identity.
class AppStrings {
  AppStrings._();

  static const String appName = 'Vault';
  static const String appWordmark = 'VAULT';
  static const String version = '1.0.0';
  static String versionFooter(String version) =>
      'VAULT  •  VERSION $version';
}

/// Words reused across screens.
class CommonStrings {
  CommonStrings._();

  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String saveChanges = 'Save changes';
  static const String delete = 'Delete';
  static const String remove = 'Remove';
  static const String edit = 'Edit';
  static const String close = 'Close';
  static const String retry = 'Retry';
  static const String restore = 'Restore';
  static const String none = 'None';
  static const String optional = 'Optional';
  static const String notes = 'Notes';
  static const String moreActions = 'More actions';
  static const String details = 'Details';
  static const String sortBy = 'Sort by';
  static const String ascending = 'Ascending';
  static const String descending = 'Descending';
  static const String selected = 'selected';
  static const String emptyValue = '—';

  static const String separator = '  •  ';

  /// Joins the non-empty parts of a subtitle with a bullet.
  static String joinDetails(List<String> parts) =>
      parts.where((part) => part.isNotEmpty).join(separator);

  static String countSelected(int count) => '$count selected';

  static const String nothingMatchesFilter = 'Nothing matches this filter';
  static const String cannotBeUndone = 'This cannot be undone.';
}

/// The sidebar and top bar.
class NavStrings {
  NavStrings._();

  static const String workspace = 'WORKSPACE';
  static const String dashboard = 'Dashboard';
  static const String savingsAccounts = 'Accounts';
  static const String fixedDeposits = 'Fixed Deposits';
  static const String recurringDeposits = 'Recurring Deposits';
  static const String portfolio = 'Portfolio';
  static const String configuration = 'Configuration';
  static const String settings = 'Settings';

  static const String exitApp = 'Exit';
  static const String exitTitle = 'Exit Vault?';
  static const String exitMessage = 'Are you sure you want to close Vault?';
  static const String exitConfirm = 'Exit';

  static const String comingSoon =
      'Coming in the next development phase';
}

/// The dashboard.
class DashboardStrings {
  DashboardStrings._();

  static const String intro = 'Here is your family investment portfolio.';
  static const String loadFailed = 'Unable to load your portfolio.';

  static const String monthlyRdCommitment = 'Monthly RD Commitment';
  static const String monthlyRdCommitmentHint =
      'Total monthly installments';
  static const String maturedDeposits = 'Matured Deposits';
  static const String maturedHint = 'Fixed and recurring deposits matured';
  static const String activeRecords = 'Active Deposits';

  static String activeBreakdown(int fds, int rds) =>
      '$fds FDs${CommonStrings.separator}$rds RDs';
  static const String fdTag = 'FD';
  static const String rdTag = 'RD';


  static const String upcomingMaturities = 'Upcoming maturities';

  static String upcomingWindow(int days) =>
      'Deposits maturing in the next $days days';

  static const String noUpcomingMaturities = 'No upcoming maturities';
  static const String noDepositsYet =
      'Your deposits will appear here once added.';

  static String nothingMaturingIn(int days) =>
      'Nothing matures in the next $days days.';

  static const String maturesToday = 'Matures today';

  /// The banner shown when active deposits are past their maturity date.
  static String overdueBanner(int count) {
    final isOne = count == 1;

    return '$count active ${isOne ? 'deposit is' : 'deposits are'} past the '
        'maturity date. Mark ${isOne ? 'it' : 'them'} as matured to keep '
        'these totals accurate.';
  }
}

/// Labels for the sort dropdowns.
class SortStrings {
  SortStrings._();

  static const String name = 'Name';
}

/// The savings account balance ledger.
class BalanceStrings {
  BalanceStrings._();

  static const String balance = 'Balance';
  static const String currentBalance = 'Current balance';
  static const String updateBalance = 'Update balance';
  static const String recordTitle = 'Record balance';
  static const String recordDescription =
      'Vault keeps one balance per account per month. Recording again in '
      'the same month replaces that entry.';
  static const String amount = 'Balance amount';
  static const String asOfMonth = 'As of month';
  static const String recordedOn = 'Read on';
  static const String submit = 'Save balance';
  static const String saved = 'Balance recorded.';
  static const String notRecorded = 'No balance recorded';
  static const String invalidAmount = 'Enter a balance of zero or more';

  static String saveFailed(Object error) =>
      'Could not record the balance: $error';

  static String asOf(String month) => 'As of $month';

  static const String history = 'Balance history';
  static const String historyHint = 'Every month recorded, newest first';
  static const String noHistory = 'No balances recorded yet';
  static const String noHistoryHint =
      'Record a balance to start tracking this account.';
  static const String historyLoadFailed =
      'Unable to load the balance history.';

  static const String editTitle = 'Edit balance';
  static const String editEntry = 'Edit this month';
  static const String deleteEntry = 'Delete this month';
  static const String deleteTitle = 'Delete balance entry?';
  static const String deleted = 'Balance entry deleted.';
  static const String updated = 'Balance updated.';

  static String deleteMessage(String month) =>
      'The balance recorded for $month will be removed. Other months are '
      'left alone.';

  static String deleteFailed(Object error) =>
      'Could not delete the entry: $error';

  /// Marks the entry that counts as the account's current balance.
  static const String latest = 'Current';
}

/// Dashboard breakdown panels.
class BreakdownStrings {
  BreakdownStrings._();

  static const String totalWorth = 'Total worth';
  static const String totalWorthHint =
      'Account balances, deposit principal and instalments paid so far';
  static const String savings = 'Savings';
  static const String fixedDeposits = 'Fixed deposits';
  static const String recurringDeposits = 'Recurring deposits';

  static const String byPerson = 'By family member';
  static const String byPersonHint =
      'A jointly held record counts in full for each holder, so these add '
      'up to more than the total.';

  static const String byBank = 'By bank';
  static const String byBankHint = 'Where the money is held';

  static const String nothingYet = 'Nothing to show yet';
  static const String nothingYetHint =
      'Add an account or a deposit, then record a balance.';

  static String missingBalances(int count) =>
      '$count active ${count == 1 ? 'account has' : 'accounts have'} no '
      'balance recorded, so the total is an undercount.';
}

/// Shared wording for records that track money over time.
class DepositStrings {
  DepositStrings._();

  static const String overdueWarning =
      'Past its maturity date - mark it as matured to keep the dashboard '
      'totals accurate.';

  static const String markMatured = 'Mark as matured';

  static String maturesOn(String date) => 'matures $date';
  static const String markPrematurelyClosed =
      'Mark as prematurely closed';
  static const String markClosed = 'Mark as closed';
  static const String reopenActive = 'Reopen as active';

  static const String showInactive = 'Show inactive';
  static const String depositHolders = 'Deposit holders';
  static const String unknownBank = 'Unknown bank';

  static const String bank = 'Bank';
  static const String selectBank = 'Select a bank';
  static const String depositName = 'Deposit name';
  static const String enterDepositName = 'Enter a deposit name';
  static const String interestRate = 'Interest rate';
  static const String maturityAmount = 'Maturity amount';
  static const String startDate = 'Start date';
  static const String maturityDate = 'Maturity date';
  static const String linkedAccount = 'Linked savings account';
  static const String linkedAccountSelectHolders =
      'Select the holders first';
  static const String linkedAccountNoneForHolders =
      'No accounts held by the selected holders';

  /// How a savings account reads in the linked account dropdown.
  static String linkedAccountOption(String bank, String maskedNumber) =>
      '$bank - $maskedNumber';
  static const String invalidAmount = 'Enter a valid amount';
  static const String invalidRate = 'Enter a rate between 0 and 100';
  static const String dateRequired = 'Required';
  static const String maturityBeforeStart =
      'Must be on or after the start date';
  static const String selectHolder =
      'Select at least one deposit holder.';

  static const String fieldPrincipal = 'Principal';
  static const String fieldMaturityValue = 'Maturity value';
  static const String fieldInterest = 'Interest';
  static const String fieldMatures = 'Matures';

  static String holders(String names) => 'Holders: $names';

  static String statusChanged(String name, String status) =>
      '$name marked as ${status.toLowerCase()}.';

  static String statusFailed(Object error) =>
      'Could not update the status: $error';

  static String summary(int shown, int active, int total) =>
      '$shown shown${CommonStrings.separator}$active active'
      '${CommonStrings.separator}$total total';

  static String allHidden(int active, String filterLabel) =>
      'All $active active records are hidden. Turn on "$filterLabel" to see '
      'the rest.';
}

/// Fixed deposits.
class FixedDepositStrings {
  FixedDepositStrings._();

  static const String pageDescription =
      'Track every fixed deposit, its maturity and who holds it.';
  static const String addButton = 'Add Fixed Deposit';
  static const String addTitle = 'Add fixed deposit';
  static const String editTitle = 'Edit fixed deposit';
  static const String formDescription =
      'Record the deposit, its maturity and who holds it.';
  static const String addSubmit = 'Add deposit';

  static const String loadFailed = 'Unable to load fixed deposits.';
  static const String emptyTitle = 'No fixed deposits yet';
  static const String emptyMessage =
      'Add your first fixed deposit to start tracking maturities.';

  static const String number = 'FD number';
  static const String principal = 'Principal amount';
  static const String payout = 'Interest payout';
  static const String compounding = 'Compounding';
  static const String autoRenewal = 'Auto renewal';
  static const String autoRenewalHint =
      'Renew this deposit automatically on maturity.';

  static String numberFootnote(String number) => 'FD No. $number';

  static const String added = 'Fixed deposit added.';
  static const String updated = 'Fixed deposit updated.';
  static const String deleted = 'Fixed deposit deleted.';
  static const String deleteTitle = 'Delete fixed deposit';

  static String deleteMessage(String name) =>
      'Delete $name permanently? ${CommonStrings.cannotBeUndone}';

  static String saveFailed(Object error) =>
      'Could not save the fixed deposit: $error';

  static String deleteFailed(Object error) =>
      'Could not delete the deposit: $error';
}

/// Recurring deposits.
class RecurringDepositStrings {
  RecurringDepositStrings._();

  static const String pageDescription =
      'Track monthly commitments and tick off each installment.';
  static const String addButton = 'Add Recurring Deposit';
  static const String addTitle = 'Add recurring deposit';
  static const String editTitle = 'Edit recurring deposit';
  static const String addFormDescription =
      'Installments are generated automatically from the schedule.';

  static String perMonth(String amount) => '$amount/month';
  static const String editFormDescription =
      'Changing the schedule is refused once an installment is paid.';
  static const String addSubmit = 'Add deposit';

  static const String loadFailed = 'Unable to load recurring deposits.';
  static const String emptyTitle = 'No recurring deposits yet';
  static const String emptyMessage =
      'Add your first recurring deposit to track its schedule.';

  static const String number = 'RD number';
  static const String monthlyInstallment = 'Monthly installment';
  static const String fieldMonthly = 'Monthly';
  static const String dueDay = 'Due day';
  static const String dueDayHint = 'Start day';
  static const String invalidDueDay = 'Enter a day between 1 and 31';
  static const String autoDebit = 'Auto debit';
  static const String autoDebitHint =
      'Installments are debited automatically by the bank.';

  static String numberFootnote(String number) => 'RD No. $number';

  static const String added = 'Recurring deposit added.';
  static const String updated = 'Recurring deposit updated.';
  static const String deleted = 'Recurring deposit deleted.';
  static const String deleteTitle = 'Delete recurring deposit';

  static String deleteMessage(String name) =>
      'Delete $name permanently? Its installment history will go with it.';

  static String saveFailed(Object error) =>
      'Could not save the recurring deposit: $error';

  static String deleteFailed(Object error) =>
      'Could not delete the deposit: $error';

  // Installments drawer
  static const String installments = 'Installments';
  static const String installmentsHint =
      'View and update monthly payments';
  static const String installmentsLoadFailed =
      'Unable to load installments.';
  static const String noInstallments = 'No installments';
  static const String noInstallmentsHint =
      'This deposit has no scheduled installments.';
  static const String markPaid = 'Mark as paid';
  static const String markPending = 'Mark as pending';
  static const String missed = 'Missed';

  static String installmentProgress(int paid, int total, int missed) =>
      '$paid of $total paid'
      '${missed > 0 ? '${CommonStrings.separator}$missed missed' : ''}';

  static String installmentDue(String date) => 'Due $date';

  static String installmentFailed(Object error) =>
      'Could not update the installment: $error';
}

/// Savings accounts.
class AccountStrings {
  AccountStrings._();

  static const String pageDescription =
      'Every bank account in the family and who holds it.';
  static const String addButton = 'Add Account';
  static const String addTitle = 'Add account';
  static const String editTitle = 'Edit account';
  static const String formDescription =
      'Enter the account details and select its holders.';
  static const String addSubmit = 'Add account';

  static const String loadFailed = 'Unable to load accounts.';
  static const String emptyTitle = 'No accounts yet';
  static const String emptyMessage =
      'Add your first account to start tracking it.';

  static const String accountName = 'Account name';
  static const String accountNumber = 'Account number';
  static const String accountType = 'Account type';
  static const String openedOn = 'Opened on';
  static const String opened = 'Opened';
  static const String closed = 'Closed';
  static const String type = 'Type';
  static const String showClosed = 'Show closed';
  static const String accountHolders = 'Account holders';
  static const String selectHolder =
      'Select at least one account holder.';

  static const String loadingHolders = 'Loading holders...';
  static const String noHolders = 'No holders recorded';

  static const String added = 'Account added.';
  static const String updated = 'Account updated.';
  static const String deleted = 'Account deleted.';
  static const String closedMessage = 'Account closed.';

  static const String closeTitle = 'Close account';
  static const String closeConfirm = 'Close account';

  static String closeMessage(String name) =>
      'Mark $name as closed? It will be hidden unless closed accounts are '
      'shown.';

  static const String deleteTitle = 'Delete account';

  static String deleteMessage(String name) =>
      'Delete $name permanently? ${CommonStrings.cannotBeUndone}';

  static String saveFailed(Object error) =>
      'Could not save the account: $error';

  static String closeFailed(Object error) =>
      'Could not close the account: $error';

  static const String deleteFailed =
      'This account cannot be deleted because it has linked deposits or '
      'history.';
}

/// Banks and branches.
class BankStrings {
  BankStrings._();

  static const String tabLabel = 'Banks';
  static const String pageDescription =
      'Bank branches and their IFSC details.';
  static const String addButton = 'Add Bank';
  static const String addTitle = 'Add bank';
  static const String editTitle = 'Edit bank';
  static const String formDescription =
      'Each branch is stored as its own entry.';
  static const String addSubmit = 'Add bank';

  static const String loadFailed = 'Unable to load banks.';
  static const String emptyTitle = 'No banks added yet';
  static const String emptyMessage =
      'Add a bank branch before recording accounts or deposits.';

  static const String bankName = 'Bank name';
  static const String shortName = 'Short name';
  static const String branchName = 'Branch name';
  static const String branch = 'Branch';
  static const String ifscCode = 'IFSC code';
  static const String invalidIfsc =
      'Enter a valid 11 character IFSC code';

  static String branchCount(int count) =>
      '$count ${count == 1 ? 'branch' : 'branches'}';

  static const String added = 'Bank added.';
  static const String updated = 'Bank updated.';
  static const String deleted = 'Bank deleted.';
  static const String duplicateIfsc =
      'A bank with this IFSC code already exists.';
  static const String deleteTitle = 'Delete bank';

  static String deleteMessage(String name, String branch) =>
      'Delete $name - $branch?';

  static String saveFailed(Object error) =>
      'Could not save the bank: $error';

  static const String deleteFailed =
      'This bank cannot be deleted because it is linked to a record.';
}

/// Family members.
class MemberStrings {
  MemberStrings._();

  static const String tabLabel = 'Family Members';
  static const String pageDescription =
      'People who can hold an account or deposit.';
  static const String addButton = 'Add Member';
  static const String addTitle = 'Add family member';
  static const String editTitle = 'Edit family member';
  static const String addDescription =
      'Add someone who can hold an account or deposit.';
  static const String editDescription = 'Update this person’s name.';
  static const String addSubmit = 'Add member';

  static const String loadFailed = 'Unable to load family members.';
  static const String emptyTitle = 'No family members yet';
  static const String emptyMessage =
      'Add the people whose accounts and deposits you track.';

  static const String fullName = 'Full name';
  static const String nameRequired = 'Name is required';
  static const String addFirst = 'Add a family member first.';
  static const String holders = 'Holders';

  static const String added = 'Family member added.';
  static const String updated = 'Family member updated.';
  static const String removed = 'Family member removed.';
  static const String removeTitle = 'Remove family member';

  static String removeMessage(String name) =>
      'Remove $name? This is refused while they hold an account or deposit.';

  static String saveFailed(Object error) => 'Could not save: $error';

  static String removeFailed(String name) =>
      '$name holds an account or deposit and cannot be removed.';
}

/// Settings and the about panel.
class SettingsStrings {
  SettingsStrings._();

  static const String appearance = 'Appearance';
  static const String appearanceDescription =
      'Choose how Vault looks on your device.';
  static const String theme = 'Theme';
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String themeSystem = 'System';

  static const String about = 'About';
  static const String aboutDescription =
      'Vault keeps your family investment records on this PC.';
  static const String versionLabel = 'Version';
  static const String storageLabel = 'Storage';
  static const String storageValue = 'Local SQLite database';
  static const String privacyNote =
      'Your data never leaves this computer.';
}

/// Backup and restore.
class BackupStrings {
  BackupStrings._();

  static const String title = 'Backup and restore';

  static String description(int maxBackups) =>
      'Vault backs up its database automatically when it starts, and keeps '
      'the $maxBackups most recent copies.';

  static const String backUpNow = 'Back up now';
  static const String created = 'Backup created.';
  static const String deleted = 'Backup deleted.';
  static const String deleteTooltip = 'Delete backup';

  static const String loadFailed = 'Unable to read backups.';
  static const String emptyTitle = 'No backups yet';
  static const String emptyMessage =
      'The first backup is taken the next time Vault starts with data in '
      'its database.';

  static const String restoreTitle = 'Restore this backup?';

  static String restoreMessage(String date) =>
      'Vault will replace all current data with the backup taken on $date.'
      '\n\nA copy of the current database is saved first, so this can be '
      'undone by restoring the newest "Before restore" entry.';

  static String restored(String date) =>
      'Database restored from $date.';

  static const String deleteTitle = 'Delete this backup?';

  static String deleteMessage(String date) =>
      'The backup taken on $date will be removed from disk. '
      '${CommonStrings.cannotBeUndone}';

  static String createFailed(Object error) =>
      'Could not create a backup: $error';

  static String restoreFailed(Object error) =>
      'Could not restore the backup: $error';

  static String deleteFailed(Object error) =>
      'Could not delete the backup: $error';
}

/// Shared form wording.
class FormStrings {
  FormStrings._();

  static const String selectDate = 'Select date';
  static const String loadFormDataFailed =
      'Unable to load banks, members or accounts.';
  static const String loadBanksMembersFailed =
      'Unable to load banks or family members.';

  static String required(String field) => '$field is required';
}

/// The portfolio section: who holds what, and where it is held.
/// The portfolio section: who holds what, and where it is held.
class PortfolioStrings {
  PortfolioStrings._();

  static const String pageDescription =
      'What each family member holds, and what sits at each bank.';

  static const String peopleTab = 'People';
  static const String banksTab = 'Banks';

  static const String loadFailed = 'Unable to load the portfolio.';
  static const String noPeople = 'No family members yet';
  static const String noPeopleHint =
      'Add family members under Configuration, then assign them to records.';
  static const String noBanks = 'No banks yet';
  static const String noBanksHint =
      'Add a bank under Configuration to start recording accounts.';

  static const String back = 'Back to list';
  static const String holdsNothing = 'Nothing recorded yet';
  static const String holdsNothingHint =
      'Records assigned here will show up in this view.';

  static const String savingsSection = 'Savings accounts';
  static const String fixedSection = 'Fixed deposits';
  static const String recurringSection = 'Recurring deposits';

  static const String openRecord = 'Open';
  static const String jointlyHeld = 'Joint';

  static String recordCount(int count) =>
      '$count ${count == 1 ? 'record' : 'records'}';

  static String heldBy(int count) =>
      'Held with ${count - 1} other ${count == 2 ? 'person' : 'people'}';
}

/// The financial-year interest and TDS summary.
class InterestStrings {
  InterestStrings._();

  static const String title = 'Interest income';
  static const String hint =
      'Estimated from the rate and dates on each record, not from bank '
      'statements.';

  static const String financialYear = 'Financial year';
  static const String depositInterest = 'Deposit interest';
  static const String savingsInterest = 'Savings interest';
  static const String depositInterestHint =
      'Fixed and recurring deposits. This is what counts towards TDS.';
  static const String savingsInterestHint =
      'Estimated from recorded monthly balances. No TDS is deducted on it.';

  static const String total = 'Total';
  static const String loadFailed = 'Unable to work out interest.';

  static const String nothing = 'No interest this year';
  static const String nothingHint =
      'Nothing was held during this financial year, or no rates are '
      'recorded.';

  static const String tdsUnder = 'Under limit';
  static const String tdsNearing = 'Near TDS';
  static const String tdsOver = 'TDS likely';

  static const String tdsExplainer =
      'A bank starts deducting TDS once deposit interest paid to one person '
      'crosses the yearly limit. Senior citizens get a higher limit, which '
      'Vault does not apply because it records no dates of birth.';

  static const String jointWarning =
      'Some of these records are jointly held. Vault counts a joint '
      'deposit in full for every holder, while tax is normally assessed on '
      'the first holder alone.';

  static String limitIs(String amount) => 'Limit $amount';
}
