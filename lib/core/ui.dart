import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'io.dart';

const gap = SizedBox(height: 18);
const smallGap = SizedBox(height: 8);
Color muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface.withValues(alpha: .67);
Color accent(BuildContext context) => Theme.of(context).colorScheme.primary;

class Brand {
  const Brand(
    this.name,
    this.tagline,
    this.workspace,
    this.icon,
    this.primary,
    this.paper,
    this.ink,
    this.darkAccent, {
    this.darkFirst = false,
    this.serif = false,
    this.sidebar,
    this.darkPaper,
    this.darkSurface,
    this.alertsLabel = 'Attention indicators',
    this.alertsDescription = 'Highlight items that may need your attention.',
  });
  final String name, tagline, workspace;
  final IconData icon;
  final Color primary, paper, ink, darkAccent;
  final Color? sidebar, darkPaper, darkSurface;
  final String alertsLabel, alertsDescription;
  final bool darkFirst, serif;

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final color = dark ? darkAccent : primary;
    final base = ThemeData(brightness: brightness);
    final background = dark ? darkPaper ?? const Color(0xff0d1520) : paper;
    final surface = dark ? darkSurface ?? const Color(0xff151e2b) : Color.lerp(paper, Colors.white, .7)!;
    final scheme = ColorScheme.fromSeed(
      seedColor: color,
      brightness: brightness,
    ).copyWith(
      primary: color,
      onPrimary: dark ? const Color(0xff102018) : Colors.white,
      surface: surface,
      onSurface: dark ? const Color(0xffedf0e8) : ink,
      outlineVariant: Color.alphaBlend(color.withValues(alpha: .19), background),
    );
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(7));
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(7));
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      textTheme: base.textTheme.copyWith(
        displaySmall: base.textTheme.displaySmall?.copyWith(
          fontFamily: serif ? 'serif' : null,
          fontFamilyFallback: serif ? const ['Georgia', 'Times New Roman'] : null,
          fontWeight: serif ? FontWeight.w400 : FontWeight.w700,
          letterSpacing: -1.35,
          height: 1.06,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -.55,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.38),
      ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: border,
        enabledBorder: border.copyWith(
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(horizontal: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          side: BorderSide(color: scheme.outlineVariant),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerColor: scheme.outlineVariant,
    );
  }
}

class Destination {
  const Destination(this.label, this.icon);
  final String label;
  final IconData icon;
}

typedef PageBuilder = Widget Function(BuildContext, int, ValueChanged<int>);

class PortfolioApp extends StatefulWidget {
  const PortfolioApp({
    super.key,
    required this.brand,
    required this.data,
    required this.destinations,
    required this.buildPage,
  });
  final Brand brand;
  final LocalData data;
  final List<Destination> destinations;
  final PageBuilder buildPage;
  @override
  State<PortfolioApp> createState() => _PortfolioAppState();
}

class _PortfolioAppState extends State<PortfolioApp> {
  late Future<void> loading = widget.data.load();

  @override
  void didUpdateWidget(covariant PortfolioApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) loading = widget.data.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.data,
    builder: (context, _) => MaterialApp(
      title: widget.brand.name,
      debugShowCheckedModeBanner: false,
      themeAnimationDuration:
          WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 220),
      theme: widget.brand.theme(Brightness.light),
      darkTheme: widget.brand.theme(Brightness.dark),
      themeMode: switch (widget.data.setting('theme')) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => widget.brand.darkFirst ? ThemeMode.dark : ThemeMode.light,
      },
      home: FutureBuilder<void>(
        future: loading,
        builder: (context, status) {
          if (status.connectionState != ConnectionState.done || status.hasError) {
            return _OpeningWorkspace(
              brand: widget.brand,
              failed: status.connectionState == ConnectionState.done && status.hasError,
              retry: () => setState(() => loading = widget.data.load()),
            );
          }
          return _Workspace(
            widget.brand,
            widget.data,
            widget.destinations,
            widget.buildPage,
          );
        },
      ),
    ),
  );
}

class _Workspace extends StatefulWidget {
  const _Workspace(this.brand, this.data, this.tabs, this.page);
  final Brand brand;
  final LocalData data;
  final List<Destination> tabs;
  final PageBuilder page;
  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _OpeningWorkspace extends StatelessWidget {
  const _OpeningWorkspace({
    required this.brand,
    required this.failed,
    required this.retry,
  });

  final Brand brand;
  final bool failed;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 350),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Kicker(brand.name),
                  const SizedBox(height: 14),
                  Text(
                    failed ? 'Workspace unavailable' : 'Opening workspace',
                    style: Theme.of(context).textTheme.headlineSmall,
                    semanticsLabel: failed ? null : 'Opening local workspace',
                  ),
                  const SizedBox(height: 12),
                  if (failed) ...[
                    Text(
                      'Your local records could not be read. You can try opening them again.',
                      style: TextStyle(color: muted(context)),
                    ),
                    gap,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ),
                  ] else
                    LinearProgressIndicator(
                      value: reduced ? 0 : null,
                      semanticsLabel: 'Reading local data',
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceState extends State<_Workspace>
    with SingleTickerProviderStateMixin {
  final visited = <int>{0};
  int tab = 0;
  bool welcomeHidden = false;

  int? _outgoingTab;
  double _direction = 1;

  late final AnimationController _pageMotion = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 220),
  )..addStatusListener(_finishSlide);
  late final Animation<double> _slideProgress = _pageMotion.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );

  void select(int value) {
    if (tab == value) return;

    // Rapid navigation goes straight to the requested page.
    final animate = !_pageMotion.isAnimating &&
        !MediaQuery.disableAnimationsOf(context);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _outgoingTab = animate ? tab : null;
      _direction = value > tab ? 1 : -1;
      tab = value;
      visited.add(value);
    });
    if (animate) {
      _pageMotion.forward(from: 0);
    } else {
      _pageMotion.value = 1;
    }
  }

  void _finishSlide(AnimationStatus status) {
    if (status == AnimationStatus.completed && _outgoingTab != null) {
      setState(() => _outgoingTab = null);
    }
  }

  @override
  void dispose() {
    _pageMotion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = widget.brand;
    final data = widget.data;
    final colors = Theme.of(context).colorScheme;
    final settings = widget.tabs.length;
    final destinations = [
      ...widget.tabs,
      const Destination('Settings', Icons.tune_rounded),
    ];
    final railBackground = brand.sidebar ?? colors.surface;
    final railText = brand.sidebar == null ? colors.onSurface : const Color(0xfff6f1e4);
    final railAccent = brand.sidebar == null ? colors.primary : const Color(0xffefd08e);

    return LayoutBuilder(
      builder: (context, space) {
        final hasRail = space.maxWidth >= 760 && space.maxHeight >= 430;
        final compactRail = hasRail && space.maxWidth < 1080;
        final name = Text(
          brand.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: hasRail ? railText : colors.onSurface,
            fontSize: hasRail ? 28 : 25,
            letterSpacing: -.7,
          ),
        );
        final pages = ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final index in visited)
                _pagePanel(index, settings, hasRail && !compactRail),
            ],
          ),
        );
        return Scaffold(
          appBar: hasRail
              ? null
              : AppBar(
                  title: name,
                  toolbarHeight: 55,
                  actions: [
                    IconButton(
                      tooltip: 'Settings',
                      isSelected: tab == settings,
                      onPressed: () => select(settings),
                      icon: const Icon(Icons.tune_rounded),
                      selectedIcon: Icon(Icons.tune_rounded, color: colors.primary),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
          bottomNavigationBar: hasRail
              ? null
              : Material(
                  color: colors.surface,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Divider(height: 1),
                        Row(
                          children: [
                            for (final (index, destination) in widget.tabs.indexed)
                              Expanded(
                                child: _WorkspaceLink(
                                  destination: destination,
                                  active: tab == index,
                                  color: colors.onSurface,
                                  highlight: colors.primary,
                                  onTap: () => select(index),
                                  compact: true,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          body: SafeArea(
            top: hasRail,
            bottom: false,
            child: Row(
              children: [
                if (hasRail)
                  SizedBox(
                    width: compactRail ? 68 : 222,
                    child: Material(
                      color: railBackground,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          compactRail ? 8 : 15,
                          14,
                          compactRail ? 8 : 15,
                          12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 54,
                              child: Row(
                                mainAxisAlignment: compactRail
                                    ? MainAxisAlignment.center
                                    : MainAxisAlignment.start,
                                children: [
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: railAccent.withValues(alpha: .42),
                                      ),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Icon(brand.icon, size: 19, color: railAccent),
                                    ),
                                  ),
                                  if (!compactRail) ...[
                                    const SizedBox(width: 11),
                                    Expanded(child: name),
                                  ],
                                ],
                              ),
                            ),
                            Divider(color: railText.withValues(alpha: .18), height: 1),
                            const SizedBox(height: 17),
                            Expanded(
                              child: ListView(
                                padding: EdgeInsets.zero,
                                children: [
                                  for (var index = 0; index < settings; index++)
                                    _WorkspaceLink(
                                      destination: destinations[index],
                                      active: tab == index,
                                      color: railText,
                                      highlight: railAccent,
                                      onTap: () => select(index),
                                      iconOnly: compactRail,
                                    ),
                                ],
                              ),
                            ),
                            Divider(color: railText.withValues(alpha: .18), height: 1),
                            const SizedBox(height: 9),
                            _WorkspaceLink(
                              destination: destinations[settings],
                              active: tab == settings,
                              color: railText,
                              highlight: railAccent,
                              onTap: () => select(settings),
                              iconOnly: compactRail,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  key: const ValueKey('workspace-pages'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hasRail)
                        _WorkspaceHeader(
                          workspace: data.setting('name', brand.workspace),
                          section: destinations[tab].label,
                          sectionIcon: destinations[tab].icon,
                        ),
                      Expanded(
                        key: const ValueKey('workspace-page-stack'),
                        child: pages,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pagePanel(int index, int settings, bool wide) {
    final active = tab == index;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final outgoing = !reduced && _outgoingTab == index;
    final sliding = !reduced && _outgoingTab != null && (active || outgoing);
    final position = sliding
        ? _slideProgress.drive(
            Tween<Offset>(
              begin: outgoing ? Offset.zero : Offset(_direction, 0),
              end: outgoing ? Offset(-_direction, 0) : Offset.zero,
            ),
          )
        : const AlwaysStoppedAnimation<Offset>(Offset.zero);

    return Offstage(
      key: ValueKey(index),
      offstage: !active && !outgoing,
      child: TickerMode(
        enabled: active,
        child: ExcludeFocus(
          excluding: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: IgnorePointer(
              ignoring: !active,
              child: SlideTransition(
                textDirection: Directionality.of(context),
                position: position,
                child: RepaintBoundary(
                  child: Builder(
                    builder: (context) => _page(context, index, settings, wide),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, int index, int settings, bool wide) {
    final data = widget.data;
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(wide ? 42 : 18, wide ? 34 : 16, wide ? 42 : 18, 38),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (index == 0 &&
                  !welcomeHidden &&
                  data.setting('welcomed') != 'yes')
                Padding(
                  padding: const EdgeInsets.only(bottom: 17),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(child: Text('Sample records are included in this local workspace.')),
                          IconButton(
                            tooltip: 'Dismiss sample workspace notice',
                            onPressed: () {
                              setState(() => welcomeHidden = true);
                              perform(context, () => data.set('welcomed', 'yes'));
                            },
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                      const Divider(height: 1),
                    ],
                  ),
                ),
              if (index == settings)
                _Settings(widget.brand, data)
              else
                KeyedSubtree(
                  key: ValueKey(index),
                  child: widget.page(context, index, select),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.workspace,
    required this.section,
    required this.sectionIcon,
  });

  final String workspace, section;
  final IconData sectionIcon;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Flexible(
              child: Text(
                workspace,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted(context)),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 16, color: muted(context)),
            const SizedBox(width: 8),
            Icon(sectionIcon, size: 16, color: accent(context)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                section,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WorkspaceLink extends StatelessWidget {
  const _WorkspaceLink({
    required this.destination,
    required this.active,
    required this.color,
    required this.highlight,
    required this.onTap,
    this.compact = false,
    this.iconOnly = false,
  });

  final Destination destination;
  final bool active, compact, iconOnly;
  final Color color, highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = active ? highlight : color.withValues(alpha: .86);
    final label = Text(
      destination.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: tone,
        fontSize: compact ? 11 : 14,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
      ),
    );
    final icon = Icon(destination.icon, size: 19, color: tone);
    final link = Semantics(
      label: iconOnly ? destination.label : null,
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 145),
          decoration: BoxDecoration(
            color: active ? highlight.withValues(alpha: .1) : Colors.transparent,
            border: compact
                ? Border(top: BorderSide(color: active ? highlight : Colors.transparent, width: 2))
                : Border(left: BorderSide(color: active ? highlight : Colors.transparent, width: 2)),
          ),
          constraints: const BoxConstraints(minHeight: 48),
          padding: iconOnly
              ? const EdgeInsets.symmetric(vertical: 12)
              : compact
                  ? const EdgeInsets.symmetric(horizontal: 2, vertical: 8)
                  : const EdgeInsets.fromLTRB(11, 13, 6, 13),
          child: iconOnly
              ? Center(child: icon)
              : compact
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [icon, const SizedBox(height: 3), label],
                    )
                  : Row(
                      children: [icon, const SizedBox(width: 10), Expanded(child: label)],
                    ),
        ),
      ),
    );
    return iconOnly
        ? Tooltip(
            message: destination.label,
            excludeFromSemantics: true,
            child: link,
          )
        : link;
  }
}

class _Settings extends StatelessWidget {
  const _Settings(this.brand, this.data);
  final Brand brand;
  final LocalData data;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PageTitle('WORKSPACE', 'Settings', 'Manage this workspace and how it looks.'),
      const SizedBox(height: 27),
      const Divider(height: 1),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Workspace name'),
        subtitle: Text(data.setting('name', 'Personal workspace')),
        trailing: const Icon(Icons.edit_outlined),
        onTap: () async {
          final result = await editFields(
            context,
            'Workspace name',
            const [Field('name', 'Display name')],
            {'name': data.setting('name')},
          );
          if (result != null && context.mounted) {
            await perform(
              context,
              () => data.set('name', result['name']!),
              success: 'Workspace name updated.',
            );
          }
        },
      ),
      const Divider(height: 1),
      gap,
      Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
      smallGap,
      Wrap(
        spacing: 8,
        runSpacing: 7,
        children: [
          for (final option in ['Light', 'Dark', 'System'])
            ChoiceChip(
              label: Text(option),
              selected: data.setting('theme', brand.darkFirst ? 'dark' : 'light') ==
                  option.toLowerCase(),
              onSelected: (selected) {
                if (selected) perform(context, () => data.set('theme', option.toLowerCase()));
              },
            ),
        ],
      ),
      gap,
      const Divider(height: 1),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(brand.alertsLabel),
        subtitle: Text(brand.alertsDescription),
        value: data.setting('alerts', 'yes') == 'yes',
        onChanged: (value) => perform(
          context,
          () => data.set('alerts', value ? 'yes' : 'no'),
        ),
      ),
      const Divider(height: 1),
      const ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Local storage'),
        subtitle: Text('Records stay in app storage on this device until you export them.'),
      ),
    ],
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(
    this.eyebrow,
    this.title,
    this.subtitle, {
    super.key,
    this.action,
  });
  final String eyebrow, title, subtitle;
  final Widget? action;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final caption = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(eyebrow),
          smallGap,
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontSize: space.maxWidth >= 940 ? 43 : 35,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(subtitle, style: TextStyle(color: muted(context), fontSize: 15)),
        ],
      );
      if (action == null) return caption;
      if (space.maxWidth < 650 || MediaQuery.textScalerOf(context).scale(14) >= 21) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [caption, gap, action!],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: caption),
          const SizedBox(width: 15),
          action!,
        ],
      );
    },
  );
}

class Kicker extends StatelessWidget {
  const Kicker(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.38,
      color: color ?? accent(context),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.description});
  final String title;
  final Widget? action;
  final String? description;
  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
        ),
        if (description != null) ...[
          const SizedBox(height: 3),
          Text(description!, style: TextStyle(color: muted(context))),
        ],
      ],
    );
    if (action == null) return heading;
    return LayoutBuilder(
      builder: (context, space) {
        if (space.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) >= 21) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, action!],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: heading), const SizedBox(width: 8), action!],
        );
      },
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(21),
    this.color,
    this.radius = 16,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final double radius;
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Theme.of(context).colorScheme.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class ResponsiveColumns extends StatelessWidget {
  const ResponsiveColumns(
    this.first,
    this.second, {
    super.key,
    this.left = 3,
    this.right = 2,
    this.breakpoint = 690,
  });
  final Widget first, second;
  final int left, right;
  final double breakpoint;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) => space.maxWidth < breakpoint ||
            MediaQuery.textScalerOf(context).scale(14) >= 22
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, gap, second],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: left, child: first),
              const SizedBox(width: 18),
              Expanded(flex: right, child: second),
            ],
          ),
  );
}

class Metrics extends StatelessWidget {
  const Metrics(this.metrics, {super.key});
  final List<Metric> metrics;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final count = math.min(
        metrics.length,
        space.maxWidth >= 730
            ? 4
            : space.maxWidth >= 345
            ? 2
            : 1,
      );
      final width = (space.maxWidth - (count - 1) * 12) / count;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final metric in metrics) SizedBox(width: width, child: metric),
        ],
      );
    },
  );
}

class Metric extends StatelessWidget {
  const Metric(this.label, this.value, this.detail, this.icon, {super.key});
  final String label, value, detail;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: accent(context)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: muted(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          child: Align(
            key: ValueKey(value),
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -.7,
              ),
            ),
          ),
        ),
        Text(detail, style: TextStyle(color: muted(context), fontSize: 12)),
      ],
    ),
  );
}

class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final tone = color ?? accent(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: tone),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: tone,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
Future<void> perform(
  BuildContext context,
  Future<void> Function() task, {
  String? success,
}) async {
  try {
    await task();
    if (context.mounted && success != null) message(context, success);
  } on Object catch (error) {
    if (!context.mounted) return;
    if (error is FormatException) {
      message(context, error.message);
    } else if (error is UnsupportedError) {
      message(context, error.message ?? 'Unavailable here.');
    } else {
      message(context, 'The change could not be completed.');
    }
  }
}

Future<void> exportText(
  BuildContext context,
  String name,
  String contents, [
  String type = 'application/json',
]) => perform(context, () async {
  final saved = await download(name, contents, type);
  if (context.mounted) {
    message(
      context,
      saved ? 'Download requested.' : 'Export copied to clipboard.',
    );
  }
});

class Field {
  const Field(
    this.key,
    this.label, {
    this.optional = false,
    this.lines = 1,
    this.number = false,
    this.integer = false,
    this.date = false,
    this.min,
    this.max,
    this.options = const [],
    this.hint,
  });
  final String key, label;
  final bool optional, number, integer, date;
  final int lines;
  final num? min, max;
  final List<String> options;
  final String? hint;
  String? validate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return optional ? null : 'Enter $label.';
    if (number) {
      final parsed = double.tryParse(normalize(text));
      if (parsed == null || !parsed.isFinite) return 'Enter a valid number.';
      if (integer && parsed != parsed.roundToDouble()) return 'Enter a whole number.';
      if (min != null && parsed < min!) return 'Enter at least $min.';
      if (max != null && parsed > max!) return 'Enter no more than $max.';
    }
    if (date) {
      final parsed = DateTime.tryParse(text);
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text) ||
          parsed == null ||
          isoDay(parsed) != text) {
        return 'Use a valid YYYY-MM-DD date.';
      }
    }
    return null;
  }

  String normalize(String value) {
    final text = value.trim();
    return number ? text.replaceAll(',', '.') : text;
  }
}

Future<Record?> editFields(
  BuildContext context,
  String title,
  List<Field> fields, [
  Record initial = const {},
]) {
  return showGeneralDialog<Record>(
    context: context,
    barrierColor: Colors.black54,
    pageBuilder: (context, _, _) => _FieldsDialog(title, fields, initial),
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 190),
    transitionBuilder: (context, animation, _, child) {
      final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: eased,
        child: SlideTransition(
          position: eased.drive(Tween(begin: const Offset(0, .025), end: Offset.zero)),
          child: child,
        ),
      );
    },
  );
}

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog(this.title, this.fields, this.initial);

  final String title;
  final List<Field> fields;
  final Record initial;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  final form = GlobalKey<FormState>();
  late final values = {...widget.initial};
  late final controllers = {
    for (final field in widget.fields)
      if (field.options.isEmpty)
        field.key: TextEditingController(text: widget.initial[field.key]),
  };

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void save() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    Navigator.of(context).pop(values);
  }

  Future<void> pickDate(Field field) async {
    final controller = controllers[field.key]!;
    final initial = DateTime.tryParse(controller.text) ?? DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(math.min(1900, initial.year)),
      lastDate: DateTime(math.max(2100, initial.year), 12, 31),
      helpText: field.label,
    );
    if (selected != null && mounted) controller.text = isoDay(selected);
  }

  Widget input(Field field) {
    final decoration = InputDecoration(
      labelText: field.label,
      hintText: field.hint ?? (field.date ? 'YYYY-MM-DD' : null),
      suffixIcon: field.date
          ? IconButton(
              tooltip: 'Choose ${field.label.toLowerCase()}',
              onPressed: () => pickDate(field),
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
            )
          : null,
    );
    if (field.options.isNotEmpty) {
      return DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: field.options.contains(widget.initial[field.key])
            ? widget.initial[field.key]
            : field.options.first,
        decoration: decoration,
        items: [
          for (final option in field.options)
            DropdownMenuItem(value: option, child: Text(option, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (_) {},
        onSaved: (value) => values[field.key] = value!,
      );
    }
    return TextFormField(
      controller: controllers[field.key],
      maxLines: field.lines,
      decoration: decoration,
      keyboardType: field.number
          ? TextInputType.numberWithOptions(
              decimal: !field.integer,
              signed: field.min == null || field.min! < 0,
            )
          : field.date ? TextInputType.datetime : null,
      validator: field.validate,
      onSaved: (value) => values[field.key] = field.normalize(value ?? ''),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      const insetPadding = EdgeInsets.symmetric(horizontal: 40, vertical: 24);
      const contentPadding = EdgeInsets.fromLTRB(24, 16, 24, 24);
      const spacing = 12.0;
      final available = space.maxWidth - insetPadding.horizontal -
          contentPadding.horizontal - MediaQuery.viewInsetsOf(context).horizontal;
      final width = available.clamp(0.0, 530.0).toDouble();
      final split = width >= 450 &&
          MediaQuery.textScalerOf(context).scale(14) < 20 &&
          widget.fields.length > 3;
      return AlertDialog(
        insetPadding: insetPadding,
        contentPadding: contentPadding,
        scrollable: true,
        title: Text(widget.title),
        content: SizedBox(
          width: width,
          child: Form(
            key: form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final (index, field) in widget.fields.indexed)
                  SizedBox(
                    width: split && index > 0 && field.lines == 1
                        ? (width - spacing) / 2
                        : width,
                    child: input(field),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: save, child: const Text('Save')),
        ],
      );
    },
  );
}

class CollectionView extends StatefulWidget {
  const CollectionView({
    super.key,
    required this.data,
    required this.table,
    required this.singular,
    required this.fields,
    required this.subtitle,
    this.badge,
    this.details,
    this.filter,
    this.icon = Icons.notes_rounded,
    this.initial = const {},
    this.open,
    this.onSave,
    this.canDelete = true,
  });
  final LocalData data;
  final String table, singular;
  final List<Field> fields;
  final String Function(Record) subtitle;
  final String Function(Record)? badge;
  final Widget Function(Record)? details;
  final String? filter;
  final IconData icon;
  final Record initial;
  final void Function(Record)? open;
  final Future<void> Function(Record)? onSave;
  final bool canDelete;
  @override
  State<CollectionView> createState() => _CollectionViewState();
}

class _CollectionViewState extends State<CollectionView> {
  final search = TextEditingController();
  String filter = '';
  bool alphabetical = false;
  int limit = 30;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> edit([Record? item]) async {
    final result = await editFields(
      context,
      item == null ? 'Add ${widget.singular}' : 'Edit ${widget.singular}',
      widget.fields,
      item ?? widget.initial,
    );
    if (result != null && mounted) {
      await perform(
        context,
        () => widget.onSave?.call(result) ?? widget.data.put(widget.table, result),
        success: 'Saved.',
      );
    }
  }

  Future<void> delete(Record item) => deleteRecord(
    context,
    title: s(item, 'title'),
    remove: () => widget.data.remove(widget.table, s(item, 'id')),
  );

  void clear() {
    setState(() {
      search.clear();
      filter = '';
      limit = 30;
    });
  }

  @override
  Widget build(BuildContext context) {
    final records = widget.data.rows(widget.table);
    final field = widget.filter;
    final options = field == null
        ? <String>[]
        : (records.map((item) => s(item, field))
            .where((value) => value.isNotEmpty).toSet().toList()..sort());
    final active = options.contains(filter) ? filter : '';
    final query = search.text.trim().toLowerCase();
    final shown = records.reversed.where(
      (item) =>
          (active.isEmpty || item[field] == active) &&
          item.entries.any(
            (entry) => entry.key != 'id' && entry.value.toLowerCase().contains(query),
          ),
    ).toList();
    if (alphabetical) {
      shown.sort(
        (a, b) => s(a, 'title').toLowerCase().compareTo(s(b, 'title').toLowerCase()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 224,
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() => limit = 30),
                decoration: InputDecoration(
                  labelText: 'Search records',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(() {
                            search.clear();
                            limit = 30;
                          }),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                ),
              ),
            ),
            if (options.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: 'Filter records',
                initialValue: active,
                onSelected: (value) => setState(() {
                  filter = value;
                  limit = 30;
                }),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: '', child: Text('All records')),
                  for (final option in options)
                    PopupMenuItem(value: option, child: Text(option)),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Tag(
                    active.isEmpty ? 'All records' : active,
                    icon: Icons.filter_list_rounded,
                  ),
                ),
              ),
            IconButton(
              tooltip: alphabetical ? 'Sort by recent' : 'Sort alphabetically',
              onPressed: () => setState(() {
                alphabetical = !alphabetical;
                limit = 30;
              }),
              icon: Icon(alphabetical ? Icons.history : Icons.sort_by_alpha),
            ),
            FilledButton.icon(
              onPressed: () => edit(),
              icon: const Icon(Icons.add, size: 18),
              label: Text('Add ${widget.singular}'),
            ),
          ],
        ),
        gap,
        if (shown.isEmpty)
          EmptyNotice(
            records.isEmpty ? 'No records yet' : 'No matching records',
            records.isEmpty
                ? 'Add a ${widget.singular} to get started.'
                : 'Try a different search or clear the filters.',
            action: records.isEmpty
                ? null
                : TextButton(onPressed: clear, child: const Text('Clear filters')),
          )
        else ...[
          for (final item in shown.take(limit)) ...[
            const Divider(height: 1),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 5),
              minLeadingWidth: 22,
              leading: Icon(widget.icon, color: accent(context), size: 20),
              title: Text(
                s(item, 'title'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.subtitle(item)),
                  if (widget.badge != null) ...[
                    const SizedBox(height: 5),
                    Tag(widget.badge!(item)),
                  ],
                  if (widget.details != null) ...[
                    smallGap,
                    widget.details!(item),
                  ],
                ],
              ),
              onTap: () => widget.open == null ? edit(item) : widget.open!(item),
              trailing: PopupMenuButton<String>(
                tooltip: 'Actions for ${s(item, 'title')}',
                onSelected: (value) => value == 'edit' ? edit(item) : delete(item),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (widget.canDelete)
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          ],
          const Divider(height: 1),
          if (shown.length > limit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => limit += 30),
                child: Text('Show more (${shown.length - limit})'),
              ),
            ),
        ],
      ],
    );
  }
}

class EmptyNotice extends StatelessWidget {
  const EmptyNotice(this.title, this.body, {super.key, this.action});

  final String title, body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Divider(height: 1),
      const SizedBox(height: 17),
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(body, style: TextStyle(color: muted(context))),
      if (action != null) ...[smallGap, action!],
      const SizedBox(height: 12),
    ],
  );
}

Future<void> deleteRecord(
  BuildContext context, {
  required String title,
  required Future<void> Function() remove,
}) async {
  final allowed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete $title?'),
      content: const Text('This removes the record from this workspace.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (allowed == true && context.mounted) {
    await perform(context, remove, success: 'Record deleted.');
  }
}

class Trend extends StatefulWidget {
  const Trend(
    this.values, {
    super.key,
    required this.color,
    required this.label,
    this.suffix = '',
    this.height = 140,
    this.pointLabels = const [],
    this.axisLabels = const [],
    this.formatValue,
    this.mutedColor,
    this.bars = false,
  });

  final List<double> values;
  final Color color;
  final Color? mutedColor;
  final String label, suffix;
  final double height;
  final List<String> pointLabels, axisLabels;
  final String Function(double)? formatValue;
  final bool bars;

  @override
  State<Trend> createState() => _TrendState();
}

class _TrendState extends State<Trend> {
  final focus = FocusNode(debugLabel: 'Chart');
  int? selected, hover;
  bool focused = false;

  int get last => widget.values.length - 1;
  int get index => (hover ?? selected ?? last).clamp(0, last).toInt();

  @override
  void didUpdateWidget(covariant Trend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.pointLabels, widget.pointLabels)) {
      selected = null;
      hover = null;
    }
  }

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  void step(int target, {bool haptic = false}) {
    final next = target.clamp(0, last).toInt();
    if (haptic && next != (selected ?? last)) HapticFeedback.selectionClick();
    setState(() {
      selected = next;
      hover = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final values = widget.values;
    if (values.isEmpty) return const Text('No observations available.');
    final reduced = MediaQuery.disableAnimationsOf(context);
    String readingAt(int position) =>
        widget.formatValue?.call(values[position]) ??
        '${values[position].toStringAsFixed(1)}${widget.suffix}';
    String pointAt(int position) => widget.pointLabels.length == values.length
        ? widget.pointLabels[position]
        : 'Observation ${position + 1}';
    String valueAt(int position) => '${pointAt(position)}, ${readingAt(position)}';
    final reading = readingAt(index);
    final point = pointAt(index);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => step(index - 1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () => step(index + 1),
            const SingleActivator(LogicalKeyboardKey.home): () => step(0),
            const SingleActivator(LogicalKeyboardKey.end): () => step(last),
          },
          child: Focus(
            focusNode: focus,
            onFocusChange: (value) => setState(() => focused = value),
            child: Semantics(
              label: widget.label,
              value: '$point, $reading',
              increasedValue: index < last ? valueAt(index + 1) : null,
              decreasedValue: index > 0 ? valueAt(index - 1) : null,
              hint: 'Use left and right arrows to move between observations.',
              onIncrease: index < last ? () => step(index + 1) : null,
              onDecrease: index > 0 ? () => step(index - 1) : null,
              child: SizedBox(
                height: widget.height,
                child: LayoutBuilder(
                  builder: (context, space) {
                    int hit(double x) {
                      if (last == 0) return 0;
                      final edge = widget.bars ? space.maxWidth / values.length / 2 : 8.0;
                      final span = math.max(1.0, space.maxWidth - 2 * edge);
                      return ((x - edge) * last / span).round().clamp(0, last).toInt();
                    }

                    return DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: focused ? widget.color : Colors.transparent,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onHover: (event) {
                          final next = hit(event.localPosition.dx);
                          if (hover != next) setState(() => hover = next);
                        },
                        onExit: (_) {
                          if (hover != null) setState(() => hover = null);
                        },
                        child: GestureDetector(
                          excludeFromSemantics: true,
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (event) {
                            final target = hit(event.localPosition.dx);
                            focus.requestFocus();
                            step(target, haptic: !reduced);
                          },
                          onHorizontalDragUpdate: (event) {
                            final target = hit(event.localPosition.dx);
                            if (target != index) step(target, haptic: !reduced);
                          },
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: reduced ? Duration.zero : const Duration(milliseconds: 390),
                            curve: Curves.easeOutCubic,
                            builder: (context, progress, _) => RepaintBoundary(
                              child: CustomPaint(
                                painter: _Plot(values, widget.color, index, progress, widget.bars),
                                size: Size.infinite,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (widget.axisLabels.length == values.length)
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (position, label) in widget.axisLabels.indexed)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: position == index
                            ? widget.color
                            : widget.mutedColor ?? muted(context),
                        fontSize: 11,
                        fontWeight: position == index ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                '$point · $reading',
                style: TextStyle(color: widget.mutedColor ?? muted(context), fontSize: 13),
              ),
            ),
            if (last > 0) ...[
              IconButton(
                tooltip: 'Previous observation',
                onPressed: index > 0 ? () => step(index - 1) : null,
                color: widget.color,
                disabledColor: widget.color.withValues(alpha: .36),
                icon: const Icon(Icons.chevron_left, size: 20),
              ),
              IconButton(
                tooltip: 'Next observation',
                onPressed: index < last ? () => step(index + 1) : null,
                color: widget.color,
                disabledColor: widget.color.withValues(alpha: .36),
                icon: const Icon(Icons.chevron_right, size: 20),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _Plot extends CustomPainter {
  _Plot(this.values, this.color, this.index, this.progress, this.bars);

  final List<double> values;
  final Color color;
  final int index;
  final double progress;
  final bool bars;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 18 || size.height < 18) return;
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final lower = bars ? math.min(0.0, minValue) : minValue;
    final upper = bars ? math.max(0.0, maxValue) : maxValue;
    final plotHeight = size.height - 16;
    double y(double value) => upper == lower
        ? size.height / 2
        : 8 + plotHeight * (upper - value) / (upper - lower);

    final grid = Paint()..color = color.withValues(alpha: .21);
    for (var i = 0; i <= 3; i++) {
      final line = 8 + plotHeight * i / 3;
      canvas.drawLine(Offset(0, line), Offset(size.width, line), grid);
    }

    if (bars) {
      final slot = size.width / values.length;
      final barWidth = math.min(slot * .49, 42.0);
      final baseline = y(0);
      canvas.drawLine(
        Offset(0, baseline),
        Offset(size.width, baseline),
        Paint()..color = color.withValues(alpha: .62),
      );
      final fill = Paint();
      for (final (i, value) in values.indexed) {
        final x = slot * (i + .5);
        final end = baseline + (y(value) - baseline) * progress;
        fill.color = color.withValues(alpha: i == index ? 1 : .46);
        final top = math.min(baseline, end);
        final bottom = math.max(baseline + (value == 0 ? 2 : 0), end);
        canvas.drawRect(
          Rect.fromLTRB(x - barWidth / 2, top, x + barWidth / 2, bottom),
          fill,
        );
      }
      return;
    }

    final points = [
      for (final (i, value) in values.indexed)
        Offset(
          values.length == 1 ? size.width / 2 : 8 + (size.width - 16) * i / (values.length - 1),
          y(value),
        ),
    ];
    final stroke = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      stroke.lineTo(point.dx, point.dy);
    }
    final active = points[index];
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    canvas.drawLine(Offset(active.dx, 8), Offset(active.dx, size.height - 8), grid);
    canvas.drawPath(
      stroke,
      Paint()
        ..color = color
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final (i, point) in points.indexed) {
      final selected = i == index;
      if (selected || points.length < 36) {
        canvas.drawCircle(point, selected ? 5 : 2.5, Paint()..color = color);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Plot old) =>
      !listEquals(old.values, values) ||
      old.color != color ||
      old.index != index ||
      old.progress != progress ||
      old.bars != bars;
}
