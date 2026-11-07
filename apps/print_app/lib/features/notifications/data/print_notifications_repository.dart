import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_notifications/adawy_notifications.dart';
import 'package:dio/dio.dart';

import '../../admin/data/print_admin_repository.dart';
import 'print_notification.dart';

/// NOTIF 2B-2 (pack) / 2B-3 (print) transport  the admin notification
/// inbox is LIVE-READ (PM-ruled architecture difference from shop/group):
/// ONE PostgREST GET + ONE POST to the `mark_notifications_read` RPC. No
/// Drift cache, no realtime stream  load-on-open + pull-to-refresh is
/// the whole freshness story; the unread count rides the fetched rows
/// (read_at is null).
///
/// P4: the transport itself is shared  pack and print carried an exact
/// 27/27 copy-fork, now one [AdawyNotificationsRepository] in adawy_core.
/// This adapter pins the app's identity (company, endpoint, columns, the
/// app's own *AdminUnauthorized mapping, error prefix) and keeps the
/// public class name + constructor signature injection.dart already
/// wires.
class PrintNotificationsRepository implements AdminNotificationsSource {
  final AdawyNotificationsRepository _impl;

  /// PostgREST page bound  the feed is low-volume; the newest 200 rows
  /// are the inbox.
  static const fetchLimit = AdawyNotificationsRepository.fetchLimit;

  PrintNotificationsRepository({
    Dio? dio,
    required Future<String?> Function() tokenProvider,
  }) : _impl = AdawyNotificationsRepository(
         company: CompanyConfig('print'),
         endpoint: '/notifications',
         columns: 'id,company_id,user_id,type,payload,read_at,created_at',
         unauthorized: PrintAdminUnauthorized.new,
         errorContext: 'print-notifications',
         dio: dio,
         tokenProvider: tokenProvider,
       );

  /// The signed-in user's rows, newest first. Throws on any failure  the
  /// app's own unauthorized exception for a dead/non-admin session,
  /// DioException / FormatException otherwise; the cubit maps them to its
  /// failure state.
  @override
  Future<List<PrintNotification>> fetch() => _impl.fetch();

  /// PESSIMISTIC read receipt (shop's repository shape, no cache layer):
  /// the RPC runs FIRST and the caller stamps its local flags only on
  /// success. Returns true when the receipt landed; a failure is silent
  /// (rows stay unread; the next refresh re-attempts).
  @override
  Future<bool> markRead(List<String> ids) => _impl.markRead(ids);
}
