import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/locator.dart';
import '../../core/errors/failure.dart';
import '../../core/session/session_cubit.dart';
import '../../core/utils/l10n_ext.dart';
import '../../core/widgets/avatar.dart';
import '../../core/widgets/states.dart';
import '../children/data/children_repository.dart';
import '../children/presentation/child_details_page.dart';
import '../staff/data/staff_repository.dart';
import '../staff/presentation/staff_details_page.dart';

/// Arabic-insensitive key, the same rules as the server's children search (أ/إ/آ→ا, ة→ه, ى→ي, no tashkeel).
String searchKey(String s) => s
    .replaceAll(RegExp('[ً-ٰٟـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .toLowerCase()
    .trim();

/// Phase 6 (from CS Gawda's "one search box over everything"): children by name, username or phone (searched on
/// the server, scoped to what this account may see), and for center admins the specialists too.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _q = TextEditingController();
  Timer? _debounce;
  List<ChildSummary>? _children;
  List<StaffMember> _staff = const [];
  List<StaffMember>? _allStaff;
  Failure? _failure;
  bool _busy = false;
  int _seq = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {}); // the clear button follows the text
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _run(v));
  }

  Future<void> _run(String v) async {
    final q = v.trim();
    final seq = ++_seq;
    if (q.length < 2) {
      setState(() {
        _children = null;
        _staff = const [];
        _failure = null;
      });
      return;
    }
    setState(() => _busy = true);
    final me = sl<SessionCubit>().state.me;
    final kids = await sl<ChildrenRepository>().list(q: q);
    if ((me?.canManageCenter ?? false) && _allStaff == null) {
      final s = await sl<StaffRepository>().list();
      _allStaff = s.fold((_) => <StaffMember>[], (x) => x);
    }
    if (!mounted || seq != _seq) return;
    final key = searchKey(q);
    setState(() {
      _busy = false;
      kids.fold((f) => _failure = f, (k) {
        _failure = null;
        _children = k;
      });
      _staff = (_allStaff ?? const []).where((s) => searchKey(s.displayName).contains(key) || s.username.contains(key)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final kids = _children;
    Widget body;
    if (_failure != null) {
      body = ErrorView(failure: _failure!, onRetry: () => _run(_q.text));
    } else if (kids == null) {
      body = EmptyView(icon: Icons.search, title: l.searchHintTitle, message: l.searchHint);
    } else if (kids.isEmpty && _staff.isEmpty) {
      body = EmptyView(icon: Icons.search_off, title: l.noResults);
    } else {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (kids.isNotEmpty) ...[
                Text('${l.navChildren} (${kids.length})', style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
                for (final c in kids)
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      leading: AppAvatar(userId: c.id, name: c.fullName, hasPhoto: c.hasPhoto, version: c.photoVersion),
                      title: Text(c.fullName),
                      subtitle: Text('${c.username} · ${c.specialistName}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChildDetailsPage(childId: c.id))),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              if (_staff.isNotEmpty) ...[
                Text('${l.navStaff} (${_staff.length})', style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
                for (final s in _staff)
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      leading: AppAvatar(userId: s.id, name: s.displayName, hasPhoto: s.hasPhoto, version: s.photoVersion),
                      title: Text(s.displayName),
                      subtitle: Text('${s.username} · ${l.childrenCount(s.childrenCount)}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StaffDetailsPage(staffId: s.id))),
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _q,
          autofocus: true,
          onChanged: _changed,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          decoration: InputDecoration(
            hintText: l.searchPlaceholder,
            border: InputBorder.none,
            suffixIcon: _busy ? const Padding(padding: EdgeInsets.all(14), child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
          ),
        ),
        actions: [
          if (_q.text.isNotEmpty)
            IconButton(
              tooltip: l.clear,
              onPressed: () {
                _q.clear();
                _run('');
              },
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      body: body,
    );
  }
}
