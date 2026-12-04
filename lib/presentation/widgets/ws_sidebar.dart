import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:wholesale_stock/providers/theme_provider.dart';
import 'package:wholesale_stock/providers/wholesale_stock_provider.dart';

import '../../core/theme/ds_theme.dart';
import '../../core/theme/ds_tokens.dart';

/// Brand mark used in the sidebar and drawer.
class WsBrandMark extends StatelessWidget {
  const WsBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: c.brandGradient,
            borderRadius: BorderRadius.circular(DsRadius.lg - 2),
            boxShadow: [
              BoxShadow(
                color: c.primaryStrong.withValues(alpha: c.isDark ? 0.45 : 0.3),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: const Icon(
            RemixIcons.pulse_line,
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Stock Analytics', style: t.heading.copyWith(fontSize: 16.5)),
            Text(
              'Wholesale Stock Manager',
              style: t.caption.copyWith(fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }
}

/// Navigation rail contents. Rendered persistently on wide screens and inside
/// a [Drawer] on phones / tablets.
class WsSidebar extends StatelessWidget {
  const WsSidebar({
    super.key,
    required this.onAddShop,
    this.onNavigated,
    this.width = 240,
    this.showBorder = true,
  });

  final VoidCallback onAddShop;

  /// Called after the user picks a destination (used to close the drawer).
  final VoidCallback? onNavigated;
  final double width;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final provider = context.watch<WholesaleStockProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final selectedShop = provider.selectedShop;
    final isDark = themeProvider.isDark;

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: c.sidebarBg,
        border: showBorder ? Border(right: BorderSide(color: c.border)) : null,
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: WsBrandMark(),
            ),
            _sectionLabel(t, 'WORKSPACE'),
            const SizedBox(height: 6),
            _NavItem(
              icon: RemixIcons.dashboard_3_line,
              label: 'Overview',
              active: selectedShop == null,
              onTap: () {
                provider.selectShop(null);
                onNavigated?.call();
              },
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 14, 0),
              child: Row(
                children: [
                  Expanded(child: Text('WHOLESALE SHOPS', style: t.label)),
                  Tooltip(
                    message: 'Add shop',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(DsRadius.sm),
                      onTap: onAddShop,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(DsRadius.sm),
                        ),
                        child: Icon(
                          RemixIcons.add_line,
                          size: 14,
                          color: c.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: provider.shops.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      child: Text('No shops added yet', style: t.caption),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 8),
                      itemCount: provider.shops.length,
                      itemBuilder: (_, i) {
                        final shop = provider.shops[i];
                        final branchCount = provider
                            .branchesForShop(shop.id)
                            .length;
                        return _NavItem(
                          icon: RemixIcons.store_2_line,
                          label: shop.name,
                          trailingCount: branchCount,
                          active: selectedShop?.id == shop.id,
                          onTap: () {
                            provider.selectShop(shop.id);
                            onNavigated?.call();
                          },
                        );
                      },
                    ),
            ),
            Divider(height: 1, color: c.divider),
            Padding(
              padding: const EdgeInsets.all(14),
              child: _ThemeSwitch(
                isDark: isDark,
                onSelect: themeProvider.setThemeMode,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(DsText t, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Text(text, style: t.label),
  );
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.trailingCount,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? trailingCount;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final active = widget.active;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(DsRadius.md),
          child: AnimatedContainer(
            duration: DsMotion.fast,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: active
                  ? c.primarySoft
                  : (_hover ? c.surfaceHover : Colors.transparent),
              borderRadius: BorderRadius.circular(DsRadius.md),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: DsMotion.fast,
                  width: 3,
                  height: 18,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: active ? c.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(DsRadius.pill),
                  ),
                ),
                Icon(
                  widget.icon,
                  size: 18,
                  color: active ? c.primary : c.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
                if (widget.trailingCount != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: active ? c.surface : c.surfaceAlt,
                      borderRadius: BorderRadius.circular(DsRadius.pill),
                    ),
                    child: Text(
                      '${widget.trailingCount}',
                      style: t.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: active ? c.primary : c.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeSwitch extends StatelessWidget {
  const _ThemeSwitch({required this.isDark, required this.onSelect});

  final bool isDark;
  final ValueChanged<ThemeMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;

    Widget option({
      required IconData icon,
      required String label,
      required bool selected,
      required ThemeMode mode,
      required String tooltip,
    }) {
      return Expanded(
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            onTap: selected ? null : () => onSelect(mode),
            borderRadius: BorderRadius.circular(DsRadius.md - 2),
            child: AnimatedContainer(
              duration: DsMotion.fast,
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: selected ? c.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(DsRadius.md - 2),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: c.shadow.withValues(
                            alpha: c.isDark ? 0.3 : 0.08,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? c.primary : c.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: t.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(DsRadius.md),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          option(
            icon: RemixIcons.sun_line,
            label: 'Light',
            selected: !isDark,
            mode: ThemeMode.light,
            tooltip: 'Light mode',
          ),
          option(
            icon: RemixIcons.moon_line,
            label: 'Dark',
            selected: isDark,
            mode: ThemeMode.dark,
            tooltip: 'Dark mode',
          ),
        ],
      ),
    );
  }
}
