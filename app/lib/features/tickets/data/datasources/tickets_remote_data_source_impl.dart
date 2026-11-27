import 'package:dio/dio.dart';

import '../../../../core/network/dio_error_mapper.dart';
import '../../../../core/pagination/paged_result.dart';
import '../../domain/entities/ticket.dart';
import '../models/ticket_model.dart';
import 'tickets_remote_data_source.dart';

class TicketsRemoteDataSourceImpl implements TicketsRemoteDataSource {
  TicketsRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<Ticket> registerForEvent(String eventId) {
    return apiCall(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/events/$eventId/tickets');
      return TicketModel.fromJson(
              response.data!['ticket'] as Map<String, dynamic>)
          .toEntity();
    });
  }

  @override
  Future<Ticket> cancelTicket(String ticketId) {
    return apiCall(() async {
      final response =
          await _dio.post<Map<String, dynamic>>('/tickets/$ticketId/cancel');
      return TicketModel.fromJson(
              response.data!['ticket'] as Map<String, dynamic>)
          .toEntity();
    });
  }

  @override
  Future<Ticket> getTicket(String ticketId) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>('/tickets/$ticketId');
      return TicketModel.fromJson(
              response.data!['ticket'] as Map<String, dynamic>)
          .toEntity();
    });
  }

  @override
  Future<PagedResult<Ticket>> getMyTickets({
    TicketStatus? status,
    required int page,
    required int limit,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/tickets/me',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (status != null) 'status': status.name,
        },
      );
      return _parsePaged(response.data!);
    });
  }

  @override
  Future<PagedResult<Ticket>> getEventTickets(
    String eventId, {
    TicketStatus? status,
    required int page,
    required int limit,
  }) {
    return apiCall(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/events/$eventId/tickets',
        queryParameters: {
          'page': page,
          'limit': limit,
          if (status != null) 'status': status.name,
        },
      );
      return _parsePaged(response.data!);
    });
  }

  PagedResult<Ticket> _parsePaged(Map<String, dynamic> body) {
    final items = (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .map((j) => TicketModel.fromJson(j).toEntity())
        .toList();
    final meta = body['meta'] as Map<String, dynamic>;
    final currentPage = meta['page'] as int;
    final totalPages = meta['totalPages'] as int;
    return PagedResult(
      items: items,
      page: currentPage,
      hasMore: currentPage < totalPages,
    );
  }
}
