import 'package:dio/dio.dart';

import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../domain/entities/event.dart';
import '../models/event_model.dart';
import 'events_remote_data_source.dart';

/// Implémentation réelle : /api/v1/events/*
class EventsRemoteDataSourceImpl implements EventsRemoteDataSource {
  EventsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<PagedResult<EventModel>> getEvents({
    required String query,
    required int page,
    required int limit,
    String scope = 'public',
    String? clubId,
    EventStatus? status,
    bool includePast = false,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/events',
        queryParameters: {
          'page': page,
          'limit': limit,
          'scope': scope,
          if (query.isNotEmpty) 'q': query,
          if (clubId != null && clubId.isNotEmpty) 'clubId': clubId,
          if (status != null) 'status': status.name,
          if (includePast) 'includePast': 'true',
        },
      );
      final body = response.data!;
      final items = (body['data'] as List)
          .cast<Map<String, dynamic>>()
          .map(EventModel.fromJson)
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

  @override
  Future<EventModel> getEvent(String id) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>('/events/$id');
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> createEvent({
    required String clubId,
    required String title,
    required String description,
    required String location,
    required DateTime startsAt,
    required DateTime endsAt,
    int? capacity,
  }) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/events',
        data: {
          'clubId': clubId,
          'title': title,
          'description': description,
          'location': location,
          'startsAt': startsAt.toUtc().toIso8601String(),
          'endsAt': endsAt.toUtc().toIso8601String(),
          'capacity': capacity,
        },
      );
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> updateEvent(
    String id, {
    String? title,
    String? description,
    String? location,
    DateTime? startsAt,
    DateTime? endsAt,
    int? capacity,
    bool updateCapacity = false,
  }) {
    return apiCall(() async {
      final payload = <String, dynamic>{
        if (title != null) 'title': title,
        if (description != null) 'description': description,
        if (location != null) 'location': location,
        if (startsAt != null) 'startsAt': startsAt.toUtc().toIso8601String(),
        if (endsAt != null) 'endsAt': endsAt.toUtc().toIso8601String(),
        if (updateCapacity) 'capacity': capacity,
      };
      final response = await _dio.patch<Map<String, dynamic>>(
        '/events/$id',
        data: payload,
      );
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> publishEvent(String id) {
    return apiCall(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/events/$id/publish');
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> cancelEvent(String id) {
    return apiCall(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/events/$id/cancel');
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventStatsModel> getEventStats(String id) {
    return apiCall(() async {
      final response =
          await _dio.get<Map<String, dynamic>>('/events/$id/stats');
      return EventStatsModel.fromJson(
          response.data!['stats'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> addStaff(String eventId, String email) {
    return apiCall(() async {
      final response = await _dio.post<Map<String, dynamic>>(
        '/events/$eventId/staff',
        data: {'email': email},
      );
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }

  @override
  Future<EventModel> removeStaff(String eventId, String userId) {
    return apiCall(() async {
      final response = await _dio.delete<Map<String, dynamic>>(
        '/events/$eventId/staff/$userId',
      );
      return EventModel.fromJson(
          response.data!['event'] as Map<String, dynamic>);
    });
  }
}
