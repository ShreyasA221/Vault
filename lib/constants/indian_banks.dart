/// Banks and deposit-taking institutions offered as suggestions when adding a
/// bank, with the short name each is usually known by.
///
/// Only a typing aid: any other name can still be entered.
const Map<String, String> indianBanks = {
  // Public sector
  'State Bank of India': 'SBI',
  'Bank of Baroda': 'BOB',
  'Bank of India': 'BOI',
  'Bank of Maharashtra': 'BOM',
  'Canara Bank': 'Canara',
  'Central Bank of India': 'CBI',
  'Indian Bank': 'Indian Bank',
  'Indian Overseas Bank': 'IOB',
  'Punjab National Bank': 'PNB',
  'Punjab & Sind Bank': 'PSB',
  'UCO Bank': 'UCO',
  'Union Bank of India': 'Union Bank',

  // Private sector
  'Axis Bank': 'Axis',
  'Bandhan Bank': 'Bandhan',
  'City Union Bank': 'CUB',
  'CSB Bank': 'CSB',
  'DCB Bank': 'DCB',
  'Federal Bank': 'Federal',
  'HDFC Bank': 'HDFC',
  'ICICI Bank': 'ICICI',
  'IDBI Bank': 'IDBI',
  'IDFC FIRST Bank': 'IDFC First',
  'IndusInd Bank': 'IndusInd',
  'Jammu & Kashmir Bank': 'J&K Bank',
  'Karnataka Bank': 'Karnataka Bank',
  'Karur Vysya Bank': 'KVB',
  'Kotak Mahindra Bank': 'Kotak',
  'Nainital Bank': 'Nainital',
  'RBL Bank': 'RBL',
  'South Indian Bank': 'SIB',
  'Tamilnad Mercantile Bank': 'TMB',
  'Yes Bank': 'Yes Bank',
  'Dhanlaxmi Bank': 'Dhanlaxmi',

  // Small finance and payments banks
  'AU Small Finance Bank': 'AU SFB',
  'Equitas Small Finance Bank': 'Equitas',
  'ESAF Small Finance Bank': 'ESAF',
  'Jana Small Finance Bank': 'Jana SFB',
  'Suryoday Small Finance Bank': 'Suryoday',
  'Ujjivan Small Finance Bank': 'Ujjivan',
  'Unity Small Finance Bank': 'Unity SFB',
  'Utkarsh Small Finance Bank': 'Utkarsh',
  'India Post Payments Bank': 'IPPB',
  'Airtel Payments Bank': 'Airtel PB',

  // Post office and others
  'India Post (Post Office)': 'Post Office',
  'Bajaj Finance': 'Bajaj Finance',
  'Shriram Finance': 'Shriram',
  'Mahindra Finance': 'Mahindra Finance',
  'LIC Housing Finance': 'LICHFL',
};

/// The short name for [bankName]: the known one, or the initials of its
/// words for a bank not in the list (`Saraswat Co-operative Bank` → `SCB`).
String shortNameFor(String bankName) {
  final name = bankName.trim();

  for (final entry in indianBanks.entries) {
    if (entry.key.toLowerCase() == name.toLowerCase()) return entry.value;
  }

  final words = name
      .split(RegExp(r'[\s\-&]+'))
      .where((word) => word.isNotEmpty)
      .toList();

  if (words.length <= 1) return name;

  return words.map((word) => word[0].toUpperCase()).join();
}
