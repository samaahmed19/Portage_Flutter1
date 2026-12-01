import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_storage/get_storage.dart';

import '../../features/about/dev_team_page.dart';
import '../../features/search/search_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/activity_log/activity_log_page.dart';
import '../../features/catalog/presentation/catalog_page.dart';
import '../../features/children/presentation/children_page.dart';
import '../../features/cycles/presentation/dashboard_page.dart';
import '../../features/platform/presentation/platform_overview_page.dart';
import '../../features/home/child_home_page.dart';
import '../../features/platform/presentation/accounts_page.dart';
import '../../features/platform/presentation/centers_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/staff/presentation/staff_page.dart';
import '../di/locator.dart';
import '../session/me.dart';
import '../session/session_cubit.dart';
import '../utils/l10n_ext.dart';
import '../widgets/avatar.dart';
import '../widgets/brand.dart';
import '../widgets/preferences_buttons.dart';
import '../widgets/states.dart';

class _Dest {
  const _Dest(this.key, this.icon, this.label, this.page);

  final String key;
  final IconData icon;
  final String label;
  final Widget page;
}

/// The signed-in frame: a side rail on wide screens, bottom tabs on phones.
/// Sections depend on the role; the selected section is remembered on the device,
/// so a browser refresh returns to the same place.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _box = sl<GetStorage>();
  String? _selected;

  List<_Dest> _destinations(BuildContext context, Me me) {
    final l = context.l;
    final profile = _Dest('profile', Icons.account_circle_outlined, l.navProfile, const ProfilePage());
    final activities = _Dest('activities', Icons.extension_outlined, l.navActivities, const CatalogPage());
    final dashboard = _Dest('dashboard', Icons.space_dashboard_outlined, l.navDashboard, const DashboardPage());
    if (me.isPlatform) {
      // Phase 8: the owner runs the platform; children's records stay with the centers.
      return [
        _Dest('dashboard', Icons.space_dashboard_outlined, l.navDashboard, const PlatformOverviewPage()),
        _Dest('centers', Icons.apartment_outlined, l.navCenters, const CentersPage()),
        _Dest('accounts', Icons.manage_accounts_outlined, l.navAccounts, const AccountsPage()),
        activities,
        profile,
      ];
    }
    if (me.isChild) {
      return [_Dest('home', Icons.home_outlined, l.navHome, const ChildHomePage()), profile];
    }
    return [
      dashboard,
      _Dest('children', Icons.child_care_outlined, l.navChildren, const ChildrenPage()),
      if (me.canManageCenter) _Dest('staff', Icons.groups_outlined, l.navStaff, const StaffPage()),
      activities,
      if (!me.isGuest) profile,
    ];
  }

  Future<void> _logout() async {
    final l = context.l;
    final ok = await confirmDialog(context, title: l.signOut, message: l.signOutConfirm, confirm: l.signOut);
    if (ok && mounted) await context.read<SessionCubit>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.select((SessionCubit c) => c.state.me);
    if (me == null) return const Scaffold(body: LoadingView());
    final dests = _destinations(context, me);
    final storageKey = 'shell_tab_${me.role.name}';
    final key = _selected ?? _box.read<String>(storageKey);
    var index = dests.indexWhere((d) => d.key == key);
    if (index < 0) index = 0;

    void select(int i) {
      setState(() => _selected = dests[i].key);
      _box.write(storageKey, dests[i].key);
    }

    final wide = MediaQuery.sizeOf(context).width >= 840;
    final stack = IndexedStack(index: index, children: [for (final d in dests) d.page]);
    final body = me.isGuest ? Column(children: [const GuestBanner(), Expanded(child: stack)]) : stack;
    final title = Row(children: [
      const BrandMark(size: 32),
      const SizedBox(width: 10),
      Flexible(child: Text(me.centerName ?? context.l.appName, overflow: TextOverflow.ellipsis)),
    ]);
    final actions = <Widget>[
      // Phase 6 (from CS Gawda / the ERP): search, the activity log for admins, and the notifications bell.
      // Search finds children and staff of one center; the owner searches accounts on the Accounts page.
      if (!me.isChild && !me.isPlatform)
        IconButton(
          tooltip: context.l.search,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SearchPage())),
          icon: const Icon(Icons.search),
        ),
      // On phones the bar is narrow: the log is on the Profile page there.
      if (wide && (me.isPlatform || me.canManageCenter))
        IconButton(
          tooltip: context.l.activityLog,
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ActivityLogPage())),
          icon: const Icon(Icons.history),
        ),
      const NotificationsBell(),
      // On phones the language and theme switches live in the Profile tab (the bar is too narrow).
      if (wide) ...[const LanguageButton(), const ThemeButton()],
      if (!me.isGuest) Padding(
        padding: const EdgeInsetsDirectional.only(end: 4),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => select(dests.indexWhere((d) => d.key == 'profile')),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: AppAvatar(userId: me.id, name: me.displayName, hasPhoto: me.hasPhoto, version: me.photoVersion, radius: 18),
          ),
        ),
      ),
      if (me.isGuest)
        TextButton(onPressed: () => context.read<SessionCubit>().logout(), child: Text(context.l.signIn))
      else
        IconButton(tooltip: context.l.signOut, onPressed: _logout, icon: const Icon(Icons.logout)),
      const SizedBox(width: 4),
    ];

    if (wide) {
      return Scaffold(
        appBar: AppBar(title: title, actions: actions),
        body: Row(children: [
          NavigationRail(
            selectedIndex: index,
            onDestinationSelected: select,
            labelType: NavigationRailLabelType.all,
            trailing: const Padding(padding: EdgeInsets.only(top: 16), child: PoweredBy(compact: true)),
            destinations: [for (final d in dests) NavigationRailDestination(icon: Icon(d.icon), label: Text(d.label))],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(title: title, actions: actions),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        // Six sections do not fit six labels at 360 px: only the selected one keeps its label.
        labelBehavior: dests.length > 5 ? NavigationDestinationLabelBehavior.onlyShowSelected : NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: select,
        destinations: [for (final d in dests) NavigationDestination(icon: Icon(d.icon), label: d.label)],
      ),
    );
  }
}

/// Shown on every screen while exploring as a guest: everything is sample data and read-only.
class GuestBanner extends StatelessWidget {
  const GuestBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final s = Theme.of(context).colorScheme;
    return Material(
      color: s.secondaryContainer,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Icon(Icons.visibility_outlined, color: s.onSecondaryContainer),
            const SizedBox(width: 10),
            Expanded(child: Text(l.guestBanner, style: TextStyle(color: s.onSecondaryContainer))),
            const SizedBox(width: 8),
            FilledButton.tonal(onPressed: () => context.read<SessionCubit>().logout(), child: Text(l.signIn)),
          ]),
        ),
      ),
    );
  }
}
