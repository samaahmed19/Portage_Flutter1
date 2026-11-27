import 'package:flutter/material.dart';

import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/catalog_repository.dart';

/// Add / edit one activity (also used to fix a row in the import preview).
Future<Activity?> showActivityDialog(BuildContext context, {required List<PortageDomain> domains, Activity? initial, String? domainId}) {
  return showDialog<Activity>(
    context: context,
    builder: (_) => _ActivityDialog(domains: domains, initial: initial, domainId: domainId),
  );
}

class _ActivityDialog extends StatefulWidget {
  const _ActivityDialog({required this.domains, this.initial, this.domainId});

  final List<PortageDomain> domains;
  final Activity? initial;
  final String? domainId;

  @override
  State<_ActivityDialog> createState() => _ActivityDialogState();
}

class _ActivityDialogState extends State<_ActivityDialog> {
  final _form = GlobalKey<FormState>();
  late String? _domain = (widget.initial?.domainId.isNotEmpty ?? false) ? widget.initial!.domainId : (widget.domainId ?? widget.domains.firstOrNull?.id);
  late final _no = TextEditingController(text: (widget.initial?.itemNo ?? 0) > 0 ? '${widget.initial!.itemNo}' : '');
  late final _ageLabel = TextEditingController(text: widget.initial?.ageLabel ?? '');
  late final _from = TextEditingController(text: '${widget.initial?.ageFromMonths ?? 0}');
  late final _to = TextEditingController(text: '${widget.initial?.ageToMonths ?? 12}');
  late final _text = TextEditingController(text: widget.initial?.textAr ?? '');
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');

  @override
  void dispose() {
    for (final c in [_no, _ageLabel, _from, _to, _text, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!(_form.currentState?.validate() ?? false) || _domain == null) return;
    final base = widget.initial ??
        Activity(domainId: _domain!, itemNo: 0, ageFromMonths: 0, ageToMonths: 0, textAr: '');
    Navigator.pop(
      context,
      base.copyWith(
        domainId: _domain,
        itemNo: int.tryParse(_no.text.trim()) ?? 0,
        ageLabel: _ageLabel.text.trim(),
        ageFromMonths: int.parse(_from.text.trim()),
        ageToMonths: int.parse(_to.text.trim()),
        textAr: _text.text.trim(),
        notes: _notes.text.trim(),
        errors: const [],
      ),
    );
  }

  String? _months(String? v) {
    final n = int.tryParse((v ?? '').trim());
    return n == null || n < 0 || n > 216 ? context.l.invalidMonths : null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final locale = Localizations.localeOf(context).languageCode;
    return AlertDialog(
      title: Text(widget.initial?.id == null && widget.initial?.line == null ? l.addActivity : l.editActivity),
      content: SizedBox(
        width: 520,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: widget.domains.any((d) => d.id == _domain) ? _domain : null,
                decoration: InputDecoration(labelText: l.domain),
                items: [for (final d in widget.domains) DropdownMenuItem(value: d.id, child: Text(d.name(locale)))],
                onChanged: widget.initial?.id != null ? null : (v) => setState(() => _domain = v),
                validator: (v) => v == null ? l.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _no,
                label: l.activityNumber,
                helper: l.activityNumberHelp,
                optionalMark: widget.initial?.line == null ? l.optional : null,
                keyboardType: TextInputType.number,
                forceLtr: true,
                validator: (v) {
                  if ((v ?? '').trim().isEmpty) return widget.initial?.line == null ? null : l.fieldRequired;
                  final n = int.tryParse(v!.trim());
                  return n == null || n < 1 ? l.invalidNumber : null;
                },
              ),
              const SizedBox(height: 12),
              AppTextField(controller: _ageLabel, label: l.ageStage, hint: 'صفر - 1', optionalMark: l.optional),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: AppTextField(controller: _from, label: l.fromMonth, forceLtr: true, keyboardType: TextInputType.number, validator: _months)),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    controller: _to,
                    label: l.toMonth,
                    forceLtr: true,
                    keyboardType: TextInputType.number,
                    validator: (v) => _months(v) ?? ((int.tryParse(v!.trim()) ?? 0) < (int.tryParse(_from.text.trim()) ?? 0) ? l.toBeforeFrom : null),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              AppTextField(controller: _text, label: l.activityText, required: true, requiredMark: l.required, maxLines: 3,
                  validator: (v) => (v ?? '').trim().isEmpty ? l.fieldRequired : null),
              const SizedBox(height: 12),
              AppTextField(controller: _notes, label: l.notes, optionalMark: l.optional, maxLines: 2),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(onPressed: _save, child: Text(l.save)),
      ],
    );
  }
}
