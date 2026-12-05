import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_enums.dart';
import '../portfolio/portfolio_data.dart';

/// Which feature the window is showing.
///
/// Held in a provider rather than in [VaultHome]'s state so that one page can
/// send the user to another — the dashboard's breakdown rows open the
/// portfolio on the person or bank that was clicked.
final selectedFeatureProvider =
    NotifierProvider<SelectedFeatureNotifier, AppFeatureId>(
  SelectedFeatureNotifier.new,
);

class SelectedFeatureNotifier extends Notifier<AppFeatureId> {
  @override
  AppFeatureId build() => AppFeatureId.dashboard;

  void select(AppFeatureId id) => state = id;
}

/// A row the portfolio should open on when it is next shown.
class PortfolioFocus {
  final PortfolioSide side;

  /// A user id or a bank id, depending on [side].
  final int id;

  const PortfolioFocus({required this.side, required this.id});
}

/// Set by whoever navigates into the portfolio, cleared once it has been
/// acted on, so returning to the section later opens on the list again.
final portfolioFocusProvider =
    NotifierProvider<PortfolioFocusNotifier, PortfolioFocus?>(
  PortfolioFocusNotifier.new,
);

class PortfolioFocusNotifier extends Notifier<PortfolioFocus?> {
  @override
  PortfolioFocus? build() => null;

  void set(PortfolioFocus focus) => state = focus;

  void clear() => state = null;
}

/// Opens the portfolio section on one person or bank.
void openPortfolio(WidgetRef ref, PortfolioFocus focus) {
  ref.read(portfolioFocusProvider.notifier).set(focus);
  ref.read(selectedFeatureProvider.notifier).select(AppFeatureId.portfolio);
}
