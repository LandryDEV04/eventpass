import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/fake/fake_campus_store.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/guard_result.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/local_prefs.dart';
import '../../domain/entities/checkin.dart';
import '../../domain/repositories/checkins_repository.dart';

abstract interface class CheckInsRemoteDataSource {
  Future<ScanSuccessResult> scanOnline(String payload);
  Future<List<SyncScanItemResult>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  );
  Future<PagedResult<CheckInRecord>> getEventCheckIns(
    String eventId, {
    required int page,
    required int limit,
  });
}

class CheckInsRemoteDataSourceImpl implements CheckInsRemoteDataSource {
  CheckInsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<ScanSuccessResult> scanOnline(String payload) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/checkins',
        data: {'payload': payload},
      );
      final data = response.data!;
      final c = data['checkIn'] as Map<String, dynamic>;
      final holder = data['holder'] as Map<String, dynamic>?;
      final holderName = holder?['name'] as String?;
      return ScanSuccessResult(
        checkIn: _parseCheckIn(c, holderName: holderName),
        holderName: holderName,
      );
    });
  }

  @override
  Future<List<SyncScanItemResult>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  ) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/events/$eventId/checkins/sync',
        data: {
          'scans': scans
              .map((s) => {
                    'clientOpId': s.clientOpId,
                    'payload': s.payload,
                    'scannedAt': s.scannedAt.toUtc().toIso8601String(),
                  })
              .toList(),
        },
      );
      final results = (response.data!['results'] as List)
          .cast<Map<String, dynamic>>()
          .map((r) => SyncScanItemResult(
                clientOpId: r['clientOpId'] as String,
                status: r['status'] as String,
                code: r['code'] as String?,
                message: r['message'] as String?,
              ))
          .toList();
      return results;
    });
  }

  @override
  Future<PagedResult<CheckInRecord>> getEventCheckIns(
    String eventId, {
    required int page,
    required int limit,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/events/$eventId/checkins',
        queryParameters: {'page': page, 'limit': limit},
      );
      final body = response.data!;
      final items = (body['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(_parseCheckIn)
          .toList();
      final meta = body['meta'] as Map<String, dynamic>;
      final currentPage = meta['page'] as int;
      final totalPages = meta['totalPages'] as int;
      return PagedResult(
        items: items,
        page: currentPage,
        hasMore: currentPage < totalPages,
      );
    });
  }

  CheckInRecord _parseCheckIn(Map<String, dynamic> c, {String? holderName}) =>
      CheckInRecord(
        id: c['id'] as String,
        eventId: c['event'] as String,
        ticketId: c['ticket'] as String,
        staffId: c['staff'] as String,
        mode: c['mode'] as String,
        scannedAt: DateTime.parse(c['scannedAt'] as String).toLocal(),
        clientOpId: c['clientOpId'] as String?,
        holderName: holderName,
      );
}

class FakeCheckInsRemoteDataSource implements CheckInsRemoteDataSource {
  FakeCheckInsRemoteDataSource(this._store);

  final FakeCampusStore _store;

  @override
  Future<ScanSuccessResult> scanOnline(String payload) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final c = _store.scanQr(payload, mode: 'online');
    return ScanSuccessResult(
      checkIn: CheckInRecord(
        id: c.id,
        eventId: c.eventId,
        ticketId: c.ticketId,
        staffId: c.staffId,
        mode: c.mode,
        scannedAt: c.scannedAt,
        clientOpId: c.clientOpId,
        holderName: c.holderName,
      ),
      holderName: c.holderName,
    );
  }

  @override
  Future<List<SyncScanItemResult>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final actor = _store.requireUser();
    final results = <SyncScanItemResult>[];
    for (final scan in scans) {
      try {
        final already = _store.checkIns.any(
          (c) => c.staffId == actor.id && c.clientOpId == scan.clientOpId,
        );
        _store.scanQr(
          scan.payload,
          mode: 'offline',
          scannedAt: scan.scannedAt,
          clientOpId: scan.clientOpId,
          expectedEventId: eventId,
        );
        results.add(SyncScanItemResult(
          clientOpId: scan.clientOpId,
          status: already ? 'already_synced' : 'accepted',
        ));
      } on ConflictException catch (e) {
        results.add(SyncScanItemResult(
          clientOpId: scan.clientOpId,
          status: 'rejected',
          code: e.code,
          message: e.message,
        ));
      } on AppException catch (e) {
        results.add(SyncScanItemResult(
          clientOpId: scan.clientOpId,
          status: 'rejected',
          message: e.message ?? 'Scan rejeté',
        ));
      }
    }
    return results;
  }

  @override
  Future<PagedResult<CheckInRecord>> getEventCheckIns(
    String eventId, {
    required int page,
    required int limit,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final filtered = _store.checkIns
        .where((c) => c.eventId == eventId)
        .map((c) => CheckInRecord(
              id: c.id,
              eventId: c.eventId,
              ticketId: c.ticketId,
              staffId: c.staffId,
              mode: c.mode,
              scannedAt: c.scannedAt,
              clientOpId: c.clientOpId,
              holderName: c.holderName,
            ))
        .toList();
    final start = (page - 1) * limit;
    final items = filtered.skip(start).take(limit).toList();
    return PagedResult(
      items: items,
      page: page,
      hasMore: start + items.length < filtered.length,
    );
  }
}

class CheckInsRepositoryImpl implements CheckInsRepository {
  const CheckInsRepositoryImpl(this._remote);

  final CheckInsRemoteDataSource _remote;

  @override
  Future<Result<ScanSuccessResult>> scanOnline(String payload) =>
      guardResult(() => _remote.scanOnline(payload));

  @override
  Future<Result<List<SyncScanItemResult>>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  ) =>
      guardResult(() => _remote.syncOfflineScans(eventId, scans));

  @override
  Future<Result<PagedResult<CheckInRecord>>> getEventCheckIns(
    String eventId, {
    int page = 1,
    int limit = 20,
  }) =>
      guardResult(
          () => _remote.getEventCheckIns(eventId, page: page, limit: limit));
}
