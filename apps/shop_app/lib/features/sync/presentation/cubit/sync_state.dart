import 'package:equatable/equatable.dart';

class SyncState extends Equatable {
  final bool online;
  final int pending;
  final int failed;
  final bool syncing;
  final DateTime? lastSuccess;
  final String? lastError;

  const SyncState({
    this.online = true,
    this.pending = 0,
    this.failed = 0,
    this.syncing = false,
    this.lastSuccess,
    this.lastError,
  });

  // CQ-06: lastError survives unrelated copies (a pending-count tick used
  // to wipe it). Pass clearError:true only on a confirmed success.
  SyncState copyWith({
    bool? online,
    int? pending,
    int? failed,
    bool? syncing,
    DateTime? lastSuccess,
    String? error,
    bool clearError = false,
  }) => SyncState(
    online: online ?? this.online,
    pending: pending ?? this.pending,
    failed: failed ?? this.failed,
    syncing: syncing ?? this.syncing,
    lastSuccess: lastSuccess ?? this.lastSuccess,
    lastError: clearError ? null : (error ?? lastError),
  );

  @override
  List<Object?> get props => [
    online,
    pending,
    failed,
    syncing,
    lastSuccess,
    lastError,
  ];
}
