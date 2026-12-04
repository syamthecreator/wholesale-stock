import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:wholesale_stock/providers/theme_provider.dart';
import 'package:wholesale_stock/providers/wholesale_stock_provider.dart';

import '../../core/theme/ds_colors.dart';
import '../../core/theme/ds_theme.dart';
import '../../core/theme/ds_tokens.dart';

/// Brand mark used in the sidebar and drawer.
class WsBrandMark extends StatelessWidget {
  const WsBrandMark({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final mark = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: c.brandGradient,
        borderRadius: BorderRadius.circular(DsRadius.md),
        boxShadow: [
          BoxShadow(
            color: c.primaryStrong.withValues(alpha: c.isDark ? 0.45 : 0.28),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Icon(
        RemixIcons.pulse_line,
        color: Colors.white,
        size: 19,
      ),
    );

    if (compact) return mark;

    return Row(
      children: [
        mark,
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Stock Analytics',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.heading.copyWith(fontSize: 15.5, letterSpacing: -0.2),
              ),
              Text(
                'Wholesale Manager',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.caption.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Navigation rail contents. Rendered persistently on wide screens and inside
/// a [Drawer] on phones / tablets.
class WsSidebar extends StatefulWidget {
  const WsSidebar({
    super.key,
    required this.onAddShop,
    this.onNavigated,
    this.collapsed = false,
    this.onToggleCollapse,
    this.width = 256,
    this.collapsedWidth = 72,
    this.showBorder = true,
  });

  final VoidCallback onAddShop;

  /// Called after the user picks a destination (used to close the drawer).
  final VoidCallback? onNavigated;

  /// Whether the desktop rail is collapsed to icon-only mode.
  final bool collapsed;

  /// Optional callback to toggle [collapsed] on desktop.
  final VoidCallback? onToggleCollapse;

  final double width;
  final double collapsedWidth;
  final bool showBorder;

  @override
  State<WsSidebar> createState() => _WsSidebarState();
}

class _WsSidebarState extends State<WsSidebar> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    final t = context.dsText;
    final provider = context.watch<WholesaleStockProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final selectedShop = provider.selectedShop;
    final isDark = themeProvider.isDark;
    final isCollapsed = widget.collapsed;
    final targetWidth = isCollapsed ? widget.collapsedWidth : widget.width;

    final allShops = provider.shops;
    final filteredShops = _query.trim().isEmpty
        ? allShops
        : allShops
              .where(
                (s) => s.name.toLowerCase().contains(_query.trim().toLowerCase()),
              )
              .toList();

    final totalBranches = allShops.fold<int>(
      0,
      (sum, s) => sum + provider.branchesForShop(s.id).length,
    );

    return AnimatedContainer(
      duration: DsMotion.base,
      curve: DsMotion.curve,
      width: targetWidth,
      decoration: BoxDecoration(
        color: c.sidebarBg,
        border: widget.showBorder
            ? Border(right: BorderSide(color: c.border))
            : null,
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(c, isCollapsed),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 14),
            if (!isCollapsed) ...[
              _sectionLabel(t, 'WORKSPACE'),
              const SizedBox(height: 6),
            ],
            _NavItem(
              icon: RemixIcons.dashboard_3_line,
              activeIcon: RemixIcons.dashboard_3_fill,
              label: 'Overview',
              collapsed: isCollapsed,
              active: selectedShop == null,
              onTap: () {
                provider.selectShop(null);
                widget.onNavigated?.call();
              },
            ),
            const SizedBox(height: 18),
            _buildShopsHeader(c, t, allShops.length, isCollapsed),
            if (!isCollapsed && allShops.length >= 4) ...[
              const SizedBox(height: 8),
              _buildShopSearch(c, t),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: allShops.isEmpty
                  ? _buildEmptyShops(t, isCollapsed)
                  : (filteredShops.isEmpty
                        ? _buildNoSearchMatches(t)
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 10),
                            itemCount: filteredShops.length,
                            itemBuilder: (_, i) {
                              final shop = filteredShops[i];
                              final branchCount = provider
                                  .branchesForShop(shop.id)
                                  .length;
                              final accent =
                                  c.chartSeries[i % c.chartSeries.length];
                              return _NavItem(
                                icon: RemixIcons.store_2_line,
                                monogram: _monogramFor(shop.name),
                                monogramColor: accent,
                                label: shop.name,
                                trailingCount: branchCount,
                                collapsed: isCollapsed,
                                active: selectedShop?.id == shop.id,
                                onTap: () {
                                  provider.selectShop(shop.id);
                                  widget.onNavigated?.call();
                                },
                              );
                            },
                          )),
            ),
            Divider(height: 1, color: c.divider),
            _buildFooter(
              c: c,
              t: t,
              isCollapsed: isCollapsed,
              isDark: isDark,
              shopCount: allShops.length,
              branchCount: totalBranches,
              last30Days: provider.last30DaysOnly,
              onSelectTheme: themeProvider.setThemeMode,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(DsColors c, bool isCollapsed) {
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            const WsBrandMark(compact: true),
            if (widget.onToggleCollapse != null) ...[
              const SizedBox(height: 10),
              _CollapseButton(
                collapsed: true,
                onTap: widget.onToggleCollapse!,
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
      child: Row(
        children: [
          const Expanded(child: WsBrandMark()),
          if (widget.onToggleCollapse != null)
            _CollapseButton(
              collapsed: false,
              onTap: widget.onToggleCollapse!,
            ),
        ],
      ),
    );
  }

  Widget _buildShopsHeader(
    DsColors c,
    DsText t,
    int shopCount,
    bool isCollapsed,
  ) {
    if (isCollapsed) {
      return Center(
        child: Tooltip(
          message: 'Add shop',
          child: InkWell(
            borderRadius: BorderRadius.circular(DsRadius.sm),
            onTap: widget.onAddShop,
            child: Container(
              width: 36,
              height: 30,
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(DsRadius.sm),
                border: Border.all(color: c.primary.withValues(alpha: 0.2)),
              ),
              child: Icon(RemixIcons.add_line, size: 16, color: c.primary),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 14, 0),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Text('WHOLESALE SHOPS', style: t.label),
                if (shopCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(DsRadius.pill),
                    ),
                    child: Text(
                      '$shopCount',
                      style: t.caption.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Tooltip(
            message: 'Add shop',
            child: InkWell(
              borderRadius: BorderRadius.circular(DsRadius.sm),
              onTap: widget.onAddShop,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(DsRadius.sm),
                ),
                child: Icon(RemixIcons.add_line, size: 14, color: c.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopSearch(DsColors c, DsText t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        height: 34,
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(DsRadius.sm),
          border: Border.all(color: c.border),
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _query = v),
          style: t.caption.copyWith(color: c.textPrimary, fontSize: 12.5),
          decoration: InputDecoration(
            hintText: 'Filter shops...',
            hintStyle: t.caption.copyWith(color: c.textMuted, fontSize: 12),
            prefixIcon: Icon(
              RemixIcons.search_line,
              size: 14,
              color: c.textMuted,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 32,
              minHeight: 32,
            ),
            suffixIcon: _query.isEmpty
                ? null
                : InkWell(
                    onTap: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                    child: Icon(
                      RemixIcons.close_line,
                      size: 14,
                      color: c.textMuted,
                    ),
                  ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyShops(DsText t, bool isCollapsed) {
    if (isCollapsed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Text('No shops added yet', style: t.caption),
    );
  }

  Widget _buildNoSearchMatches(DsText t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Text('No matching shops', style: t.caption),
    );
  }

  Widget _buildFooter({
    required DsColors c,
    required DsText t,
    required bool isCollapsed,
    required bool isDark,
    required int shopCount,
    required int branchCount,
    required bool last30Days,
    required ValueChanged<ThemeMode> onSelectTheme,
  }) {
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Tooltip(
            message: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            child: InkWell(
              borderRadius: BorderRadius.circular(DsRadius.md),
              onTap: () =>
                  onSelectTheme(isDark ? ThemeMode.light : ThemeMode.dark),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(DsRadius.md),
                  border: Border.all(color: c.border),
                ),
                child: Icon(
                  isDark ? RemixIcons.sun_line : RemixIcons.moon_line,
                  size: 17,
                  color: c.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: c.surfaceAlt.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(DsRadius.sm),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: c.success.solid,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$shopCount shops • $branchCount branches',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(
                      fontSize: 11.5,
                      color: c.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(DsRadius.pill),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    last30Days ? '30d' : 'All',
                    style: t.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _ThemeSwitch(isDark: isDark, onSelect: onSelectTheme),
        ],
      ),
    );
  }

  Widget _sectionLabel(DsText t, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Text(text, style: t.label),
  );

  static String _monogramFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

class _CollapseButton extends StatelessWidget {
  const _CollapseButton({required this.collapsed, required this.onTap});

  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ds;
    return Tooltip(
      message: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DsRadius.sm),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c.surfaceAlt,
            borderRadius: BorderRadius.circular(DsRadius.sm),
            border: Border.all(color: c.border),
          ),
          child: Icon(
            collapsed
                ? RemixIcons.sidebar_unfold_line
                : RemixIcons.sidebar_fold_line,
            size: 15,
            color: c.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.activeIcon,
    this.monogram,
    this.monogramColor,
    this.trailingCount,
    this.collapsed = false,
  });

  final IconData icon;
  final IconData? activeIcon;
  final String? monogram;
  final Color? monogramColor;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? trailingCount;
  final bool collapsed;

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

    Widget leading;
    if (widget.monogram != null) {
      final accent = widget.monogramColor ?? c.primary;
      leading = Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? c.primary : accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(DsRadius.sm - 2),
          border: Border.all(
            color: active ? c.primary : accent.withValues(alpha: 0.28),
          ),
        ),
        child: Text(
          widget.monogram!,
          style: t.caption.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: active ? c.onPrimary : accent,
            letterSpacing: 0.2,
          ),
        ),
      );
    } else {
      leading = Icon(
        active ? (widget.activeIcon ?? widget.icon) : widget.icon,
        size: 18,
        color: active ? c.primary : c.textMuted,
      );
    }

    if (widget.collapsed) {
      final tooltipText = widget.trailingCount != null
          ? '${widget.label} (${widget.trailingCount})'
          : widget.label;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        child: Tooltip(
          message: tooltipText,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(DsRadius.md),
              child: AnimatedContainer(
                duration: DsMotion.fast,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? c.primarySoft
                      : (_hover ? c.surfaceHover : Colors.transparent),
                  borderRadius: BorderRadius.circular(DsRadius.md),
                  border: Border.all(
                    color: active
                        ? c.primary.withValues(alpha: 0.24)
                        : Colors.transparent,
                  ),
                ),
                child: leading,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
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
              border: Border.all(
                color: active
                    ? c.primary.withValues(alpha: 0.2)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: DsMotion.fast,
                  width: 3,
                  height: 16,
                  margin: const EdgeInsets.only(right: 9),
                  decoration: BoxDecoration(
                    color: active ? c.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(DsRadius.pill),
                  ),
                ),
                leading,
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
                if (widget.trailingCount != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: active ? c.surface : c.surfaceAlt,
                      borderRadius: BorderRadius.circular(DsRadius.pill),
                      border: Border.all(
                        color: active
                            ? c.primary.withValues(alpha: 0.18)
                            : c.border,
                      ),
                    ),
                    child: Text(
                      '${widget.trailingCount}',
                      style: t.caption.copyWith(
                        fontSize: 11,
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
              padding: const EdgeInsets.symmetric(vertical: 8),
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
                    size: 14,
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
