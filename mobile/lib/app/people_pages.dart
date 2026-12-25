import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/client.g.dart';
import '../data/database.dart';
import '../data/ledger_report.dart';
import '../data/ledger_service.dart';
import '../data/sync_store.dart';
import 'contacts.dart';
import 'ledger_ui.dart';

class PeoplePage extends ConsumerWidget {
  const PeoplePage({super.key, this.events = false});
  final bool events;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = context.copy;
    final snapshot = ref.watch(ledgerProvider);
    final data = snapshot.asData?.value;
    final entries = events
        ? (data?.events.values.where((row) => !row.isDeleted).toList() ?? [])
        : (data?.participants.values.where((row) => !row.isDeleted).toList() ??
              []);
    String name(Object row) => switch (row) {
      EventRow(:final name) || ParticipantRow(:final name) => name,
      _ => '',
    };
    entries.sort((a, b) => personKey(name(a)).compareTo(personKey(name(b))));
    return Scaffold(
      appBar: AppBar(
        title: Text(events ? copy.events : copy.participants),
        actions: [
          if (events && data != null)
            HeaderAdd(
              tooltip: copy.addEvent,
              action: () => openPage<void>(context, const EventEditor()),
            ),
        ],
      ),
      body: SafeArea(
        child: entries.isEmpty
            ? Center(
                child: snapshot.isLoading
                    ? const CircularProgressIndicator()
                    : Text(events ? copy.emptyEvents : copy.emptyParticipants),
              )
            : ListView(
                padding: const EdgeInsets.only(top: 8),
                children: [
                  LedgerSection(
                    children: [
                      for (final row in entries)
                        if (row is EventRow)
                          _EventRow(event: row, data: data!)
                        else if (row is ParticipantRow)
                          LedgerRow(
                            title: row.name,
                            leading: LedgerAvatar(
                              asset: row.avatar,
                              initial: row.name,
                              identity: row.id,
                            ),
                            height: 64,
                            onTap: () => openPage<void>(
                              context,
                              ParticipantEditor(person: row),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.data});
  final EventRow event;
  final LedgerSnapshot data;

  @override
  Widget build(BuildContext context) {
    final totals = <String, BigInt>{};
    for (final entry in data.visibleTransactions.where(
      (row) => row.eventId == event.id,
    )) {
      final code = data.wallets[entry.walletId]!.currency;
      final category = data.categories[entry.categoryId];
      if (category == null) continue;
      final delta = walletMovement(entry, category);
      totals.update(code, (amount) => amount + delta, ifAbsent: () => delta);
    }
    final date = DateFormat.yMMMd(context.languageTag);
    return LedgerRow(
      title: event.name,
      height: 64,
      leading: LedgerAvatar(asset: event.icon, fallback: Icons.event_outlined),
      subtitle: [
        for (final value in [event.startDate, event.endDate])
          if (value != null) date.format(DateTime.parse(value)),
      ].join(' – '),
      trailing: totals.isEmpty
          ? null
          : Text(
              totals.entries
                  .map(
                    (entry) =>
                        money(context, entry.value, entry.key, signed: true),
                  )
                  .join('\n'),
              textAlign: TextAlign.end,
            ),
      onTap: () => openPage<void>(context, EventEditor(event: event)),
    );
  }
}

Future<DateTime?> ledgerDate(BuildContext context, [DateTime? initial]) =>
    showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );

class EventEditor extends ConsumerStatefulWidget {
  const EventEditor({super.key, this.event});
  final EventRow? event;
  @override
  ConsumerState<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends ConsumerState<EventEditor> {
  late final _name = TextEditingController(text: widget.event?.name);
  late final _notes = TextEditingController(text: widget.event?.note);
  late var _icon = widget.event?.icon ?? 'basic.calendar';
  late DateTime? _start = DateTime.tryParse(widget.event?.startDate ?? '');
  late DateTime? _end = DateTime.tryParse(widget.event?.endDate ?? '');
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save({bool delete = false}) async {
    final service = ref.read(ledgerServiceProvider);
    if (_saving || service == null) return;
    final event = widget.event;
    setState(() => _saving = true);
    final saved = await performEdit(
      context,
      () => service.saveEvent(
        id: event?.id,
        deleted: delete,
        event: delete
            ? SyncEvent(
                name: event!.name,
                icon: event.icon,
                startDate: event.startDate,
                endDate: event.endDate,
                note: event.note,
              )
            : SyncEvent(
                name: _name.text,
                icon: _icon,
                note: _notes.text,
                startDate: _start == null ? null : dateKey(_start!),
                endDate: _end == null ? null : dateKey(_end!),
              ),
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final format = DateFormat.yMd(context.languageTag);
    final event = widget.event;
    final data = ref.watch(ledgerProvider).asData?.value;
    return LedgerForm(
      title: event == null ? copy.addEvent : copy.editEvent,
      save: _save,
      busy: _saving,
      sections: [
        LedgerSection(
          children: [
            LedgerRow(
              title: copy.icon,
              leading: LedgerAvatar(asset: _icon),
              onTap: () async {
                final icon = await chooseIcon(context, ref);
                if (icon != null && mounted) setState(() => _icon = icon);
              },
            ),
            LedgerField(controller: _name, label: copy.enterEventName),
          ],
        ),
        LedgerSection(
          children: [
            for (final (isStart, date, label) in [
              (true, _start, copy.from),
              (false, _end, copy.to),
            ])
              LedgerRow(
                title: label,
                subtitle: date == null ? null : format.format(date),
                leading: const Icon(Icons.calendar_today_outlined),
                trailing: date == null
                    ? null
                    : IconButton(
                        tooltip: copy.clear,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          if (isStart) {
                            _start = null;
                          } else {
                            _end = null;
                          }
                        }),
                      ),
                onTap: () async {
                  final picked = await ledgerDate(context, date);
                  if (picked != null && mounted) {
                    setState(() {
                      if (isStart) {
                        _start = picked;
                      } else {
                        _end = picked;
                      }
                    });
                  }
                },
              ),
          ],
        ),
        LedgerSection(
          children: [
            LedgerField(
              controller: _notes,
              label: copy.writeNote,
              icon: Icons.notes_outlined,
            ),
          ],
        ),
        if (event != null && data != null)
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.deleteEvent,
                leading: Icon(
                  Icons.delete_outline,
                  color: context.tokens.outflow,
                ),
                onTap: () async {
                  final rows = data.visibleTransactions.where(
                    (row) => row.eventId == event.id,
                  );
                  if (await confirmLedger(
                        context,
                        copy.deleteEvent,
                        recordImpact(
                          context,
                          data,
                          rows.map((row) => row.walletId),
                          rows.length,
                        ),
                      ) &&
                      mounted) {
                    await _save(delete: true);
                  }
                },
              ),
            ],
          ),
      ],
    );
  }
}

class ParticipantEditor extends ConsumerStatefulWidget {
  const ParticipantEditor({super.key, required this.person});
  final ParticipantRow person;

  @override
  ConsumerState<ParticipantEditor> createState() => _ParticipantEditorState();
}

class _ParticipantEditorState extends ConsumerState<ParticipantEditor> {
  late final _name = TextEditingController(text: widget.person.name);
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save({bool delete = false}) async {
    final service = ref.read(ledgerServiceProvider);
    if (service == null || _saving) return;
    setState(() => _saving = true);
    final saved = await performEdit(
      context,
      () => service.saveParticipant(
        delete ? widget.person.name : _name.text,
        id: widget.person.id,
        deleted: delete,
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(ledgerProvider).asData?.value;
    final copy = context.copy;
    final person = widget.person;
    return LedgerForm(
      title: copy.renameParticipant,
      save: _save,
      busy: _saving,
      sections: [
        LedgerSection(
          children: [
            LedgerField(
              controller: _name,
              label: copy.name,
              icon: Icons.person_outline,
            ),
          ],
        ),
        if (data != null)
          LedgerSection(
            children: [
              LedgerRow(
                title: copy.deleteParticipant,
                leading: Icon(
                  Icons.delete_outline,
                  color: context.tokens.outflow,
                ),
                onTap: () async {
                  final rows = data.visibleTransactions.where(
                    (row) => row.participantId == person.id,
                  );
                  if (await confirmLedger(
                        context,
                        copy.deleteParticipant,
                        recordImpact(
                          context,
                          data,
                          rows.map((row) => row.walletId),
                          rows.length,
                        ),
                      ) &&
                      mounted) {
                    await _save(delete: true);
                  }
                },
              ),
            ],
          ),
      ],
    );
  }
}

typedef ParticipantChoice = ({String? id, String? name});

class ParticipantPicker extends ConsumerStatefulWidget {
  const ParticipantPicker({super.key, this.allowClear = false});
  final bool allowClear;

  @override
  ConsumerState<ParticipantPicker> createState() => _ParticipantPickerState();
}

class _ParticipantPickerState extends ConsumerState<ParticipantPicker> {
  final _query = TextEditingController();
  List<String>? _contacts;
  var _busy = false;
  var _denied = false;
  var _failed = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _load());
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load({bool request = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final read = await ref.read(contactsProvider).names(request: request);
      if (!mounted) return;
      setState(() {
        _contacts = read;
        _denied = request && read == null;
      });
    } on Exception {
      if (mounted) {
        setState(() {
          _contacts = null;
          _failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create(String name) async {
    final service = ref.read(ledgerServiceProvider);
    if (service == null || _busy) return;
    String? id;
    final saved = await performEdit(context, () async {
      id = await service.saveParticipant(name);
    });
    if (saved && mounted) {
      Navigator.pop(context, (id: id, name: name as String?));
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = context.copy;
    final data = ref.watch(ledgerProvider).asData?.value;
    final typed = _query.text.trim();
    final query = personKey(typed);
    final people =
        data?.participants.values.where((row) => !row.isDeleted).toList() ?? [];
    people.sort((a, b) => b.id.compareTo(a.id));
    final savedNames = people.map((row) => personKey(row.name)).toSet();
    final contactNames = <String, String>{};
    for (final name in _contacts ?? <String>[]) {
      final key = personKey(name);
      if (key.isNotEmpty && !savedNames.contains(key) && key.contains(query)) {
        contactNames.putIfAbsent(key, () => name.trim());
      }
    }
    final keys = contactNames.keys.toList()..sort();
    final matches = people.where((row) => personKey(row.name).contains(query));
    return Scaffold(
      appBar: AppBar(title: Text(copy.withPerson)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(top: 8),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            LedgerSection(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: LedgerField(
                        controller: _query,
                        label: copy.participantName,
                        icon: Icons.search,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (typed.isNotEmpty)
                      IconButton(
                        tooltip: copy.clear,
                        onPressed: () => setState(_query.clear),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              ],
            ),
            if (typed.isNotEmpty &&
                !savedNames.contains(query) &&
                data != null) ...[
              const SizedBox(height: 8),
              LedgerSection(
                children: [
                  LedgerRow(
                    title: copy.addNamed(typed),
                    subtitle: copy.newParticipant,
                    height: 64,
                    highlight: true,
                    leading: const LedgerAvatar(fallback: Icons.add),
                    onTap: () => _create(typed),
                    trailing: const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
            if (matches.isNotEmpty || widget.allowClear && query.isEmpty) ...[
              const SizedBox(height: 8),
              LedgerSection(
                children: [
                  if (widget.allowClear && query.isEmpty)
                    LedgerRow(
                      title: copy.noParticipant,
                      leading: const LedgerAvatar(
                        fallback: Icons.person_outline,
                      ),
                      onTap: () => Navigator.pop(context, (
                        id: null as String?,
                        name: null as String?,
                      )),
                    ),
                  for (final row in matches)
                    LedgerRow(
                      title: row.name,
                      height: 64,
                      leading: LedgerAvatar(
                        asset: row.avatar,
                        initial: row.name,
                        identity: row.id,
                      ),
                      trailing: const SizedBox.shrink(),
                      onTap: () => Navigator.pop(context, (
                        id: row.id as String?,
                        name: row.name as String?,
                      )),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            if (_contacts == null)
              LedgerSection(
                children: [
                  LedgerRow(
                    title: copy.allowContacts,
                    height: 64,
                    highlight: true,
                    leading: Icon(
                      Icons.contacts_outlined,
                      color: context.tokens.accent,
                    ),
                    subtitle: _failed
                        ? copy.contactsUnavailable
                        : _denied
                        ? copy.contactsDenied
                        : copy.allowContactsHelp,
                    trailing: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const SizedBox.shrink(),
                    onTap: _busy ? null : () => _load(request: true),
                  ),
                ],
              )
            else if (keys.isNotEmpty)
              LedgerSection(
                children: [
                  for (final key in keys)
                    LedgerRow(
                      title: contactNames[key]!,
                      height: 64,
                      trailing: const SizedBox.shrink(),
                      leading: LedgerAvatar(
                        initial: contactNames[key],
                        identity: key,
                      ),
                      onTap: () => _create(contactNames[key]!),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
