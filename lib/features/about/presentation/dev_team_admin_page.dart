import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/locator.dart';
import '../../../core/errors/error_text.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/states.dart';
import '../../../l10n/app_localizations.dart';
import '../data/dev_team_repository.dart';
import 'dev_flip_card.dart';

/// "Manage team" for the platform owner (ported from CS Gawda's DevelopersAdminView): add, edit, copy,
/// delete and drag to reorder members, each with a photo, a card colour and contact links. Nothing is sent
/// until Save; then the list is saved and the new or removed photos follow.
class DevTeamAdminPage extends StatefulWidget {
  const DevTeamAdminPage({super.key, required this.members});

  final List<DevMember> members;

  @override
  State<DevTeamAdminPage> createState() => _DevTeamAdminPageState();
}

class _DevTeamAdminPageState extends State<DevTeamAdminPage> {
  late List<DevMember> _items = List.of(widget.members);
  final _newPhotos = <String, (Uint8List, String)>{};
  final _dropPhotos = <String>{};
  bool _dirty = false, _saving = false;
  String? _error;

  Future<void> _edit(int? index, {DevMember? seed}) async {
    final start = seed ?? (index == null ? null : _items[index]);
    final r = await showDialog<_Edited>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MemberDialog(
        initial: start,
        isNew: index == null,
        takenIds: _items.map((m) => m.id).where((id) => index == null || id != _items[index].id),
        pendingPhoto: start == null ? null : _newPhotos[start.id]?.$1,
        hasPhoto: start != null && !_dropPhotos.contains(start.id) && (start.photoVersion != null || _newPhotos.containsKey(start.id)),
      ),
    );
    if (r == null) return;
    setState(() {
      index == null ? _items.add(r.member) : _items[index] = r.member;
      if (r.photo != null) {
        _newPhotos[r.member.id] = r.photo!;
        _dropPhotos.remove(r.member.id);
      } else if (r.removePhoto) {
        _newPhotos.remove(r.member.id);
        _dropPhotos.add(r.member.id);
      }
      _dirty = true;
    });
  }

  void _copy(int i) {
    final l = context.l;
    final d = _items[i];
    // A copy starts without the photo (photos belong to one member id).
    _edit(null, seed: DevMember.fromJson({
      ...d.toJson(),
      'id': '',
      'nameAr': d.nameAr.isEmpty ? '' : '${d.nameAr} (${l.copyWord})',
      'nameEn': d.nameEn.isEmpty ? '' : '${d.nameEn} (copy)',
      'photoVersion': null,
    }));
  }

  Future<void> _delete(int i) async {
    final l = context.l;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final ok = await confirmDialog(context, title: l.delete, message: l.removeMemberConfirm(_items[i].name(ar)), confirm: l.delete, danger: true);
    if (!ok || !mounted) return;
    setState(() {
      _newPhotos.remove(_items[i].id);
      _items.removeAt(i);
      _dirty = true;
    });
  }

  Future<void> _save() async {
    final l = context.l;
    final repo = sl<DevTeamRepository>();
    setState(() {
      _saving = true;
      _error = null;
    });
    var res = await repo.save(_items);
    var failed = res.isLeft();
    // Photos after the list (a new member must exist on the server first).
    for (final id in _dropPhotos.toList()) {
      if (failed) break;
      final had = res.fold((_) => null, (list) => list.where((m) => m.id == id).firstOrNull?.photoVersion);
      if (had == null) continue;
      res = await repo.removePhoto(id);
      failed = res.isLeft();
    }
    for (final e in _newPhotos.entries.toList()) {
      if (failed) break;
      res = await repo.setPhoto(e.key, e.value.$1, e.value.$2);
      failed = res.isLeft();
    }
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _saving = false;
        _error = errorText(l, f);
      }),
      (list) {
        showMessage(context, l.saved);
        Navigator.of(context).pop(list);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirmDialog(context, title: l.discardChanges, message: l.discardChangesHint, confirm: l.discard, danger: true);
        if (leave && context.mounted) {
          setState(() => _dirty = false);
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l.manageTeam), actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.icon(
              onPressed: _dirty && !_saving ? _save : null,
              icon: _saving ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
              label: Text(l.save),
            ),
          ),
        ]),
        floatingActionButton: FloatingActionButton.extended(onPressed: _saving ? null : () => _edit(null), icon: const Icon(Icons.person_add_alt_1), label: Text(l.addMember)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(l.manageTeamHint, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: FormErrorBar(message: _error)),
              Expanded(
                child: _items.isEmpty
                    ? EmptyView(icon: Icons.groups_2_outlined, title: l.devTeamEmpty)
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        buildDefaultDragHandles: false,
                        itemCount: _items.length,
                        onReorderItem: (from, to) => setState(() {
                          _items.insert(to, _items.removeAt(from));
                          _dirty = true;
                        }),
                        itemBuilder: (context, i) {
                          final m = _items[i];
                          return Card(
                            key: ValueKey(m.id),
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              minVerticalPadding: 10,
                              leading: DevAvatar(
                                member: _dropPhotos.contains(m.id) ? _noPhoto(m) : m,
                                size: 48,
                                preview: _newPhotos[m.id]?.$1,
                              ),
                              title: Text(m.name(ar), maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text([devGroupLabel(l, m.group), if (m.role(ar).isNotEmpty) m.role(ar)].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
                              onTap: () => _edit(i),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(tooltip: l.copyMember, icon: const Icon(Icons.copy_outlined), onPressed: () => _copy(i)),
                                IconButton(tooltip: l.delete, icon: const Icon(Icons.delete_outline), onPressed: () => _delete(i)),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: Tooltip(message: l.dragToReorder, child: const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.drag_indicator))),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  DevMember _noPhoto(DevMember m) => DevMember.fromJson({...m.toJson(), 'photoVersion': null});
}

class _Edited {
  const _Edited(this.member, {this.photo, this.removePhoto = false});

  final DevMember member;
  final (Uint8List, String)? photo;
  final bool removePhoto;
}

class _LinkRow {
  _LinkRow(DevLink link)
      : type = devLinkTypes.contains(link.type) ? link.type : 'website',
        value = TextEditingController(text: link.value),
        label = TextEditingController(text: link.label);

  String type;
  final TextEditingController value;
  final TextEditingController label;

  void dispose() {
    value.dispose();
    label.dispose();
  }
}

class _MemberDialog extends StatefulWidget {
  const _MemberDialog({required this.initial, required this.isNew, required this.takenIds, this.pendingPhoto, this.hasPhoto = false});

  final DevMember? initial;
  final bool isNew;
  final Iterable<String> takenIds;
  final Uint8List? pendingPhoto;
  final bool hasPhoto;

  @override
  State<_MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<_MemberDialog> {
  final _form = GlobalKey<FormState>();
  late final DevMember? _d = widget.initial;
  late final _nameAr = TextEditingController(text: _d?.nameAr);
  late final _nameEn = TextEditingController(text: _d?.nameEn);
  late final _roleAr = TextEditingController(text: _d?.roleAr);
  late final _roleEn = TextEditingController(text: _d?.roleEn);
  late final _bioAr = TextEditingController(text: _d?.bioAr);
  late final _bioEn = TextEditingController(text: _d?.bioEn);
  late final _studentId = TextEditingController(text: _d?.studentId);
  late final _dept = TextEditingController(text: _d?.dept);
  late String _group = _d?.group ?? 'student';
  late String _color = _d?.color ?? 'teal';
  late final List<_LinkRow> _links = [for (final x in _d?.links ?? const <DevLink>[]) _LinkRow(x)];
  (Uint8List, String)? _photo;
  late bool _hasPhoto = widget.hasPhoto;
  bool _removePhoto = false;

  @override
  void dispose() {
    for (final c in [_nameAr, _nameEn, _roleAr, _roleEn, _bioAr, _bioEn, _studentId, _dept]) {
      c.dispose();
    }
    for (final x in _links) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final l = context.l;
    final file = await ImagePicker().pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) showMessage(context, l.errFileTooLarge);
      return;
    }
    setState(() {
      _photo = (bytes, file.name.isEmpty ? 'photo.jpg' : file.name);
      _hasPhoto = true;
      _removePhoto = false;
    });
  }

  void _done() {
    if (!(_form.currentState?.validate() ?? false)) return;
    final nameAr = _nameAr.text.trim(), nameEn = _nameEn.text.trim();
    final d = _d;
    final id = (d == null || d.id.isEmpty) ? newMemberId(nameEn.isNotEmpty ? nameEn : 'member', widget.takenIds) : d.id;
    final m = DevMember(
      id: id,
      group: _group,
      nameAr: nameAr,
      nameEn: nameEn,
      roleAr: _roleAr.text.trim(),
      roleEn: _roleEn.text.trim(),
      bioAr: _bioAr.text.trim(),
      bioEn: _bioEn.text.trim(),
      studentId: _studentId.text.trim(),
      dept: _dept.text.trim(),
      color: _color,
      links: [
        for (final x in _links)
          if (x.value.text.trim().isNotEmpty) DevLink(type: x.type, value: x.value.text.trim(), label: x.label.text.trim()),
      ],
      photoVersion: (d == null || d.id.isEmpty) ? null : d.photoVersion,
    );
    Navigator.of(context).pop(_Edited(m, photo: _photo, removePhoto: _removePhoto));
  }

  String _linkTypeLabel(AppLocalizations l, String t) => switch (t) {
        'whatsapp' => l.linkWhatsapp,
        'phone' => l.kindPhone,
        'email' => l.kindEmail,
        'linkedin' => 'LinkedIn',
        'github' => 'GitHub',
        'facebook' => 'Facebook',
        _ => l.kindWebsite,
      };

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final preview = DevMember(id: _d?.id ?? 'new', group: _group, nameAr: _nameAr.text, nameEn: _nameEn.text, color: _color,
        photoVersion: _removePhoto ? null : _d?.photoVersion);
    Widget gap() => const SizedBox(height: 12);
    Widget pair(Widget a, Widget b) => LayoutBuilder(
          builder: (_, c) => c.maxWidth < 440
              ? Column(children: [a, gap(), b])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]),
        );
    final mobile = !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    return AlertDialog(
      title: Text(widget.isNew ? l.addMember : l.editMember),
      scrollable: true,
      content: SizedBox(
        width: 560,
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // photo
            Row(children: [
              DevAvatar(member: preview, size: 72, preview: _removePhoto ? null : _photo?.$1 ?? widget.pendingPhoto),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(onPressed: () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: Text(l.chooseFromDevice)),
                  if (mobile) OutlinedButton.icon(onPressed: () => _pick(ImageSource.camera), icon: const Icon(Icons.photo_camera_outlined), label: Text(l.takePhoto)),
                  if (_hasPhoto)
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _photo = null;
                        _hasPhoto = false;
                        _removePhoto = true;
                      }),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l.removePhoto),
                    ),
                ]),
              ),
            ]),
            gap(),
            pair(
              AppTextField(controller: _nameAr, label: l.nameArabic, onChanged: (_) => setState(() {}),
                  validator: (_) => _nameAr.text.trim().isEmpty && _nameEn.text.trim().isEmpty ? l.fieldRequired : null),
              AppTextField(controller: _nameEn, label: l.nameEnglish, forceLtr: true, onChanged: (_) => setState(() {})),
            ),
            gap(),
            DropdownButtonFormField<String>(
              initialValue: _group,
              decoration: InputDecoration(labelText: l.memberGroup),
              items: [for (final g in devGroups) DropdownMenuItem(value: g, child: Text(devGroupLabel(l, g)))],
              onChanged: (v) => setState(() => _group = v ?? _group),
            ),
            gap(),
            pair(AppTextField(controller: _roleAr, label: l.roleArabic, optionalMark: l.optional),
                AppTextField(controller: _roleEn, label: l.roleEnglish, optionalMark: l.optional, forceLtr: true)),
            gap(),
            pair(AppTextField(controller: _studentId, label: l.studentIdLabel, optionalMark: l.optional, forceLtr: true),
                AppTextField(controller: _dept, label: l.deptLabel, optionalMark: l.optional, forceLtr: true)),
            gap(),
            AppTextField(controller: _bioAr, label: l.bioArabic, optionalMark: l.optional, maxLines: 3, maxLength: 400),
            gap(),
            AppTextField(controller: _bioEn, label: l.bioEnglish, optionalMark: l.optional, maxLines: 3, maxLength: 400, forceLtr: true),
            gap(),
            Text(l.cardColor, style: t.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in devColors)
                Semantics(
                  selected: c == _color,
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.team(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: c == _color ? t.colorScheme.onSurface : Colors.transparent, width: 3),
                        ),
                        child: c == _color ? Icon(Icons.check, size: 18, color: t.colorScheme.surface) : null,
                      ),
                    ),
                  ),
                ),
            ]),
            gap(),
            Row(children: [
              Expanded(child: Text(l.contactLinks, style: t.textTheme.labelLarge)),
              if (_links.length < 8)
                TextButton.icon(
                  onPressed: () => setState(() => _links.add(_LinkRow(const DevLink(type: 'whatsapp', value: '')))),
                  icon: const Icon(Icons.add_link),
                  label: Text(l.addLink),
                ),
            ]),
            if (_links.isEmpty) Text(l.noContactsYet, style: t.textTheme.bodySmall),
            for (final x in _links) ...[
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 140,
                  child: DropdownButtonFormField<String>(
                    initialValue: x.type,
                    isExpanded: true,
                    decoration: const InputDecoration(),
                    items: [for (final ty in devLinkTypes) DropdownMenuItem(value: ty, child: Text(_linkTypeLabel(l, ty), overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => setState(() => x.type = v ?? x.type),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppTextField(
                    controller: x.value,
                    label: l.linkValue,
                    forceLtr: true,
                    validator: (v) {
                      final s = (v ?? '').trim();
                      if (s.isEmpty) return null;
                      return DevLink(type: x.type, value: s).resolve() == null ? l.linkInvalid : null;
                    },
                  ),
                ),
                IconButton(
                  tooltip: l.delete,
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _links.remove(x);
                    x.dispose();
                  }),
                ),
              ]),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
        FilledButton(onPressed: _done, child: Text(l.done)),
      ],
    );
  }
}
