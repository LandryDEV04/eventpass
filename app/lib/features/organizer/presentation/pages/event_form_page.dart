import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../clubs/domain/entities/club.dart';
import '../../../clubs/domain/repositories/clubs_repository.dart';
import '../../../clubs/presentation/bloc/clubs_bloc.dart';
import '../../../events/domain/entities/event.dart';
import '../../../events/domain/repositories/events_repository.dart';

class EventFormPage extends StatefulWidget {
  const EventFormPage({super.key, this.existingEvent});

  final Event? existingEvent;

  @override
  State<EventFormPage> createState() => _EventFormPageState();
}

class _EventFormPageState extends State<EventFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();

  late DateTime _startsAt;
  late DateTime _endsAt;
  bool _unlimited = true;
  String? _selectedClubId;
  bool _submitting = false;
  Map<String, String> _fieldErrors = const {};
  String? _errorMessage;

  bool get _isEditing => widget.existingEvent != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existingEvent;
    if (e != null) {
      _titleCtrl.text = e.title;
      _descCtrl.text = e.description;
      _locationCtrl.text = e.location;
      _startsAt = e.startsAt;
      _endsAt = e.endsAt;
      _unlimited = e.capacity == null;
      if (e.capacity != null) _capacityCtrl.text = '${e.capacity}';
      _selectedClubId = e.clubId;
    } else {
      final base = DateTime.now().add(const Duration(days: 2));
      _startsAt = DateTime(base.year, base.month, base.day, 18);
      _endsAt = _startsAt.add(const Duration(hours: 3));
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart ? _startsAt : _endsAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final combined =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _startsAt = combined;
        if (!_endsAt.isAfter(_startsAt)) {
          _endsAt = _startsAt.add(const Duration(hours: 2));
        }
      } else {
        _endsAt = combined;
      }
    });
  }

  Future<void> _createClubInline() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final key = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau club'),
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nom du club *'),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? '2 caractères minimum'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (!key.currentState!.validate()) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final res = await sl<ClubsRepository>().createClub(
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
      );
      if (!mounted) return;
      switch (res) {
        case Success(:final value):
          context.read<ClubsBloc>().add(const ClubsStarted());
          setState(() => _selectedClubId = value.id);
          showAppSnackBar(context, 'Club « ${value.name} » créé.');
        case Err(:final failure):
          showAppSnackBar(context, failure.message, isError: true);
      }
    }
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _submit(List<Club> clubs) async {
    if (!_formKey.currentState!.validate()) return;
    if (!_endsAt.isAfter(_startsAt)) {
      setState(() =>
          _errorMessage = 'La date de fin doit être postérieure au début.');
      return;
    }
    final clubId = _selectedClubId ?? (clubs.isNotEmpty ? clubs.first.id : null);
    if (!_isEditing && clubId == null) {
      setState(() => _errorMessage = 'Veuillez créer ou sélectionner un club.');
      return;
    }

    final int? capacity =
        _unlimited ? null : int.tryParse(_capacityCtrl.text.trim());

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _fieldErrors = const {};
    });

    final repo = sl<EventsRepository>();
    final Result<Event> res = _isEditing
        ? await repo.updateEvent(
            widget.existingEvent!.id,
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            location: _locationCtrl.text.trim(),
            startsAt: _startsAt,
            endsAt: _endsAt,
            capacity: capacity,
            updateCapacity: true,
          )
        : await repo.createEvent(
            clubId: clubId!,
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            location: _locationCtrl.text.trim(),
            startsAt: _startsAt,
            endsAt: _endsAt,
            capacity: capacity,
          );

    if (!mounted) return;
    switch (res) {
      case Success():
        showAppSnackBar(
          context,
          _isEditing
              ? 'Événement mis à jour.'
              : 'Événement créé en brouillon.',
        );
        context.pop(true);
      case Err(:final failure):
        setState(() {
          _submitting = false;
          _errorMessage = failure.message;
          if (failure is ValidationFailure) {
            _fieldErrors = failure.fieldErrors;
          }
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final clubs = context.select((ClubsBloc b) => b.state.clubs);
    final selectedClub =
        _selectedClubId ?? (clubs.isNotEmpty ? clubs.first.id : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Modifier l’événement' : 'Créer un événement',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!_isEditing) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: clubs.any((c) => c.id == selectedClub)
                          ? selectedClub
                          : null,
                      decoration: const InputDecoration(labelText: 'Club *'),
                      items: clubs
                          .map((c) => DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedClubId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Nouveau club',
                    icon: const Icon(Icons.add),
                    onPressed: _createClubInline,
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'Nom de l’événement *',
                errorText: _fieldErrors['title'],
              ),
              validator: (v) => (v == null || v.trim().length < 3)
                  ? '3 caractères minimum'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Description',
                errorText: _fieldErrors['description'],
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationCtrl,
              decoration: InputDecoration(
                labelText: 'Lieu *',
                prefixIcon: const Icon(Icons.location_on_outlined),
                errorText: _fieldErrors['location'],
              ),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? '2 caractères minimum'
                  : null,
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.schedule,
                        color: AppColors.primaryPurple),
                    title: const Text('Début *'),
                    subtitle: Text(formatEventDate(_startsAt)),
                    trailing: const Icon(Icons.edit_calendar_outlined),
                    onTap: () => _pickDateTime(isStart: true),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.schedule_outlined,
                        color: AppColors.primaryPurple),
                    title: const Text('Fin *'),
                    subtitle: Text(formatEventDate(_endsAt)),
                    trailing: const Icon(Icons.edit_calendar_outlined),
                    onTap: () => _pickDateTime(isStart: false),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Places illimitées'),
              value: _unlimited,
              onChanged: (v) => setState(() => _unlimited = v),
            ),
            if (!_unlimited) ...[
              const SizedBox(height: 6),
              TextFormField(
                controller: _capacityCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Nombre maximum de places *',
                  errorText: _fieldErrors['capacity'],
                ),
                validator: (v) {
                  if (_unlimited) return null;
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 1) return 'Entrez un nombre >= 1';
                  return null;
                },
              ),
            ],
            if (_errorMessage != null && _fieldErrors.isEmpty) ...[
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.dangerRed),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : () => _submit(clubs),
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _isEditing
                          ? 'Enregistrer les modifications'
                          : 'Créer l’événement',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
