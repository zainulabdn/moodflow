import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/motion.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/floating_nav.dart';
import '../../data/providers.dart';
import '../checkin/checkin_launch.dart';

/// Frame around the four tabs: hosts the floating nav bar, hides it while
/// the user scrolls down and brings it back when they scroll up.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _navVisible = true;
  bool _checkinOpen = false;
  GoRouterDelegate? _delegate;

  static const _insightsTab = 2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delegate = GoRouter.of(context).routerDelegate;
    if (delegate != _delegate) {
      _delegate?.removeListener(_onRouteChanged);
      _delegate = delegate..addListener(_onRouteChanged);
    }
  }

  /// Keeps the "+" turned into an "x" for as long as the check-in screen is
  /// the top route, however it gets opened or closed.
  void _onRouteChanged() {
    final matches = _delegate!.currentConfiguration;
    final open =
        matches.isNotEmpty && matches.last.matchedLocation == '/checkin';
    if (open != _checkinOpen && mounted) {
      setState(() => _checkinOpen = open);
    }
  }

  bool _onScroll(UserScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    final direction = notification.direction;
    if (direction == ScrollDirection.reverse && _navVisible) {
      setState(() => _navVisible = false);
    } else if (direction == ScrollDirection.forward && !_navVisible) {
      setState(() => _navVisible = true);
    }
    return false;
  }

  void _select(int index) {
    final shell = widget.shell;
    // Tapping the current tab again returns it to its first page.
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
    if (index == _insightsTab) _markInsightsSeen();
    if (!_navVisible) setState(() => _navVisible = true);
  }

  void _markInsightsSeen() {
    final count = ref.read(entriesProvider).length;
    if (ref.read(settingsProvider).insightsSeen == count) return;
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(insightsSeen: count));
  }

  @override
  void dispose() {
    _delegate?.removeListener(_onRouteChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.shell.currentIndex;
    final entryCount = ref.watch(entriesProvider.select((e) => e.length));
    final seen = ref.watch(settingsProvider.select((s) => s.insightsSeen));
    // New check-ins since the last look at Insights put a dot on its icon.
    final badge = index != _insightsTab && entryCount > 0 && entryCount != seen;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<UserScrollNotification>(
              onNotification: _onScroll,
              child: widget.shell,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: AnimatedSlide(
                offset: _navVisible ? Offset.zero : const Offset(0, 1.6),
                duration: Motion.standard,
                curve: Motion.curve,
                child:
                    FloatingNav(
                      currentIndex: index,
                      showInsightsBadge: badge,
                      addOpen: _checkinOpen,
                      invite: ref.watch(todayEntryProvider) == null,
                      onSelect: _select,
                      onAdd: (center) => context.push(
                        '/checkin',
                        extra: CheckinLaunch(revealCenter: center),
                      ),
                    ).entrance(
                      context,
                      from: const Offset(0, 40),
                      delay: Motion.micro,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps every tab alive, shows only the current one, and fades it in when
/// it is switched to.
class BranchStack extends StatelessWidget {
  const BranchStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          _Branch(active: i == index, child: children[i]),
      ],
    );
  }
}

class _Branch extends StatefulWidget {
  const _Branch({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_Branch> createState() => _BranchState();
}

class _BranchState extends State<_Branch> with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: Motion.standard,
    value: 1,
  );
  final _visits = ValueNotifier<int>(0);

  static final _slide = Tween(
    begin: const Offset(0, 0.02),
    end: Offset.zero,
  ).chain(CurveTween(curve: Motion.curve));

  @override
  void didUpdateWidget(_Branch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _enter.forward(from: 0);
      _visits.value++;
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !widget.active,
      child: TickerMode(
        enabled: widget.active,
        child: BranchVisits(
          notifier: _visits,
          child: FadeTransition(
            opacity: _enter.drive(CurveTween(curve: Motion.curve)),
            child: SlideTransition(
              position: _enter.drive(_slide),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// How many times the surrounding tab has been switched to. Screens use it
/// as a key to replay their entrance animations on every visit.
class BranchVisits extends InheritedNotifier<ValueNotifier<int>> {
  const BranchVisits({
    super.key,
    required ValueNotifier<int> super.notifier,
    required super.child,
  });

  static int of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<BranchVisits>()
            ?.notifier
            ?.value ??
        0;
  }
}
