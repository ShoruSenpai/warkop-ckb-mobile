import 'dart:convert';

class LocalHistoryRecord {
  const LocalHistoryRecord({
    required this.localId,
    required this.ownerUserId,
    required this.resourceType,
    required this.payload,
    required this.syncState,
    required this.updatedAt,
    this.serverId,
    this.outboxId,
  });

  final String localId;
  final String ownerUserId;
  final String resourceType;
  final String? serverId;
  final String? outboxId;
  final Map<String, Object?> payload;
  final HistorySyncState syncState;
  final DateTime updatedAt;

  factory LocalHistoryRecord.fromMap(Map<String, Object?> map) =>
      LocalHistoryRecord(
        localId: map['local_id']! as String,
        ownerUserId: map['owner_user_id']! as String,
        resourceType: map['resource_type']! as String,
        serverId: map['server_id'] as String?,
        outboxId: map['outbox_id'] as String?,
        payload: Map<String, Object?>.from(
          jsonDecode(map['payload_json']! as String) as Map,
        ),
        syncState: map['sync_state'] == 'pending'
            ? HistorySyncState.pending
            : HistorySyncState.synced,
        updatedAt: DateTime.parse(map['updated_at']! as String),
      );
}

enum HistorySyncState { pending, synced }

class ServerHistoryRecord {
  const ServerHistoryRecord({required this.serverId, required this.payload});

  final String serverId;
  final Map<String, Object?> payload;
}
