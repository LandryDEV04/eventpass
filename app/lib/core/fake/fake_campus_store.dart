import '../../features/auth/data/models/user_model.dart';
import '../../features/auth/domain/entities/user.dart';
import '../../features/clubs/data/models/club_model.dart';
import '../../features/events/data/models/event_model.dart';
import '../../features/events/domain/entities/event.dart';
import '../../features/tickets/domain/entities/ticket.dart';
import '../error/exceptions.dart';

class FakeCheckInEntry {
  FakeCheckInEntry({
    required this.id,
    required this.eventId,
    required this.ticketId,
    required this.staffId,
    required this.mode,
    required this.scannedAt,
    this.clientOpId,
    required this.holderName,
  });

  final String id;
  final String eventId;
  final String ticketId;
  final String staffId;
  final String mode;
  final DateTime scannedAt;
  final String? clientOpId;
  final String holderName;
}

class FakeTicketRecord {
  FakeTicketRecord({
    required this.id,
    required this.eventId,
    required this.userId,
    required this.status,
    required this.createdAt,
    this.waitlistSeq,
    this.qrNonce,
    this.usedAt,
    this.cancelledAt,
  });

  final String id;
  final String eventId;
  final String userId;
  TicketStatus status;
  final DateTime createdAt;
  int? waitlistSeq;
  String? qrNonce;
  DateTime? usedAt;
  DateTime? cancelledAt;

  String? get qr =>
      (status == TicketStatus.confirmed && qrNonce != null)
          ? 'EP1.$eventId.$id.$qrNonce.fakehmac0000000000'
          : null;
}

/// Magasin en mémoire partagé pour le mode `--dart-define=USE_FAKE=true`.
/// Permet de tester tous les rôles et boutons de bout en bout sans API.
class FakeCampusStore {
  FakeCampusStore() {
    _seed();
  }

  UserModel? currentUser;
  int _seq = 100;

  final List<UserModel> users = [];
  final List<ClubModel> clubs = [];
  final List<EventModel> events = [];
  final List<FakeTicketRecord> tickets = [];
  final List<FakeCheckInEntry> checkIns = [];
  final Map<String, int> _waitlistCounters = {};

  String _nextId(String prefix) => '${prefix}_${++_seq}';

  void _seed() {
    users.addAll([
      const UserModel(
        id: 'u_admin',
        name: 'Admin EventPass',
        email: 'admin@eventpass.test',
        role: UserRole.admin,
      ),
      const UserModel(
        id: 'u_org1',
        name: 'Awa Ouédraogo',
        email: 'organisateur1@eventpass.test',
        role: UserRole.organizer,
      ),
      const UserModel(
        id: 'u_org2',
        name: 'Karim Sawadogo',
        email: 'organisateur2@eventpass.test',
        role: UserRole.organizer,
      ),
      const UserModel(
        id: 'u_staff1',
        name: 'Issa Compaoré',
        email: 'staff1@eventpass.test',
        role: UserRole.staff,
      ),
      const UserModel(
        id: 'u_alice',
        name: 'Alice Traoré',
        email: 'alice@eventpass.test',
        role: UserRole.participant,
      ),
      const UserModel(
        id: 'u_bob',
        name: 'Bob Kaboré',
        email: 'bob@eventpass.test',
        role: UserRole.participant,
      ),
    ]);

    clubs.addAll([
      const ClubModel(
        id: 'club_info',
        name: 'Club Informatique BIT',
        description: 'Hackathons, conférences tech et ateliers de code.',
        ownerId: 'u_org1',
      ),
      const ClubModel(
        id: 'club_arts',
        name: 'Club Arts & Culture',
        description: 'Concerts, théâtre et expositions sur le campus.',
        ownerId: 'u_org2',
      ),
      const ClubModel(
        id: 'club_sport',
        name: 'Association Sportive',
        description: 'Tournois inter-filières, football et basketball.',
        ownerId: 'u_org1',
      ),
      const ClubModel(
        id: 'club_entre',
        name: 'Club Entrepreneuriat',
        description: 'Conférences métiers, mentorat et ateliers CV.',
        ownerId: 'u_org2',
      ),
    ]);

    final now = DateTime.now();
    DateTime atDays(int days, int hour) =>
        DateTime(now.year, now.month, now.day + days, hour);

    events.addAll([
      EventModel(
        id: 'evt_concert',
        clubId: 'club_arts',
        organizerId: 'u_org2',
        title: 'Grand Concert du Campus',
        description:
            'Vivez une expérience musicale inoubliable avec les talents du campus et artistes invités.',
        location: 'Cour centrale',
        startsAt: atDays(3, 20),
        endsAt: atDays(3, 23),
        status: EventStatus.published,
        capacity: 150,
        seatsLeft: 42,
        confirmedCount: 108,
        staffIds: const ['u_staff1'],
      ),
      EventModel(
        id: 'evt_nuit',
        clubId: 'club_info',
        organizerId: 'u_org1',
        title: "Nuit de l'informatique",
        description: 'Soirée talks techniques, pizza et défis de programmation en équipe.',
        location: 'Amphi A',
        startsAt: atDays(5, 18),
        endsAt: atDays(5, 23),
        status: EventStatus.published,
        capacity: 3,
        seatsLeft: 0,
        confirmedCount: 3,
        staffIds: const ['u_staff1'],
      ),
      EventModel(
        id: 'evt_hackathon',
        clubId: 'club_info',
        organizerId: 'u_org1',
        title: 'Hackathon BIT 2026',
        description: '24 heures pour concevoir une application mobile innovante pour le campus.',
        location: 'Laboratoire 2',
        startsAt: atDays(9, 9),
        endsAt: atDays(10, 9),
        status: EventStatus.published,
        capacity: 100,
        seatsLeft: 64,
        confirmedCount: 36,
        staffIds: const ['u_staff1'],
      ),
      EventModel(
        id: 'evt_foot',
        clubId: 'club_sport',
        organizerId: 'u_org1',
        title: 'Tournoi Inter-Filières',
        description: 'Phase finale du championnat universitaire de football à 7.',
        location: 'Terrain de sport',
        startsAt: atDays(12, 16),
        endsAt: atDays(12, 19),
        status: EventStatus.published,
        capacity: null,
        seatsLeft: null,
        confirmedCount: 25,
        staffIds: const ['u_staff1'],
      ),
      EventModel(
        id: 'evt_cv',
        clubId: 'club_entre',
        organizerId: 'u_org2',
        title: 'Atelier CV & Entretiens',
        description: 'Préparez vos candidatures de stage avec des recruteurs partenaires.',
        location: 'Salle B12',
        startsAt: atDays(16, 14),
        endsAt: atDays(16, 17),
        status: EventStatus.published,
        capacity: 40,
        seatsLeft: 15,
        confirmedCount: 25,
        staffIds: const ['u_staff1'],
      ),
      EventModel(
        id: 'evt_draft',
        clubId: 'club_info',
        organizerId: 'u_org1',
        title: 'Journée Portes Ouvertes (Brouillon)',
        description: 'Présentation des projets étudiants et stands des clubs.',
        location: 'Hall principal',
        startsAt: atDays(25, 9),
        endsAt: atDays(25, 17),
        status: EventStatus.draft,
        capacity: 200,
        seatsLeft: 200,
        confirmedCount: 0,
        staffIds: const [],
      ),
    ]);

    tickets.addAll([
      FakeTicketRecord(
        id: 'tkt_alice_concert',
        eventId: 'evt_concert',
        userId: 'u_alice',
        status: TicketStatus.confirmed,
        createdAt: now.subtract(const Duration(days: 2)),
        qrNonce: 'nonce_concert_alice',
      ),
      FakeTicketRecord(
        id: 'tkt_alice_nuit',
        eventId: 'evt_nuit',
        userId: 'u_alice',
        status: TicketStatus.waitlisted,
        waitlistSeq: 1,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      FakeTicketRecord(
        id: 'tkt_bob_nuit',
        eventId: 'evt_nuit',
        userId: 'u_bob',
        status: TicketStatus.confirmed,
        createdAt: now.subtract(const Duration(days: 3)),
        qrNonce: 'nonce_nuit_bob',
      ),
    ]);
    _waitlistCounters['evt_nuit'] = 1;
  }

  UserModel requireUser() {
    final user = currentUser;
    if (user == null) throw const UnauthorizedException();
    return user;
  }

  UserModel login(String email, String password) {
    final normalized = email.trim().toLowerCase();
    if (!normalized.contains('@')) {
      throw const ValidationException(
        'Données invalides.',
        {'email': 'Adresse e-mail invalide'},
      );
    }
    if (password.length < 6) {
      throw const UnauthorizedException('Identifiants invalides.');
    }
    final existing = users.where((u) => u.email == normalized).firstOrNull;
    if (existing != null) {
      if (!existing.isActive) {
        throw const UnauthorizedException('Ce compte a été désactivé.');
      }
      return currentUser = existing;
    }
    final role = normalized.contains('admin')
        ? UserRole.admin
        : normalized.contains('orga')
            ? UserRole.organizer
            : normalized.contains('staff')
                ? UserRole.staff
                : UserRole.participant;
    final created = UserModel(
      id: _nextId('u'),
      name: normalized.split('@').first,
      email: normalized,
      role: role,
    );
    users.add(created);
    return currentUser = created;
  }

  UserModel register({
    required String name,
    required String email,
    required String password,
    UserRole? requestedRole,
  }) {
    final normalized = email.trim().toLowerCase();
    if (users.any((u) => u.email == normalized) ||
        normalized == 'deja@eventpass.test') {
      throw const ValidationException(
        'Données invalides.',
        {'email': 'Cette adresse e-mail est déjà utilisée'},
      );
    }
    final pending = (requestedRole == UserRole.organizer ||
            requestedRole == UserRole.staff)
        ? requestedRole
        : null;
    final user = UserModel(
      id: _nextId('u'),
      name: name.trim(),
      email: normalized,
      role: UserRole.participant,
      requestedRole: pending,
    );
    users.add(user);
    return currentUser = user;
  }

  ClubModel createClub(String name, String description) {
    final actor = requireUser();
    if (actor.role != UserRole.organizer && actor.role != UserRole.admin) {
      throw const ForbiddenException();
    }
    if (clubs.any((c) => c.name.toLowerCase() == name.trim().toLowerCase())) {
      throw const ConflictException('Un club porte déjà ce nom', 'CLUB_NAME_TAKEN');
    }
    final club = ClubModel(
      id: _nextId('club'),
      name: name.trim(),
      description: description.trim(),
      ownerId: actor.id,
    );
    clubs.add(club);
    return club;
  }

  EventModel getEventById(String id) {
    final idx = events.indexWhere((e) => e.id == id);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final event = events[idx];
    final actor = requireUser();
    if (event.status == EventStatus.draft && !_canManage(actor, event)) {
      throw const NotFoundException('Événement introuvable');
    }
    return event;
  }

  bool _canManage(UserModel actor, EventModel event) =>
      actor.role == UserRole.admin || event.organizerId == actor.id;

  bool _canScan(UserModel actor, EventModel event) =>
      _canManage(actor, event) ||
      (actor.role == UserRole.staff && event.staffIds.contains(actor.id));

  EventModel createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  }) {
    final actor = requireUser();
    final club = clubs.where((c) => c.id == clubId).firstOrNull;
    if (club == null) throw const NotFoundException('Club introuvable');
    if (actor.role != UserRole.admin && club.ownerId != actor.id) {
      throw const ForbiddenException(
          'Vous ne pouvez créer des événements que pour vos propres clubs');
    }
    final event = EventModel(
      id: _nextId('evt'),
      clubId: clubId,
      organizerId: club.ownerId,
      title: title.trim(),
      description: description.trim(),
      location: location.trim(),
      startsAt: startsAt,
      endsAt: endsAt,
      status: EventStatus.draft,
      capacity: capacity,
      seatsLeft: capacity,
      confirmedCount: 0,
      staffIds: const [],
    );
    events.insert(0, event);
    return event;
  }

  EventModel updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  }) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == id);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final current = events[idx];
    if (!_canManage(actor, current)) throw const ForbiddenException();
    if (current.status == EventStatus.cancelled) {
      throw const ConflictException(
          'Un événement annulé ne peut plus être modifié', 'EVENT_CANCELLED');
    }
    final confirmed = current.confirmedCount ?? 0;
    final newCap = updateCapacity ? capacity : current.capacity;
    if (newCap != null && newCap < confirmed) {
      throw const ConflictException(
          'Capacité inférieure aux places déjà confirmées',
          'CAPACITY_BELOW_CONFIRMED');
    }
    final updated = EventModel(
      id: current.id,
      clubId: current.clubId,
      organizerId: current.organizerId,
      title: title?.trim() ?? current.title,
      description: description?.trim() ?? current.description,
      location: location?.trim() ?? current.location,
      startsAt: startsAt ?? current.startsAt,
      endsAt: endsAt ?? current.endsAt,
      status: current.status,
      capacity: newCap,
      seatsLeft: newCap == null ? null : newCap - confirmed,
      confirmedCount: confirmed,
      staffIds: current.staffIds,
    );
    events[idx] = updated;
    return updated;
  }

  EventModel publishEvent(String id) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == id);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final current = events[idx];
    if (!_canManage(actor, current)) throw const ForbiddenException();
    if (current.status != EventStatus.draft) {
      throw const ConflictException(
          'Seul un brouillon peut être publié', 'INVALID_STATUS_TRANSITION');
    }
    final updated = EventModel(
      id: current.id,
      clubId: current.clubId,
      organizerId: current.organizerId,
      title: current.title,
      description: current.description,
      location: current.location,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: EventStatus.published,
      capacity: current.capacity,
      seatsLeft: current.seatsLeft,
      confirmedCount: current.confirmedCount,
      staffIds: current.staffIds,
    );
    events[idx] = updated;
    return updated;
  }

  EventModel cancelEvent(String id) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == id);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final current = events[idx];
    if (!_canManage(actor, current)) throw const ForbiddenException();
    if (current.status == EventStatus.cancelled) {
      throw const ConflictException(
          'Événement déjà annulé', 'INVALID_STATUS_TRANSITION');
    }
    final updated = EventModel(
      id: current.id,
      clubId: current.clubId,
      organizerId: current.organizerId,
      title: current.title,
      description: current.description,
      location: current.location,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: EventStatus.cancelled,
      capacity: current.capacity,
      seatsLeft: current.capacity,
      confirmedCount: 0,
      staffIds: current.staffIds,
    );
    events[idx] = updated;
    for (final t in tickets.where((t) =>
        t.eventId == id &&
        (t.status == TicketStatus.confirmed ||
            t.status == TicketStatus.waitlisted))) {
      t.status = TicketStatus.cancelled;
      t.cancelledAt = DateTime.now();
      t.qrNonce = null;
      t.waitlistSeq = null;
    }
    return updated;
  }

  EventModel addStaff(String eventId, String email) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final current = events[idx];
    if (!_canManage(actor, current)) throw const ForbiddenException();
    final staffUser = users
        .where((u) =>
            u.email == email.trim().toLowerCase() &&
            u.role == UserRole.staff &&
            u.isActive)
        .firstOrNull;
    if (staffUser == null) {
      throw const NotFoundException(
          "Aucun compte « personnel d'entrée » avec cet e-mail");
    }
    if (current.staffIds.contains(staffUser.id)) return current;
    final updated = EventModel(
      id: current.id,
      clubId: current.clubId,
      organizerId: current.organizerId,
      title: current.title,
      description: current.description,
      location: current.location,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: current.status,
      capacity: current.capacity,
      seatsLeft: current.seatsLeft,
      confirmedCount: current.confirmedCount,
      staffIds: [...current.staffIds, staffUser.id],
    );
    events[idx] = updated;
    return updated;
  }

  EventModel removeStaff(String eventId, String userId) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) throw const NotFoundException('Événement introuvable');
    final current = events[idx];
    if (!_canManage(actor, current)) throw const ForbiddenException();
    final updated = EventModel(
      id: current.id,
      clubId: current.clubId,
      organizerId: current.organizerId,
      title: current.title,
      description: current.description,
      location: current.location,
      startsAt: current.startsAt,
      endsAt: current.endsAt,
      status: current.status,
      capacity: current.capacity,
      seatsLeft: current.seatsLeft,
      confirmedCount: current.confirmedCount,
      staffIds: current.staffIds.where((id) => id != userId).toList(),
    );
    events[idx] = updated;
    return updated;
  }

  EventStats getEventStats(String eventId) {
    final actor = requireUser();
    final event = getEventById(eventId);
    if (!_canManage(actor, event)) throw const ForbiddenException();
    final eventTickets = tickets.where((t) => t.eventId == eventId).toList();
    final confirmedOrUsed = eventTickets
        .where((t) =>
            t.status == TicketStatus.confirmed || t.status == TicketStatus.used)
        .length;
    final eventConfirmed = event.confirmedCount ?? 0;
    final registered =
        confirmedOrUsed > eventConfirmed ? confirmedOrUsed : eventConfirmed;
    final checkedIn = checkIns.where((c) => c.eventId == eventId).length;
    final waitlisted =
        eventTickets.where((t) => t.status == TicketStatus.waitlisted).length;
    final cancelled =
        eventTickets.where((t) => t.status == TicketStatus.cancelled).length;
    final rate = registered == 0 ? 0.0 : ((checkedIn / registered) * 1000).round() / 10;
    return EventStats(
      eventId: eventId,
      capacity: event.capacity,
      registered: registered,
      waitlisted: waitlisted,
      cancelled: cancelled,
      checkedIn: checkedIn,
      attendanceRate: rate,
    );
  }

  FakeTicketRecord registerForEvent(String eventId) {
    final actor = requireUser();
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0 || events[idx].status != EventStatus.published) {
      throw const NotFoundException('Événement introuvable');
    }
    final event = events[idx];
    if (event.endsAt.isBefore(DateTime.now())) {
      throw const ConflictException('Cet événement est terminé', 'EVENT_ENDED');
    }
    final existing = tickets
        .where((t) => t.eventId == eventId && t.userId == actor.id)
        .firstOrNull;
    if (existing != null && existing.status != TicketStatus.cancelled) {
      throw const ConflictException(
          'Vous êtes déjà inscrit à cet événement', 'ALREADY_REGISTERED');
    }

    final eventConfirmed = event.confirmedCount ?? 0;
    final hasSeat = event.capacity == null || eventConfirmed < event.capacity!;
    if (hasSeat) {
      final newConfirmed = eventConfirmed + 1;
      events[idx] = EventModel(
        id: event.id,
        clubId: event.clubId,
        organizerId: event.organizerId,
        title: event.title,
        description: event.description,
        location: event.location,
        startsAt: event.startsAt,
        endsAt: event.endsAt,
        status: event.status,
        capacity: event.capacity,
        seatsLeft:
            event.capacity == null ? null : event.capacity! - newConfirmed,
        confirmedCount: newConfirmed,
        staffIds: event.staffIds,
      );
      if (existing != null) {
        existing.status = TicketStatus.confirmed;
        existing.qrNonce = _nextId('n');
        existing.waitlistSeq = null;
        existing.cancelledAt = null;
        return existing;
      }
      final t = FakeTicketRecord(
        id: _nextId('tkt'),
        eventId: eventId,
        userId: actor.id,
        status: TicketStatus.confirmed,
        createdAt: DateTime.now(),
        qrNonce: _nextId('n'),
      );
      tickets.insert(0, t);
      return t;
    } else {
      final nextWait = (_waitlistCounters[eventId] ?? 0) + 1;
      _waitlistCounters[eventId] = nextWait;
      if (existing != null) {
        existing.status = TicketStatus.waitlisted;
        existing.qrNonce = null;
        existing.waitlistSeq = nextWait;
        existing.cancelledAt = null;
        return existing;
      }
      final t = FakeTicketRecord(
        id: _nextId('tkt'),
        eventId: eventId,
        userId: actor.id,
        status: TicketStatus.waitlisted,
        waitlistSeq: nextWait,
        createdAt: DateTime.now(),
      );
      tickets.insert(0, t);
      return t;
    }
  }

  FakeTicketRecord cancelTicket(String ticketId) {
    final actor = requireUser();
    final t = tickets
        .where((item) => item.id == ticketId && item.userId == actor.id)
        .firstOrNull;
    if (t == null) throw const NotFoundException('Billet introuvable');
    if (t.status != TicketStatus.confirmed &&
        t.status != TicketStatus.waitlisted) {
      throw const ConflictException(
          'Ce billet ne peut plus être annulé', 'NOT_CANCELLABLE');
    }
    final wasConfirmed = t.status == TicketStatus.confirmed;
    t.status = TicketStatus.cancelled;
    t.cancelledAt = DateTime.now();
    t.qrNonce = null;
    t.waitlistSeq = null;

    if (wasConfirmed) {
      final idx = events.indexWhere((e) => e.id == t.eventId);
      if (idx >= 0) {
        final e = events[idx];
        final promoted = tickets
            .where((w) =>
                w.eventId == e.id && w.status == TicketStatus.waitlisted)
            .toList()
          ..sort((a, b) => (a.waitlistSeq ?? 0).compareTo(b.waitlistSeq ?? 0));
        if (promoted.isNotEmpty) {
          final first = promoted.first;
          first.status = TicketStatus.confirmed;
          first.waitlistSeq = null;
          first.qrNonce = _nextId('n');
        } else {
          final curConfirmed = e.confirmedCount ?? 0;
          final newConfirmed = curConfirmed > 0 ? curConfirmed - 1 : 0;
          events[idx] = EventModel(
            id: e.id,
            clubId: e.clubId,
            organizerId: e.organizerId,
            title: e.title,
            description: e.description,
            location: e.location,
            startsAt: e.startsAt,
            endsAt: e.endsAt,
            status: e.status,
            capacity: e.capacity,
            seatsLeft: e.capacity == null ? null : e.capacity! - newConfirmed,
            confirmedCount: newConfirmed,
            staffIds: e.staffIds,
          );
        }
      }
    }
    return t;
  }

  Ticket toTicketEntity(FakeTicketRecord record, {bool includeQr = true}) {
    final event = events.where((e) => e.id == record.eventId).firstOrNull;
    final holder = users.where((u) => u.id == record.userId).firstOrNull;
    return Ticket(
      id: record.id,
      eventId: record.eventId,
      eventTitle: event?.title ?? 'Événement',
      eventLocation: event?.location ?? '',
      eventStartsAt: event?.startsAt,
      eventEndsAt: event?.endsAt,
      eventStatus: event?.status,
      userId: record.userId,
      userName: holder?.name,
      userEmail: holder?.email,
      status: record.status,
      waitlistSeq: record.waitlistSeq,
      qr: includeQr ? record.qr : null,
      usedAt: record.usedAt,
      cancelledAt: record.cancelledAt,
      createdAt: record.createdAt,
    );
  }

  FakeCheckInEntry scanQr(
    String payload, {
    String mode = 'online',
    DateTime? scannedAt,
    String? clientOpId,
    String? expectedEventId,
  }) {
    final actor = requireUser();
    final parts = payload.trim().split('.');
    if (parts.length != 5 || parts[0] != 'EP1') {
      throw const ValidationException('Code QR invalide ou falsifié.');
    }
    final eventId = parts[1];
    final ticketId = parts[2];
    final nonce = parts[3];
    if (expectedEventId != null && expectedEventId != eventId) {
      throw const ConflictException(
          'Ce billet est valable pour un autre événement', 'EVENT_MISMATCH');
    }
    final event = events.where((e) => e.id == eventId).firstOrNull;
    if (event == null) throw const NotFoundException('Billet introuvable');
    if (!_canScan(actor, event)) {
      throw const ForbiddenException(
          "Vous n'êtes pas affecté à l'entrée de cet événement");
    }
    if (event.status != EventStatus.published) {
      throw const ConflictException(
          "L'événement n'est pas actif", 'EVENT_NOT_ACTIVE');
    }
    if (clientOpId != null) {
      final replay = checkIns
          .where((c) => c.staffId == actor.id && c.clientOpId == clientOpId)
          .firstOrNull;
      if (replay != null) return replay;
    }

    final ticket = tickets
        .where((t) => t.id == ticketId && t.eventId == eventId)
        .firstOrNull;
    if (ticket == null) throw const NotFoundException('Billet introuvable');
    if (ticket.status == TicketStatus.used) {
      throw const ConflictException('Billet déjà validé', 'TICKET_ALREADY_USED');
    }
    if (ticket.status != TicketStatus.confirmed) {
      throw const ConflictException(
          "Ce billet n'est pas valide", 'TICKET_NOT_VALID');
    }
    if (ticket.qrNonce != nonce) {
      throw const ConflictException(
          'Ce code QR a été remplacé par un plus récent', 'QR_SUPERSEDED');
    }

    final when = scannedAt ?? DateTime.now();
    ticket.status = TicketStatus.used;
    ticket.usedAt = when;
    final holder = users.where((u) => u.id == ticket.userId).firstOrNull;
    final entry = FakeCheckInEntry(
      id: _nextId('chk'),
      eventId: eventId,
      ticketId: ticketId,
      staffId: actor.id,
      mode: mode,
      scannedAt: when,
      clientOpId: clientOpId,
      holderName: holder?.name ?? 'Participant',
    );
    checkIns.insert(0, entry);
    return entry;
  }
}
