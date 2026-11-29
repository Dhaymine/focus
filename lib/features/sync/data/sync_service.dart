import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase/supabase.dart';

import '../domain/sync_models.dart';
import 'sync_store.dart';

/// One synchronization round: pull newer rows, then push local changes.
/// Newer wins by `updated_at`; deletions travel as tombstones.
class SyncService {
  SyncService({required this.client, required this.store, required this.prefs});

  final SupabaseClient client;
  final SyncStore store;
  final SharedPreferences prefs;

  static const _margin = Duration(minutes: 5);
  static const _page = 500;
  static const _chunk = 200;

  Future<SyncSummary> run() async {
    final uid = client.auth.currentUser?.id;
    if (uid == null) throw StateError('not signed in');

    final started = DateTime.now();
    final pullKey = 'sync_last_pull_$uid';
    final pushKey = 'sync_last_push_$uid';
    final markKey = 'sync_sess_mark_$uid';
    final lastPull = prefs.getInt(pullKey);
    final lastPush = prefs.getInt(pushKey);
    final mark = prefs.getInt(markKey) ?? 0;

    DateTime? back(int? ms) => ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms).subtract(_margin);
    final pullSince = back(lastPull);
    final pushSince = back(lastPush);

    // ---- pull
    final remoteCats = await _fetchAll('categories', 'updated_at', pullSince);
    final remoteTasks = await _fetchAll('tasks', 'updated_at', pullSince);
    final remoteCds = await _fetchAll('countdowns', 'updated_at', pullSince);
    final remoteSessions =
        await _fetchAll('timer_sessions', 'created_at', pullSince);

    final appliedCats = await store.applyCategories(remoteCats);
    final appliedTasks = await store.applyTasks(remoteTasks);
    final appliedCds = await store.applyCountdowns(remoteCds);

    // ---- collect local changes (rows just received are not sent back)
    final outCats = (await store.exportCategories(pushSince))
        .where((r) => !appliedCats.contains(r['id']))
        .toList();
    final outTasks = (await store.exportTasks(pushSince))
        .where((r) => !appliedTasks.contains(r['id']))
        .toList();
    final outCds = (await store.exportCountdowns(pushSince))
        .where((r) => !appliedCds.contains(r['id']))
        .toList();
    final outSessions = await store.exportSessions(mark);

    final addedSessions = await store.applySessions(remoteSessions);

    // ---- push
    await _upsert('categories', outCats, uid);
    await _upsert('tasks', outTasks, uid);
    await _upsert('countdowns', outCds, uid);
    await _upsert(
      'timer_sessions',
      [for (final s in outSessions) s.row],
      uid,
      ignoreDuplicates: true,
    );

    await prefs.setInt(pullKey, started.millisecondsSinceEpoch);
    await prefs.setInt(pushKey, started.millisecondsSinceEpoch);
    if (outSessions.isNotEmpty) {
      await prefs.setInt(markKey, outSessions.last.localId);
    }

    return SyncSummary(
      pulled: appliedCats.length +
          appliedTasks.length +
          appliedCds.length +
          addedSessions,
      pushed: outCats.length +
          outTasks.length +
          outCds.length +
          outSessions.length,
    );
  }

  Future<List<JsonMap>> _fetchAll(
      String table, String column, DateTime? since) async {
    final out = <JsonMap>[];
    var from = 0;
    while (true) {
      final base = client.from(table).select();
      final filtered = since == null
          ? base
          : base.gt(column, since.toUtc().toIso8601String());
      final res = await filtered
          .order(column, ascending: true)
          .order('id', ascending: true)
          .range(from, from + _page - 1);
      out.addAll(res);
      if (res.length < _page) break;
      from += _page;
    }
    return out;
  }

  Future<void> _upsert(
    String table,
    List<JsonMap> rows,
    String uid, {
    bool ignoreDuplicates = false,
  }) async {
    for (var i = 0; i < rows.length; i += _chunk) {
      final chunk = [
        for (final r in rows.skip(i).take(_chunk)) {...r, 'user_id': uid},
      ];
      await client.from(table).upsert(
            chunk,
            onConflict: 'user_id,id',
            ignoreDuplicates: ignoreDuplicates,
          );
    }
  }
}
