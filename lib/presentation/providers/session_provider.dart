import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/attendance_session.dart';
import '../../domain/entities/roster_entry.dart';
import '../../domain/entities/session_record.dart';
import 'repository_providers.dart';

final sessionProvider = FutureProvider.autoDispose
    .family<AttendanceSession, String>((ref, sessionId) {
      return ref.watch(sessionRepositoryProvider).getSession(sessionId);
    });

final sessionRecordsProvider = FutureProvider.autoDispose
    .family<List<SessionRecord>, String>((ref, sessionId) {
      return ref.watch(sessionRepositoryProvider).getSessionRecords(sessionId);
    });

final sessionRosterProvider = FutureProvider.autoDispose
    .family<List<RosterEntry>, String>((ref, sessionId) {
      return ref.watch(sessionRepositoryProvider).getSessionRoster(sessionId);
    });
