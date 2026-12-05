import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_theme.dart';

/// One option offered by a Vault dropdown.
class VaultDropdownItem<T> {
  final T value;
  final String label;

  const VaultDropdownItem({required this.value, required this.label});
}

/// Tallest a menu grows before its rows start scrolling.
const double _menuMaxHeight = 304;

/// The list both Vault dropdowns hang beneath their trigger.
///
/// Material's [DropdownButton] paints its menu *over* the control, centred on
/// the selected row, so the list reads as a sheet thrown across the form
/// rather than as something belonging to the button that opened it.
/// [MenuAnchor] drops the list underneath instead, matched to the trigger's
/// own width.
class _VaultMenu<T> extends StatefulWidget {
  final List<VaultDropdownItem<T>> items;
  final T? value;

  /// `null` leaves the trigger inert.
  final ValueChanged<T>? onSelected;

  final TextStyle itemTextStyle;
  final double itemHeight;

  /// Builds the control the menu hangs from. [toggle] opens and closes it;
  /// [isOpen] lets the trigger show that it is the one holding the menu.
  final Widget Function(BuildContext context, VoidCallback toggle, bool isOpen)
      triggerBuilder;

  const _VaultMenu({
    required this.items,
    required this.value,
    required this.onSelected,
    required this.itemTextStyle,
    required this.itemHeight,
    required this.triggerBuilder,
  });

  @override
  State<_VaultMenu<T>> createState() => _VaultMenuState<T>();
}

class _VaultMenuState<T> extends State<_VaultMenu<T>> {
  final MenuController _controller = MenuController();
  final GlobalKey _triggerKey = GlobalKey();

  bool _isOpen = false;

  /// The trigger's rendered width, so the menu can match it.
  ///
  /// Measured after layout rather than read from constraints: a trigger is
  /// usually stretched by the row or column holding it, so its width is not
  /// known while building.
  double? _menuWidth;

  void _measureTrigger() {
    if (!mounted) return;

    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    if (box.size.width != _menuWidth) {
      setState(() => _menuWidth = box.size.width);
    }
  }

  void _setOpen(bool value) {
    if (!mounted || _isOpen == value) return;

    // A menu can report itself closed from inside a build — a window resize
    // does exactly that — so settle after the frame rather than throwing.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isOpen != value) setState(() => _isOpen = value);
      });
      return;
    }

    setState(() => _isOpen = value);
  }

  void _toggle() {
    if (_controller.isOpen) {
      _controller.close();
    } else {
      _controller.open();
    }
  }

  List<Widget> _buildItems() {
    return [
      for (final item in widget.items)
        _MenuRow(
          label: item.label,
          isSelected: item.value == widget.value,
          height: widget.itemHeight,
          textStyle: widget.itemTextStyle,
          onPressed: widget.onSelected == null
              ? null
              : () => widget.onSelected!(item.value),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Re-measured after every layout so the menu keeps up with window resizes.
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTrigger());

    final colors = Theme.of(context).colorScheme;
    final width = _menuWidth;

    return MenuAnchor(
      controller: _controller,
      consumeOutsideTap: true,
      crossAxisUnconstrained: false,
      // Clear of the trigger's border, close enough to still read as attached.
      alignmentOffset: const Offset(0, 4),
      onOpen: () => _setOpen(true),
      onClose: () => _setOpen(false),
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(3),
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 4),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: colors.outlineVariant),
          ),
        ),
        // Equal minimum and maximum pin the menu to the trigger's width.
        minimumSize: WidgetStatePropertyAll(Size(width ?? 0, 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(width ?? double.infinity, _menuMaxHeight),
        ),
      ),
      menuChildren: _buildItems(),
      builder: (context, controller, child) => KeyedSubtree(
        key: _triggerKey,
        child: widget.triggerBuilder(context, _toggle, _isOpen),
      ),
    );
  }
}

/// One row of a dropdown menu, ticked when it is the current choice.
class _MenuRow extends StatelessWidget {
  final String label;
  final bool isSelected;
  final double height;
  final TextStyle textStyle;
  final VoidCallback? onPressed;

  const _MenuRow({
    required this.label,
    required this.isSelected,
    required this.height,
    required this.textStyle,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return MenuItemButton(
      onPressed: onPressed,
      style: MenuItemButton.styleFrom(
        minimumSize: Size.fromHeight(height),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        foregroundColor: isSelected ? colors.primary : colors.onSurface,
        backgroundColor:
            isSelected ? colors.primary.withValues(alpha: 0.08) : null,
        textStyle: textStyle,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
          if (isSelected) ...[
            const SizedBox(width: 8),
            Icon(Icons.check_rounded, size: 16, color: colors.primary),
          ],
        ],
      ),
    );
  }
}

/// Makes a trigger tappable without the ripple an input should not have.
class _Trigger extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _Trigger({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor:
          onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}

/// A dropdown that lines up with the text fields around it.
///
/// Stands in for `DropdownButtonFormField`: it is a [FormField], so
/// [validator] and `Form.validate` keep working as before.
class VaultDropdownField<T> extends FormField<T> {
  /// `null` disables the field.
  final ValueChanged<T?>? onChanged;

  VaultDropdownField({
    super.key,
    required List<VaultDropdownItem<T>> items,
    required super.initialValue,
    required this.onChanged,
    InputDecoration decoration = const InputDecoration(),
    super.validator,
  }) : super(
          builder: (field) {
            final context = field.context;
            final theme = Theme.of(context);
            final colors = theme.colorScheme;

            final isEnabled = onChanged != null && items.isNotEmpty;

            final selected =
                items.where((item) => item.value == field.value).toList();
            final hasSelection = selected.isNotEmpty;

            final base =
                decoration.applyDefaults(InputDecorationTheme.of(context));
            final hintText = base.hintText;

            // The hint is drawn below, beside the chevron, so the decorator
            // only needs to know one exists in order to float its label.
            final effective = base.copyWith(
              enabled: isEnabled,
              errorText: field.errorText,
              hintText: hintText == null ? null : '',
            );

            final textStyle =
                (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
              fontSize: 14,
            );

            return _VaultMenu<T>(
              items: items,
              value: field.value,
              onSelected: isEnabled ? field.didChange : null,
              itemTextStyle: textStyle,
              itemHeight: 40,
              triggerBuilder: (context, toggle, isOpen) => _Trigger(
                onTap: isEnabled ? toggle : null,
                child: InputDecorator(
                  decoration: effective,
                  isEmpty: !hasSelection && hintText == null,
                  isFocused: isOpen,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          hasSelection ? selected.first.label : hintText ?? '',
                          overflow: TextOverflow.ellipsis,
                          style: textStyle.copyWith(
                            color: hasSelection && isEnabled
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      _Chevron(isOpen: isOpen, color: colors.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            );
          },
        );

  @override
  FormFieldState<T> createState() => _VaultDropdownFieldState<T>();
}

class _VaultDropdownFieldState<T> extends FormFieldState<T> {
  VaultDropdownField<T> get _field => widget as VaultDropdownField<T>;

  @override
  void didChange(T? value) {
    super.didChange(value);
    _field.onChanged?.call(value);
  }

  @override
  void didUpdateWidget(VaultDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The page owning the value may have changed it from elsewhere.
    if (oldWidget.initialValue != widget.initialValue) {
      setValue(widget.initialValue);
    }
  }
}

/// A compact dropdown for toolbars, where there is no form to line up with.
class VaultDropdownButton<T> extends StatelessWidget {
  final List<VaultDropdownItem<T>> items;
  final T value;
  final ValueChanged<T> onChanged;

  const VaultDropdownButton({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = items.where((item) => item.value == value).toList();

    return _VaultMenu<T>(
      items: items,
      value: value,
      onSelected: onChanged,
      itemTextStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      itemHeight: 32,
      triggerBuilder: (context, toggle, isOpen) => _Trigger(
        onTap: toggle,
        child: Container(
          height: 34,
          padding: const EdgeInsets.only(left: 10, right: 6),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
            border: Border.all(
              color: isOpen ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                selected.isEmpty ? '' : selected.first.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              _Chevron(isOpen: isOpen, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Points down while the menu is shut and up while it is open.
class _Chevron extends StatelessWidget {
  final bool isOpen;
  final Color color;

  const _Chevron({required this.isOpen, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: isOpen ? 0.5 : 0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: Icon(Icons.expand_more_rounded, size: 18, color: color),
    );
  }
}
