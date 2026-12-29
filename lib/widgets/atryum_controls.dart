import '../constants/atryum_typography.dart';
import 'package:flutter/material.dart';
import 'atryum_card.dart';

import '../constants/atryum_style.dart';
import 'atryum_backdrop.dart';
import 'atryum_cover_art.dart';
import 'atryum_glass.dart';

class AtryumExploreLogo extends StatelessWidget {
  const AtryumExploreLogo({super.key, this.width = 58});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Atryum',
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: width,
          height: width * 672 / 864,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/atryum/explore-lockup.png',
                color: AtryumStyle.ember,
                excludeFromSemantics: true,
              ),
              Positioned(
                left: 0,
                right: 0,
                top: width * 418 / 864,
                height: width * 252 / 864,
                child: Image.asset(
                  'assets/atryum/wordmark-lowercase.png',
                  color: AtryumStyle(context).ink,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AtryumLogo extends StatelessWidget {
  const AtryumLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Atryum',
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/atryum/symbol.png',
              width: 52,
              height: 36,
              color: AtryumStyle.ember,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 4),
            Image.asset(
              'assets/atryum/wordmark.png',
              width: 140,
              height: 26,
              color: AtryumStyle(context).ink,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// One pill group for the mode switch and the main navigation.
class AtryumTabs extends StatelessWidget {
  final List<({IconData icon, String label})> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool floating;

  const AtryumTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.floating = false,
  });

  @override
  Widget build(BuildContext context) {
    final glass = AtryumGlass(context);
    final tabs = DecoratedBox(
      decoration: glass.surface(
        borderWidth: floating ? 1.2 : .9,
        floatingBase: floating,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: floating ? 8 : 1,
          vertical: floating ? 5 : 1,
        ),
        child: Row(
          children: [
            for (int i = 0; i < items.length; i++)
              Expanded(child: _tab(context, i, glass)),
          ],
        ),
      ),
    );
    if (!floating) return glass.backdrop(tabs);
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: AtryumStyle.capsule,
        boxShadow: [AtryumStyle.shadow],
      ),
      child: glass.backdrop(tabs, sigma: 12),
    );
  }

  Widget _tab(BuildContext context, int index, AtryumGlass glass) {
    final selected = index == selectedIndex;
    final item = items[index];
    final color = selected ? AtryumStyle.white : glass.style.ink;
    final label = Text(
      item.label,
      style:
          (floating
                  ? AtryumTypography.navigation
                  : AtryumTypography.control(15))
              .forScreen(context)
              .copyWith(color: color),
      maxLines: 1,
    );
    final icon = Icon(item.icon, size: floating ? 23 : 20, color: color);
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onSelected(index),
          borderRadius: AtryumStyle.capsule,
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              constraints: BoxConstraints(minHeight: floating ? 52 : 44),
              padding: EdgeInsets.symmetric(
                vertical: floating ? 5 : 7,
                horizontal: 5,
              ),
              decoration: glass.surface(selected: selected, insideTrack: true),
              child: Center(
                heightFactor: 1,
                child: floating
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          icon,
                          const SizedBox(height: 2),
                          FittedBox(fit: BoxFit.scaleDown, child: label),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          icon,
                          const SizedBox(width: 7),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: label,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AtryumNavigation extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const AtryumNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: AtryumTabs(
            floating: true,
            selectedIndex: selectedIndex,
            onSelected: onDestinationSelected,
            items: const [
              (icon: Icons.explore_outlined, label: 'Explorar'),
              (icon: Icons.add_circle_outline, label: 'Crear'),
              (icon: Icons.grid_view_rounded, label: 'Mi espacio'),
              (icon: Icons.person_outline, label: 'Perfil'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keep each route opaque during transitions, including modal navigation.
/// The four home tabs share one backdrop through HomeScreen.
class AtryumScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final bool extendBody;
  final AtryumBackdropVariant backdropVariant;

  const AtryumScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.extendBody = false,
    this.backdropVariant = AtryumBackdropVariant.general,
  });

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AtryumBackdrop(variant: backdropVariant),
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        extendBody: extendBody,
        bottomNavigationBar: bottomNavigationBar,
        body: body,
      ),
    ],
  );
}

class AtryumActionIcon extends StatelessWidget {
  final IconData icon;
  final bool liquidGlass;
  const AtryumActionIcon(this.icon, {super.key, this.liquidGlass = false});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: liquidGlass
        ? AtryumGlass(context).surface(selected: true)
        : BoxDecoration(
            shape: BoxShape.circle,
            gradient: AtryumStyle.selection,
            border: Border.all(color: AtryumStyle.rim),
          ),
    child: Icon(icon, size: 21, color: AtryumStyle.white),
  );
}

class AtryumTitle extends StatelessWidget {
  final String text;
  const AtryumTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/atryum/symbol.png',
          width: 40.25,
          height: 32.2,
          color: AtryumStyle.ember,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            style: AtryumTypography.screenTitle.forScreen(
              context,
              weight: FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// A single glass surface for related settings. ListTile and its ink
/// effects use the same material so individual rows remain tappable.
class AtryumGroup extends StatelessWidget {
  final List<Widget> children;
  const AtryumGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) => AtryumCard(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: ListTile.divideTiles(
        context: context,
        tiles: children,
      ).toList(),
    ),
  );
}

class AtryumCover extends StatelessWidget {
  final IconData? icon;
  final bool adaptive;
  final bool creating;
  const AtryumCover({
    super.key,
    this.icon,
    this.adaptive = true,
    this.creating = false,
  });

  @override
  Widget build(BuildContext context) {
    if (adaptive) {
      return AtryumCoverArt(
        design: creating
            ? AtryumCoverDesign.sculpturalLiquid
            : AtryumCoverDesign.sculptedRelief,
        icon: icon,
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/atryum/dark.webp',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(gradient: AtryumStyle.posterLight),
        ),
        Align(
          alignment: const Alignment(.94, -.88),
          child: FractionallySizedBox(
            widthFactor: .72,
            heightFactor: .8,
            child: Image.asset(
              'assets/atryum/symbol.png',
              color: AtryumStyle.silver.withValues(alpha: .64),
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
        if (icon != null)
          Align(
            alignment: Alignment.center,
            child: Icon(icon, size: 28, color: AtryumStyle.white),
          ),
      ],
    );
  }
}

/// Retains the surrounding DefaultTabController, including page swipes.
class AtryumTabStrip extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> tabs;
  final bool liquidGlass;
  const AtryumTabStrip({
    super.key,
    required this.tabs,
    this.liquidGlass = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final glass = AtryumGlass(context);
    final style = glass.style;
    final label = AtryumTypography.control(
      tabs.length > 2 ? 13 : 14,
    ).forScreen(context);
    final strip = Container(
      height: preferredSize.height - 8,
      padding: const EdgeInsets.all(2),
      decoration: liquidGlass
          ? glass.surface()
          : BoxDecoration(
              borderRadius: AtryumStyle.capsule,
              color: style.matte,
              border: Border.all(color: style.stroke),
            ),
      child: TabBar(
        indicator: liquidGlass
            ? glass.surface(selected: true, insideTrack: true)
            : null,
        labelPadding: const EdgeInsets.symmetric(horizontal: 3),
        labelStyle: label,
        unselectedLabelStyle: label,
        tabs: [
          for (final item in tabs)
            Tab(
              child: FittedBox(fit: BoxFit.scaleDown, child: item),
            ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: liquidGlass ? glass.backdrop(strip) : strip,
    );
  }
}

/// Payment time limits and refund conditions share a high-contrast notice.
class AtryumPaymentNotice extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  const AtryumPaymentNotice({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
  });
  @override
  Widget build(BuildContext context) {
    final style = AtryumStyle(context);
    final accent = style.dark ? Colors.amber.shade200 : Colors.brown.shade900;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          Colors.amber.withValues(alpha: .11),
          style.panel,
        ),
        border: Border.all(color: accent.withValues(alpha: .55)),
        borderRadius: AtryumStyle.poster,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(color: accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}
