import '../../../../core/pagination/paged_result.dart';
import '../../../../core/result/result.dart';
import '../../../../core/storage/local_prefs.dart';
import '../entities/checkin.dart';

abstract interface class CheckInsRepository {
  Future<Result<ScanSuccessResult>> scanOnline(String payload);

  Future<Result<List<SyncScanItemResult>>> syncOfflineScans(
    String eventId,
    List<OfflineScanEntry> scans,
  );

  Future<Result<PagedResult<CheckInRecord>>> getEventCheckIns(
    String eventId, {
    int page = 1,
    int limit = 20,
  });
}
