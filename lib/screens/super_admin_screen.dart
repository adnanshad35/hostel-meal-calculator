import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/subscription_service.dart';
import '../services/super_admin_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_tiles.dart';
import '../widgets/desktop_scaffold.dart';
import '../widgets/web_layout.dart';
import 'activity_screen.dart';
import 'hostel_activation_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'super_admin_billing.dart';
import 'super_admin_requests.dart';

typedef _AdminData = ({AdminSnapshot data, AdminBilling billing});

/// App-wide administration: every user and hostel, hostel activation
/// (vouchers and payments), and app notices. Only the super admin
/// account can open or load it.
class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({super.key});

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  /// The phone's bottom bar.
  static const _tabs = [
    DesktopDestination(label: 'Home', icon: Icons.dashboard_outlined),
    DesktopDestination(label: 'Hostels', icon: Icons.apartment_outlined),
    DesktopDestination(label: 'Users', icon: Icons.people_outline),
    DesktopDestination(label: 'More', icon: Icons.menu),
  ];

  /// The sidebar on a wide window: the first three tabs, then what the
  /// phone keeps under More.
  static const _destinations = [
    DesktopDestination(label: 'Home', icon: Icons.dashboard_outlined),
    DesktopDestination(label: 'Hostels', icon: Icons.apartment_outlined),
    DesktopDestination(label: 'Users', icon: Icons.people_outline),
    DesktopDestination(label: 'Payments', icon: Icons.payments_outlined),
    DesktopDestination(
      label: 'Vouchers',
      icon: Icons.confirmation_number_outlined,
    ),
    DesktopDestination(
      label: 'Requests',
      icon: Icons.lightbulb_outline_rounded,
    ),
    DesktopDestination(label: 'App Notices', icon: Icons.campaign_outlined),
    DesktopDestination(label: 'App Controls', icon: Icons.tune),
    DesktopDestination(label: 'Profile', icon: Icons.account_circle_outlined),
  ];

  static const _hostels = 1;
  static const _payments = 3;
  static const _vouchers = 4;
  static const _requests = 5;
  static const _notices = 6;
  static const _profile = 8;

  /// A notifier, so the screens inside the desktop layout's own
  /// navigator also see a refresh.
  late final ValueNotifier<Future<_AdminData>> _snapshot;

  /// Set from Home, to open the hostel list already filtered.
  final _filter = ValueNotifier(HostelFilter.all);

  bool _isDesktop = false;
  int _section = 0;
  int _tabIndex = 0;

  /// Increased to rebuild a section from its first screen when its
  /// sidebar item is chosen again.
  int _visit = 0;

  @override
  void initState() {
    super.initState();
    _snapshot = ValueNotifier(_load());
  }

  @override
  void dispose() {
    _snapshot.dispose();
    _filter.dispose();
    super.dispose();
  }

  static Future<_AdminData> _load() async {
    return (
      data: await SuperAdminService.load(),
      billing: await AdminBilling.load(),
    );
  }

  Future<void> _refresh() async {
    final next = _load();
    _snapshot.value = next;

    try {
      await next;
    } catch (_) {
      // Shown by the FutureBuilder.
    }
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  void _openHostels(HostelFilter filter) {
    _filter.value = filter;
    if (_isDesktop) {
      _select(_hostels);
    } else {
      setState(() => _tabIndex = _hostels);
    }
  }

  /// One of the pages under More: in the sidebar on a wide window, and
  /// pushed over the tabs on a phone.
  void _openPage(int index) {
    if (_isDesktop) {
      _select(index);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => switch (index) {
          _notices => const NotificationsScreen(groupId: null),
          _ => Scaffold(
            appBar: AppBar(
              title: Text(_destinations[index].label),
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: 8),
              ],
            ),
            body: _whenLoaded((loaded) => _content(index, loaded)),
          ),
        },
      ),
    );
  }

  void _select(int index) {
    setState(() {
      _section = index;
      _visit++;
    });
  }

  Widget _content(int index, _AdminData loaded) {
    final data = loaded.data;
    final billing = loaded.billing;

    return switch (index) {
      0 => _HomeTab(
        data: data,
        billing: billing,
        onRefresh: _refresh,
        onOpenPayments: () => _openPage(_payments),
        onOpenHostels: _openHostels,
      ),
      _hostels => _HostelsTab(
        data: data,
        billing: billing,
        filter: _filter,
        onRefresh: _refresh,
      ),
      2 => _UsersTab(data: data, onRefresh: _refresh),
      _payments => AdminPaymentsTab(billing: billing, onRefresh: _refresh),
      _vouchers => AdminVouchersTab(billing: billing, onRefresh: _refresh),
      // Loads its own list, so it is fresh each time it is opened.
      _requests => const AdminRequestsTab(),
      _ => _ControlsList(config: billing.appConfig, onRefresh: _refresh),
    };
  }

  /// Shows [builder]'s widget once the admin data has loaded, and a
  /// spinner or an error until then.
  Widget _whenLoaded(Widget Function(_AdminData loaded) builder) {
    return ValueListenableBuilder<Future<_AdminData>>(
      valueListenable: _snapshot,
      builder: (context, future, _) {
        return FutureBuilder<_AdminData>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }

            final loaded = snapshot.data;

            if (snapshot.hasError || loaded == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Unable to load the admin data. Check your '
                        'connection and that this is the super admin '
                        'account.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return builder(loaded);
          },
        );
      },
    );
  }

  Widget _desktopPage(int index) {
    if (index == _notices) return const NotificationsScreen(groupId: null);
    if (index == _profile) return const ProfileScreen();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(_destinations[index].label),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _whenLoaded((loaded) => _content(index, loaded)),
    );
  }

  @override
  Widget build(BuildContext context) {
    _isDesktop = WebLayout.isDesktopOf(context);

    if (_isDesktop) {
      final section = _section;

      return DesktopScaffold(
        title: 'Super Admin',
        subtitle: SuperAdminService.email,
        destinations: _destinations,
        selectedIndex: section,
        onSelect: (index) {
          if (index == _hostels) _filter.value = HostelFilter.all;
          _select(index);
        },
        content: Navigator(
          key: ValueKey('$section-$_visit'),
          onGenerateRoute: (settings) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => _desktopPage(section),
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabIndex == 0 ? 'Super Admin' : _tabs[_tabIndex].label),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Profile and Settings',
            onPressed: _openProfile,
            icon: const Icon(Icons.account_circle_outlined, size: 28),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _whenLoaded(
        (loaded) => IndexedStack(
          index: _tabIndex,
          children: [
            _content(0, loaded),
            _content(_hostels, loaded),
            _content(2, loaded),
            _MoreTab(
              billing: loaded.billing,
              onRefresh: _refresh,
              onOpen: _openPage,
              payments: _payments,
              vouchers: _vouchers,
              requests: _requests,
              notices: _notices,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: [
          for (final tab in _tabs)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    );
  }
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Unknown date';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

// ─────────────────────────────────────────────────────────────
// Home: the figures, and only what needs the super admin
// ─────────────────────────────────────────────────────────────
class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.data,
    required this.billing,
    required this.onRefresh,
    required this.onOpenPayments,
    required this.onOpenHostels,
  });

  final AdminSnapshot data;
  final AdminBilling billing;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenPayments;
  final ValueChanged<HostelFilter> onOpenHostels;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // Counted over existing hostels, so a deleted hostel's leftover
    // period is not included.
    int count(HostelFilter filter) => data.hostels
        .where(
          (hostel) => filter.matches(billing.subscriptionOf(hostel.id), now),
        )
        .length;
    final waiting = billing.pendingPayments;
    final soon = count(HostelFilter.endingSoon);
    final readOnly = count(HostelFilter.readOnly);
    final maintenance = billing.appConfig.maintenance;

    final attention = [
      if (maintenance)
        const _AttentionRow(
          icon: Icons.build_circle_outlined,
          label: 'Maintenance Mode Is On',
          color: AppTheme.danger,
        ),
      if (waiting > 0)
        _AttentionRow(
          icon: Icons.payments_outlined,
          label: 'Payments Waiting',
          count: waiting,
          color: AppTheme.danger,
          onTap: onOpenPayments,
        ),
      if (soon > 0)
        _AttentionRow(
          icon: Icons.hourglass_bottom,
          label: 'Hostels Ending in ${HostelFilter.soonDays} Days',
          count: soon,
          color: AppTheme.accentDeep,
          onTap: () => onOpenHostels(HostelFilter.endingSoon),
        ),
      if (readOnly > 0)
        _AttentionRow(
          icon: Icons.lock_outline,
          label: 'Read-Only Hostels',
          count: readOnly,
          color: AppTheme.textSecondary,
          onTap: () => onOpenHostels(HostelFilter.readOnly),
        ),
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              boxShadow: AppTheme.heroShadow,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ACTIVE HOSTELS',
                  style: TextStyle(
                    color: AppTheme.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${count(HostelFilter.active)} of ${data.hostels.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _HeroCount(label: 'Users', value: data.users.length),
                    _HeroCount(label: 'In Hostels', value: data.usersInHostels),
                    _HeroCount(
                      label: 'New This Week',
                      value: data.newUsers(now),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (attention.isEmpty)
            const TileGroup(
              children: [
                _AttentionRow(
                  icon: Icons.check_circle_outline,
                  label: 'Nothing Needs You',
                  color: AppTheme.success,
                ),
              ],
            )
          else
            TileGroup(title: 'Needs Attention', children: attention),
        ],
      ),
    );
  }
}

class _HeroCount extends StatelessWidget {
  const _HeroCount({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.label,
    required this.color,
    this.count,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final int? count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: TileTitle(label),
      trailing: onTap == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${count ?? ''}',
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// More: money, then the app's own controls
// ─────────────────────────────────────────────────────────────
class _MoreTab extends StatelessWidget {
  const _MoreTab({
    required this.billing,
    required this.onRefresh,
    required this.onOpen,
    required this.payments,
    required this.vouchers,
    required this.requests,
    required this.notices,
  });

  final AdminBilling billing;
  final Future<void> Function() onRefresh;
  final ValueChanged<int> onOpen;
  final int payments;
  final int vouchers;
  final int requests;
  final int notices;

  @override
  Widget build(BuildContext context) {
    final waiting = billing.pendingPayments;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        TileGroup(
          title: 'Money',
          children: [
            GroupTile(
              icon: Icons.payments_outlined,
              title: 'Payments',
              onTap: () => onOpen(payments),
              trailing: waiting == 0
                  ? null
                  : Text(
                      '$waiting Waiting',
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
            GroupTile(
              icon: Icons.confirmation_number_outlined,
              title: 'Vouchers',
              onTap: () => onOpen(vouchers),
            ),
          ],
        ),
        const SizedBox(height: 22),
        TileGroup(
          title: 'Messages',
          children: [
            GroupTile(
              icon: Icons.campaign_outlined,
              title: 'App Notices',
              onTap: () => onOpen(notices),
            ),
            GroupTile(
              icon: Icons.lightbulb_outline_rounded,
              title: 'Requests',
              onTap: () => onOpen(requests),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _Heading('App Controls'),
        const AdminUpdateCard(),
        const SizedBox(height: 10),
        AdminMaintenanceCard(config: billing.appConfig, onRefresh: onRefresh),
      ],
    );
  }
}

/// App Update and Maintenance Mode, as a page of the wide layout.
class _ControlsList extends StatelessWidget {
  const _ControlsList({required this.config, required this.onRefresh});

  final AppConfig config;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const AdminUpdateCard(),
        const SizedBox(height: 10),
        AdminMaintenanceCard(config: config, onRefresh: onRefresh),
      ],
    );
  }
}

/// A short title over a group of cards.
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Search field shared by the Users and Hostels tabs
// ─────────────────────────────────────────────────────────────
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear Search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: const Icon(Icons.close),
              ),
      ),
      onChanged: onChanged,
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Users
// ─────────────────────────────────────────────────────────────
class _UsersTab extends StatefulWidget {
  const _UsersTab({required this.data, required this.onRefresh});

  final AdminSnapshot data;
  final Future<void> Function() onRefresh;

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab>
    with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();
  bool _oldestFirst = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final users = widget.data.searchUsers(
      _searchController.text,
      oldestFirst: _oldestFirst,
    );

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        // Search, the count and sort row, then the users.
        itemCount: users.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SearchField(
              controller: _searchController,
              hint: 'Search name, email, phone or hostel',
              onChanged: (_) => setState(() {}),
            );
          }

          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 0, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      users.length == 1 ? '1 user' : '${users.length} users',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: AppTheme.textSecondary),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _oldestFirst = !_oldestFirst);
                    },
                    icon: Icon(
                      _oldestFirst ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 18,
                    ),
                    label: Text(_oldestFirst ? 'Oldest first' : 'Newest first'),
                  ),
                ],
              ),
            );
          }

          final user = users[index - 2];

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _UserRow(
              key: ValueKey(user.id),
              data: widget.data,
              user: user,
            ),
          );
        },
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({super.key, required this.data, required this.user});

  final AdminSnapshot data;
  final AdminUser user;

  void _showDetails(BuildContext context) {
    final hostel = data.hostelOf(user);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                _DetailRow(
                  icon: Icons.mail_outline,
                  label: 'Email',
                  value: user.email,
                  canCopy: true,
                ),
                _DetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: user.phone,
                  canCopy: true,
                ),
                _DetailRow(
                  icon: Icons.apartment_outlined,
                  label: 'Hostel',
                  value:
                      hostel?.name ??
                      (user.groupId == null ? '' : 'Unknown hostel'),
                  emptyText: 'Not in a hostel',
                ),
                _DetailRow(
                  icon: Icons.badge_outlined,
                  label: 'Position',
                  value: user.groupId == null
                      ? ''
                      : user.isHostelAdmin
                      ? 'Hostel administrator'
                      : 'Member',
                  emptyText: 'None',
                ),
                _DetailRow(
                  icon: Icons.event_outlined,
                  label: 'Joined',
                  value: _formatDate(user.createdAt),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hostel = data.hostelOf(user);
    final contact = user.email.isNotEmpty ? user.email : user.phone;
    final place =
        hostel?.name ??
        (user.groupId == null ? 'Not in a hostel' : 'Unknown hostel');

    // The super admin's own account stands out from everyone else's.
    final isSuperAdmin = user.email.toLowerCase() == SuperAdminService.email;
    final name = user.name.trim();

    return _ListCard(
      onTap: () => _showDetails(context),
      borderColor: isSuperAdmin ? AppTheme.accent : null,
      leading: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSuperAdmin
              ? AppTheme.accent.withValues(alpha: 0.18)
              : AppTheme.surfaceSoft,
          shape: BoxShape.circle,
        ),
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: TextStyle(
            color: isSuperAdmin ? AppTheme.accentDeep : AppTheme.primary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: user.name,
      chip: isSuperAdmin
          ? const _Chip(text: 'Super Admin', color: AppTheme.accentDeep)
          : user.isHostelAdmin
          ? const _Chip(text: 'Admin')
          : null,
      lines: [
        (contact.isEmpty ? 'No email' : contact, AppTheme.textSecondary),
        (place, hostel == null ? AppTheme.textSecondary : AppTheme.primary),
      ],
    );
  }
}

/// One line of the Users or Hostels list.
class _ListCard extends StatelessWidget {
  const _ListCard({
    super.key,
    required this.leading,
    required this.title,
    required this.lines,
    required this.onTap,
    this.chip,
    this.borderColor,
  });

  final Widget leading;
  final String title;
  final List<(String, Color)> lines;
  final VoidCallback onTap;
  final Widget? chip;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: borderColor ?? AppTheme.primary.withValues(alpha: 0.16),
          width: 1.2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    for (final (text, color) in lines)
                      Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (chip != null) ...[const SizedBox(width: 8), chip!],
              const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Hostels
// ─────────────────────────────────────────────────────────────
class _HostelsTab extends StatefulWidget {
  const _HostelsTab({
    required this.data,
    required this.billing,
    required this.filter,
    required this.onRefresh,
  });

  final AdminSnapshot data;
  final AdminBilling billing;
  final ValueNotifier<HostelFilter> filter;
  final Future<void> Function() onRefresh;

  @override
  State<_HostelsTab> createState() => _HostelsTabState();
}

class _HostelsTabState extends State<_HostelsTab>
    with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addDays(AdminHostel hostel) async {
    final days = await askForDays(
      context,
      title: 'Add Days',
      message:
          'Activate or extend ${hostel.name} without a voucher '
          'or payment.',
    );

    if (days == null || !mounted) return;

    await runAdminAction(
      context,
      action: () =>
          SubscriptionService.grantDays(groupId: hostel.id, days: days),
      successMessage: '$days days were added to ${hostel.name}.',
      onDone: widget.onRefresh,
    );
  }

  Future<void> _setDaysLeft(AdminHostel hostel) async {
    final current = widget.billing
        .subscriptionOf(hostel.id)
        .daysLeft(DateTime.now());

    final days = await askForDays(
      context,
      title: 'Set Days Left',
      message:
          '${hostel.name} has $current days left. Enter the new '
          'number, counted from today. Use 0 to end its period now.',
      initialDays: current,
      label: 'Days Left',
      confirmLabel: 'Save',
      allowZero: true,
    );

    if (days == null || !mounted) return;

    await runAdminAction(
      context,
      action: () =>
          SubscriptionService.setDaysLeft(groupId: hostel.id, days: days),
      successMessage: days == 0
          ? 'The period of ${hostel.name} has ended.'
          : '${hostel.name} now has $days days left.',
      onDone: widget.onRefresh,
    );
  }

  Future<void> _deleteHostel(AdminHostel hostel) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteHostelDialog(
        hostel: hostel,
        userCount: widget.data.membersOf(hostel).length,
      ),
    );

    if (confirmed != true || !mounted) return;

    await runAdminAction(
      context,
      action: () => SuperAdminService.deleteHostel(hostel),
      successMessage: '${hostel.name} was deleted.',
      onDone: widget.onRefresh,
    );
  }

  Future<void> _setControl(
    AdminHostel hostel, {
    bool? allowEditing,
    bool? allowAccess,
  }) {
    final String message;

    if (allowAccess != null) {
      message = allowAccess
          ? '${hostel.name} is open to its members again.'
          : '${hostel.name} is suspended.';
    } else {
      message = allowEditing == true
          ? 'Editing is allowed again in ${hostel.name}.'
          : '${hostel.name} is now read-only.';
    }

    return runAdminAction(
      context,
      action: () => SubscriptionService.setHostelControls(
        hostel.id,
        editingDisabled: allowEditing == null ? null : !allowEditing,
        accessDisabled: allowAccess == null ? null : !allowAccess,
      ),
      successMessage: message,
      onDone: widget.onRefresh,
    );
  }

  /// One line describing a hostel's state, and its colour.
  static (String, Color) _statusOf(HostelSubscription subscription) {
    final now = DateTime.now();
    final daysLeft = subscription.daysLeft(now);

    if (subscription.accessDisabled) {
      return ('Suspended', AppTheme.danger);
    }
    if (subscription.editingDisabled) {
      return ('Read-only · editing off', AppTheme.warning);
    }
    if (subscription.isActive(now)) {
      return (
        'Active · ${daysLeft == 1 ? '1 day' : '$daysLeft days'} left',
        AppTheme.success,
      );
    }
    return ('Read-only · not active', AppTheme.warning);
  }

  void _showDetails(AdminHostel hostel) {
    final members = widget.data.membersOf(hostel);
    final subscription = widget.billing.subscriptionOf(hostel.id);
    final (status, statusColor) = _statusOf(subscription);
    final until = subscription.activeUntil;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;

        void close() => Navigator.of(sheetContext).pop();

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Text(
                  hostel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  until == null || !subscription.isActive(DateTime.now())
                      ? status
                      : '$status · until ${formatSubscriptionDate(until)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          close();
                          _setDaysLeft(hostel);
                        },
                        child: const Text('Set Days'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          close();
                          _addDays(hostel);
                        },
                        child: const Text('Add Days'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _SwitchLine(
                  label: 'Allow Editing',
                  value: !subscription.editingDisabled,
                  onChanged: (allow) {
                    close();
                    _setControl(hostel, allowEditing: allow);
                  },
                ),
                _SwitchLine(
                  label: 'Allow Access',
                  value: !subscription.accessDisabled,
                  onChanged: (allow) {
                    close();
                    _setControl(hostel, allowAccess: allow);
                  },
                ),
                const Divider(height: 16),
                _InfoLine(
                  label: 'Hostel Code',
                  value: hostel.inviteCode,
                  canCopy: true,
                ),
                _InfoLine(
                  label: 'Created',
                  value: _formatDate(hostel.createdAt),
                ),
                _InfoLine(label: 'App Users', value: '${members.length}'),
                const Divider(height: 16),
                for (final member in members)
                  _MemberLine(
                    name: member.name,
                    email: member.email,
                    isAdmin: hostel.adminIds.contains(member.id),
                  ),
                if (members.isEmpty) const Text('No app users in this hostel.'),
                const Divider(height: 24),
                // Its history, for settling a dispute.
                OutlinedButton.icon(
                  onPressed: () {
                    close();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ActivityScreen(groupId: hostel.id),
                      ),
                    );
                  },
                  icon: const Icon(Icons.verified_user_outlined),
                  label: const Text('Accountability'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.danger,
                    side: const BorderSide(color: AppTheme.danger),
                  ),
                  onPressed: () {
                    close();
                    _deleteHostel(hostel);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete Hostel'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return ValueListenableBuilder<HostelFilter>(
      valueListenable: widget.filter,
      builder: (context, filter, _) => _list(context, filter),
    );
  }

  Widget _list(BuildContext context, HostelFilter filter) {
    final now = DateTime.now();
    HostelSubscription subscriptionOf(AdminHostel hostel) =>
        widget.billing.subscriptionOf(hostel.id);
    final found = widget.data.searchHostels(_searchController.text);
    final hostels = found
        .where((hostel) => filter.matches(subscriptionOf(hostel), now))
        .toList();
    // The ones ending first come first.
    if (filter == HostelFilter.endingSoon) {
      hostels.sort(
        (a, b) =>
            subscriptionOf(a)
                .daysLeft(now)
                .compareTo(subscriptionOf(b).daysLeft(now)),
      );
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: hostels.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SearchField(
              controller: _searchController,
              hint: 'Search hostel name',
              onChanged: (_) => setState(() {}),
            );
          }

          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in HostelFilter.values)
                    ChoiceChip(
                      label: Text(
                        '${option.label} '
                        '${found.where((h) => option.matches(subscriptionOf(h), now)).length}',
                      ),
                      selected: option == filter,
                      onSelected: (_) => widget.filter.value = option,
                    ),
                ],
              ),
            );
          }

          final hostel = hostels[index - 2];
          final subscription = subscriptionOf(hostel);
          final memberCount = hostel.memberIds.length;
          final (status, statusColor) = _statusOf(subscription);
          final daysLeft = subscription.daysLeft(now);
          final isSoon = HostelFilter.endingSoon.matches(subscription, now);
          final color = isSoon ? AppTheme.accentDeep : statusColor;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ListCard(
              key: ValueKey(hostel.id),
              onTap: () => _showDetails(hostel),
              borderColor: isSoon ? AppTheme.accent : null,
              // Days left, or a lock when nothing can be changed.
              leading: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: subscription.canEdit(now)
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${daysLeft}d',
                            style: TextStyle(
                              color: color,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      )
                    : Icon(Icons.lock_outline, color: color, size: 21),
              ),
              title: hostel.name,
              lines: [
                (status, color),
                (
                  memberCount == 1 ? '1 user' : '$memberCount users',
                  AppTheme.textSecondary,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Confirms deleting a hostel. The hostel's name has to be typed, so
/// it cannot be deleted by a stray tap.
class _DeleteHostelDialog extends StatefulWidget {
  const _DeleteHostelDialog({required this.hostel, required this.userCount});

  final AdminHostel hostel;
  final int userCount;

  @override
  State<_DeleteHostelDialog> createState() => _DeleteHostelDialogState();
}

class _DeleteHostelDialogState extends State<_DeleteHostelDialog> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _nameMatches {
    return _nameController.text.trim().toLowerCase() ==
        widget.hostel.name.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final users = widget.userCount;

    return AlertDialog(
      title: const Text('Delete Hostel?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This deletes ${widget.hostel.name} and all of its meals, '
              'expenses, monthly settings and members. It cannot be '
              'undone.',
            ),
            const SizedBox(height: 10),
            Text(
              users == 0
                  ? 'No app users are in this hostel.'
                  : users == 1
                  ? 'Its 1 user keeps their account and will no longer '
                        'be in a hostel.'
                  : 'Its $users users keep their accounts and will no '
                        'longer be in a hostel.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Type the hostel name to confirm',
                hintText: widget.hostel.name,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
          onPressed: _nameMatches
              ? () => Navigator.of(context).pop(true)
              : null,
          child: const Text('Delete'),
        ),
      ],
    );
  }
}

/// A label with a switch, on one line.
class _SwitchLine extends StatelessWidget {
  const _SwitchLine({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

/// A label and its value, on one line.
class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.canCopy = false,
  });

  final String label;
  final String value;
  final bool canCopy;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await Clipboard.setData(ClipboardData(text: value));
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('$label copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value.isNotEmpty;

    return SizedBox(
      height: 36,
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              hasValue ? value : '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (canCopy && hasValue)
            IconButton(
              tooltip: 'Copy $label',
              visualDensity: VisualDensity.compact,
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_outlined, size: 18),
            ),
        ],
      ),
    );
  }
}

/// One member of a hostel: name, email, and an admin tag, on one line.
class _MemberLine extends StatelessWidget {
  const _MemberLine({
    required this.name,
    required this.email,
    required this.isAdmin,
  });

  final String name;
  final String email;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(width: 8),
            const _Chip(text: 'Admin'),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Small shared pieces
// ─────────────────────────────────────────────────────────────
class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.color = AppTheme.primary});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.emptyText = 'Not provided',
    this.canCopy = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String emptyText;
  final bool canCopy;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await Clipboard.setData(ClipboardData(text: value));
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('$label copied.')));
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                Text(
                  hasValue ? value : emptyText,
                  style: TextStyle(
                    color: hasValue
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (canCopy && hasValue)
            IconButton(
              tooltip: 'Copy $label',
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_outlined, size: 20),
            ),
        ],
      ),
    );
  }
}
