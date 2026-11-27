import 'package:flutter/material.dart';

import '../../../core/utils/l10n_ext.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/profile_models.dart';
import 'profile_view.dart';

const contactKinds = ['phone', 'email', 'whatsapp', 'facebook', 'instagram', 'telegram', 'website', 'other'];

/// Editable row state for one contact.
class ContactDraft {
  ContactDraft({this.kind = 'phone', String value = '', String label = '', this.isPrimary = false})
      : value = TextEditingController(text: value),
        label = TextEditingController(text: label);

  factory ContactDraft.from(Contact c) => ContactDraft(kind: c.kind, value: c.value, label: c.label ?? '', isPrimary: c.isPrimary);

  String kind;
  bool isPrimary;
  final TextEditingController value;
  final TextEditingController label;

  Contact toContact() => Contact(kind: kind, value: value.text.trim(), label: label.text.trim(), isPrimary: isPrimary);

  void dispose() {
    value.dispose();
    label.dispose();
  }
}

/// Any number of phones, emails and social links. Phones and emails can become sign-in identifiers.
class ContactsEditor extends StatefulWidget {
  const ContactsEditor({super.key, required this.drafts, required this.onChanged});

  final List<ContactDraft> drafts;
  final VoidCallback onChanged;

  @override
  State<ContactsEditor> createState() => _ContactsEditorState();
}

class _ContactsEditorState extends State<ContactsEditor> {
  void _add() {
    setState(() => widget.drafts.add(ContactDraft(kind: widget.drafts.any((d) => d.kind == 'phone') ? 'whatsapp' : 'phone')));
    widget.onChanged();
  }

  void _remove(int i) {
    setState(() => widget.drafts.removeAt(i).dispose());
    widget.onChanged();
  }

  String? _validate(String kind, String? v) {
    final l = context.l;
    final value = (v ?? '').trim();
    if (value.isEmpty) return l.fieldRequired;
    if ((kind == 'phone' || kind == 'whatsapp') && value.replaceAll(RegExp(r'\D'), '').length < 8) return l.invalidPhone;
    if (kind == 'email' && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(value)) return l.invalidEmail;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < widget.drafts.length; i++)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: widget.drafts[i].kind,
                    decoration: InputDecoration(labelText: l.contactType),
                    items: [for (final k in contactKinds) DropdownMenuItem(value: k, child: Text(contactKindLabel(l, k)))],
                    onChanged: (v) {
                      setState(() => widget.drafts[i].kind = v ?? 'phone');
                      widget.onChanged();
                    },
                  ),
                ),
                IconButton(tooltip: l.delete, onPressed: () => _remove(i), icon: const Icon(Icons.delete_outline)),
              ]),
              const SizedBox(height: 10),
              AppTextField(
                key: ObjectKey(widget.drafts[i]),
                controller: widget.drafts[i].value,
                label: contactKindLabel(l, widget.drafts[i].kind),
                forceLtr: true,
                keyboardType: switch (widget.drafts[i].kind) {
                  'phone' || 'whatsapp' => TextInputType.phone,
                  'email' => TextInputType.emailAddress,
                  _ => TextInputType.url,
                },
                validator: (v) => _validate(widget.drafts[i].kind, v),
              ),
              const SizedBox(height: 10),
              AppTextField(controller: widget.drafts[i].label, label: l.contactLabel, hint: l.contactLabelHint, optionalMark: l.optional),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.primaryContact),
                value: widget.drafts[i].isPrimary,
                onChanged: (v) {
                  setState(() => widget.drafts[i].isPrimary = v);
                  widget.onChanged();
                },
              ),
            ]),
          ),
        ),
      OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(l.addContact)),
    ]);
  }
}
