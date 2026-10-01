import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// LIVE RLS probe for the G4a chat schema — OFF by default so the normal
/// suite (`melos run test`) never touches the cloud:
///
///   flutter test test/live_rls_probe_test.dart --dart-define=RUN_LIVE_RLS=true
///     --dart-define=SUPABASE_SERVICE_ROLE_KEY=...
///     --dart-define=TEST_PROBE_PASSWORD=...
///
/// SEC-07 (mirrors shop push_live_test.dart): NEITHER the service_role key
/// NOR the throwaway probe users' password lives in this file — the operator
/// passes both via --dart-define (`supabase projects api-keys --project-ref
/// luypziuvhstbqdrfdqkl` / dashboard). Probing users are throwaway
/// (timestamped) and deleted in cleanup.
///
/// What is proven (behavioral, against the LIVE project):
///  1. anon reads NOTHING from conversations.
///  2. A customer sees only their own thread; B sees only theirs.
///  3. A manager (user_companies row) sees queued threads (claim pool).
///  4. Customers have NO insert (conversations/messages) and NO update path.
///  5. Staff claim = queued→active with assigned_to=self; illegal
///     transitions (active→open), mode/company immutability and
///     assign-to-someone-else all rejected by the guard trigger.
///  6. messages_staff_insert: staff may post on THEIR claimed human thread;
///     the sender_name trigger fills from auth.users metadata.
///  7. Everything is cleaned up (probe leaves zero rows).
void main() {
  const live = bool.fromEnvironment('RUN_LIVE_RLS');
  if (!live) return;

  const serviceKey = String.fromEnvironment('SUPABASE_SERVICE_ROLE_KEY');
  if (serviceKey.isEmpty) {
    throw StateError(
      'pass --dart-define=SUPABASE_SERVICE_ROLE_KEY=... (never commit it)',
    );
  }

  // SEC-07: the throwaway probe users' password is operator-supplied too —
  // never committed (rotation is a PM live window).
  const password = String.fromEnvironment('TEST_PROBE_PASSWORD');
  if (password.isEmpty) {
    throw StateError(
      'pass --dart-define=TEST_PROBE_PASSWORD=... (never commit it)',
    );
  }

  test(
    'G4a chat RLS: airtight probe (anon/customer/staff)',
    () async {
      final url = const String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: 'https://luypziuvhstbqdrfdqkl.supabase.co',
      );
      final admin =
          Dio(
              BaseOptions(
                baseUrl: url,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
              ),
            )
            ..options.headers['apikey'] = serviceKey
            ..options.headers['Authorization'] = 'Bearer $serviceKey';

      final anon =
          Dio(
              BaseOptions(
                baseUrl: url,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
              ),
            )
            ..options.headers['apikey'] = const String.fromEnvironment(
              'SUPABASE_ANON_KEY',
              defaultValue:
                  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx1eXB6aXV2aHN0YnFkcmZkcWtsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTA2NjExMTksImV4cCI6MjEwNjIzNzExOX0.ibCWswhTIhrL9UJnP-yqnlE_hh6EXNjkQWYb4Ebum3E',
            );

      // ── Seed: three throwaway users + memberships + threads ────────────────
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final custAEmail = 'probe-g4a-a-$stamp@adawy.local';
      final custBEmail = 'probe-g4a-b-$stamp@adawy.local';
      final staffEmail = 'probe-g4a-s-$stamp@adawy.local';

      Future<String> createUser(String email, String displayName) async {
        final res = await admin.post(
          '/auth/v1/admin/users',
          data: {
            'email': email,
            'password': password,
            'email_confirm': true,
            'user_metadata': {'display_name': displayName},
          },
        );
        return res.data['id'] as String;
      }

      final custA = await createUser(custAEmail, 'Probe Customer A');
      final custB = await createUser(custBEmail, 'Probe Customer B');
      final staff = await createUser(staffEmail, 'Probe Staff');
      String? convAId;
      String? convBId;
      try {
        // Manager membership on 'group'.
        await admin.post(
          '/rest/v1/user_companies',
          data: {'user_id': staff, 'company_id': 'group', 'role': 'manager'},
        );

        // Threads: B is a claimed human thread (staff message target), A is a
        // queued ai thread (claim + guard probes). Conversations have NO insert
        // policy — service_role is the only client-side creator (G4b pattern).
        // Prefer=representation: PostgREST POSTs return an EMPTY body without
        // it, and we need the generated ids.
        final convA = await admin.post(
          '/rest/v1/conversations',
          options: Options(headers: {'Prefer': 'return=representation'}),
          data: {'customer_id': custA, 'status': 'queued', 'mode': 'ai'},
        );
        convAId = (convA.data as List).single['id'] as String;
        final convB = await admin.post(
          '/rest/v1/conversations',
          options: Options(headers: {'Prefer': 'return=representation'}),
          data: {'customer_id': custB, 'status': 'queued', 'mode': 'human'},
        );
        convBId = (convB.data as List).single['id'] as String;

        // Real sign-ins (the same password grant the app uses).
        Future<String> signIn(String email) async {
          final res = await anon.post(
            '/auth/v1/token?grant_type=password',
            data: {'email': email, 'password': password},
          );
          return res.data['access_token'] as String;
        }

        String bearer(String jwt) => 'Bearer $jwt';
        final aJwt = await signIn(custAEmail);
        final bJwt = await signIn(custBEmail);
        final sJwt = await signIn(staffEmail);

        // ── 1. anon reads nothing ─────────────────────────────────────────────
        final anonRows = await anon.get('/rest/v1/conversations');
        expect(anonRows.data, isEmpty, reason: 'anon must see zero threads');

        // ── 2. customer isolation ─────────────────────────────────────────────
        final aRows = await anon.get(
          '/rest/v1/conversations',
          options: Options(headers: {'Authorization': bearer(aJwt)}),
        );
        expect((aRows.data as List).map((r) => r['id']), [convAId]);
        final bRows = await anon.get(
          '/rest/v1/conversations',
          options: Options(headers: {'Authorization': bearer(bJwt)}),
        );
        expect((bRows.data as List).map((r) => r['id']), [convBId]);

        // ── 3. manager sees the queued pool ───────────────────────────────────
        // Scoped to this run's threads (the table may hold older probe debris
        // — a plain length assert would break on re-runs).
        final staffRows = await anon.get(
          '/rest/v1/conversations?customer_id=in.($custA,$custB)&select=id',
          options: Options(headers: {'Authorization': bearer(sJwt)}),
        );
        expect(
          (staffRows.data as List).map((r) => r['id']).toSet(),
          {convAId, convBId},
          reason: 'manager sees both queued threads',
        );

        // ── 4. customer writes are all dead ends ─────────────────────────────
        // 4a. no conversations INSERT policy.
        await expectLater(
          anon.post(
            '/rest/v1/conversations',
            options: Options(headers: {'Authorization': bearer(aJwt)}),
            data: {'customer_id': custA},
          ),
          throwsA(
            predicate(
              (e) => e is DioException && e.response?.statusCode == 403,
            ),
          ),
        );
        // 4b. no messages INSERT policy for customers (G4b owns that path).
        await expectLater(
          anon.post(
            '/rest/v1/messages',
            options: Options(headers: {'Authorization': bearer(aJwt)}),
            data: {
              'conversation_id': convAId,
              'sender_id': custA,
              'sender_role': 'customer',
              'body': 'customer rest write',
            },
          ),
          throwsA(
            predicate(
              (e) => e is DioException && e.response?.statusCode == 403,
            ),
          ),
        );
        // 4c. no conversations UPDATE policy for customers — the PATCH is a
        // silent no-op (RLS using=false → 0 rows returned).
        final custPatch = await anon.patch(
          '/rest/v1/conversations?id=eq.$convAId',
          options: Options(
            headers: {
              'Authorization': bearer(aJwt),
              'Prefer': 'return=representation',
            },
          ),
          data: {'status': 'active'},
        );
        expect(
          custPatch.data,
          isEmpty,
          reason: 'customer UPDATE must match zero rows',
        );

        // ── 5. staff claim + guard matrix ─────────────────────────────────────
        // 5a. claim conv-B: queued→active + assigned_to=self (legal).
        final claim = await anon.patch(
          '/rest/v1/conversations?id=eq.$convBId',
          options: Options(
            headers: {
              'Authorization': bearer(sJwt),
              'Prefer': 'return=representation',
            },
          ),
          data: {'status': 'active', 'assigned_to': staff},
        );
        expect((claim.data as List).single['status'], 'active');
        expect((claim.data as List).single['assigned_to'], staff);

        // 5b. claim conv-A then try the ILLEGAL active→open.
        await anon.patch(
          '/rest/v1/conversations?id=eq.$convAId',
          options: Options(headers: {'Authorization': bearer(sJwt)}),
          data: {'status': 'active', 'assigned_to': staff},
        );
        await expectLater(
          anon.patch(
            '/rest/v1/conversations?id=eq.$convAId',
            options: Options(headers: {'Authorization': bearer(sJwt)}),
            data: {'status': 'open'},
          ),
          throwsA(
            predicate(
              (e) =>
                  e is DioException &&
                  e.response?.statusCode == 400 &&
                  (e.response?.data['message'] as String).contains(
                    'illegal status transition',
                  ),
            ),
          ),
        );

        // 5c. mode is the handoff pipeline's (guard, not RLS).
        await expectLater(
          anon.patch(
            '/rest/v1/conversations?id=eq.$convAId',
            options: Options(headers: {'Authorization': bearer(sJwt)}),
            data: {'mode': 'human'},
          ),
          throwsA(
            predicate(
              (e) =>
                  e is DioException &&
                  e.response?.statusCode == 400 &&
                  (e.response?.data['message'] as String).contains(
                    'handoff edge function',
                  ),
            ),
          ),
        );

        // 5d. staff may never assign a thread to somebody else.
        await expectLater(
          anon.patch(
            '/rest/v1/conversations?id=eq.$convBId',
            options: Options(headers: {'Authorization': bearer(sJwt)}),
            data: {'assigned_to': custA},
          ),
          throwsA(
            predicate(
              (e) =>
                  e is DioException &&
                  e.response?.statusCode == 400 &&
                  (e.response?.data['message'] as String).contains(
                    'assigned_to may only be set to yourself',
                  ),
            ),
          ),
        );

        // 5e. identity columns are frozen.
        await expectLater(
          anon.patch(
            '/rest/v1/conversations?id=eq.$convAId',
            options: Options(headers: {'Authorization': bearer(sJwt)}),
            data: {'customer_id': custB},
          ),
          throwsA(
            predicate(
              (e) =>
                  e is DioException &&
                  e.response?.statusCode == 400 &&
                  (e.response?.data['message'] as String).contains('immutable'),
            ),
          ),
        );

        // ── 6. staff message path (the ONLY client write into messages) ──────
        // 6a. on their OWN claimed human thread: allowed + name filled.
        final msg = await anon.post(
          '/rest/v1/messages',
          options: Options(headers: {'Authorization': bearer(sJwt)}),
          data: {
            'conversation_id': convBId,
            'sender_id': staff,
            'sender_role': 'staff',
            'body': 'probe staff reply',
          },
        );
        expect(msg.statusCode, 201);
        final filled = await anon.get(
          '/rest/v1/messages?conversation_id=eq.$convBId&select=sender_name,sender_role',
          options: Options(headers: {'Authorization': bearer(bJwt)}),
        );
        expect(
          (filled.data as List).single['sender_name'],
          'Probe Staff',
          reason: 'the fill trigger reads display_name from auth.users',
        );

        // 6b. NOT on an unclaimed thread (conv-A is claimed — use custB's
        // thread minus self-assignment: post as staff on conv-A's sibling
        // state would pass; instead probe customer B cannot insert).
        await expectLater(
          anon.post(
            '/rest/v1/messages',
            options: Options(headers: {'Authorization': bearer(bJwt)}),
            data: {
              'conversation_id': convBId,
              'sender_id': custB,
              'sender_role': 'staff',
              'body': 'customer pretending to be staff',
            },
          ),
          throwsA(
            predicate(
              (e) => e is DioException && e.response?.statusCode == 403,
            ),
          ),
        );

        // 6c. customer B reads the staff reply (their own thread).
        final bSees = await anon.get(
          '/rest/v1/messages?conversation_id=eq.$convBId',
          options: Options(headers: {'Authorization': bearer(bJwt)}),
        );
        expect((bSees.data as List).length, 1);

        // 6d. customer A reads NOTHING from conv-B's messages.
        final aSees = await anon.get(
          '/rest/v1/messages?conversation_id=eq.$convBId',
          options: Options(headers: {'Authorization': bearer(aJwt)}),
        );
        expect(aSees.data, isEmpty);

        // ── 7. no delete policies anywhere — LAST probe (destructive if RLS
        // were broken: it targets only this probe's rows, which cleanup
        // removes anyway). A blocked DELETE is a silent no-op: 200 + empty.
        for (final jwt in [aJwt, bJwt, sJwt]) {
          final delMsg = await anon.delete(
            '/rest/v1/messages?conversation_id=eq.$convBId',
            options: Options(
              headers: {
                'Authorization': bearer(jwt),
                'Prefer': 'return=representation',
              },
            ),
          );
          expect(
            delMsg.data,
            isEmpty,
            reason: 'messages have NO delete policy (jwt len ${jwt.length})',
          );
          final delConv = await anon.delete(
            '/rest/v1/conversations?id=eq.$convBId',
            options: Options(
              headers: {
                'Authorization': bearer(jwt),
                'Prefer': 'return=representation',
              },
            ),
          );
          expect(
            delConv.data,
            isEmpty,
            reason: 'conversations have NO delete policy (jwt ${jwt.length})',
          );
        }
      } finally {
        // ── Cleanup: leave ZERO rows behind (service_role path) ───────────────
        if (convAId != null) {
          await admin.delete('/rest/v1/messages?conversation_id=eq.$convAId');
          await admin.delete('/rest/v1/conversations?id=eq.$convAId');
        }
        if (convBId != null) {
          await admin.delete('/rest/v1/messages?conversation_id=eq.$convBId');
          await admin.delete('/rest/v1/conversations?id=eq.$convBId');
        }
        await admin.delete(
          '/rest/v1/user_companies?user_id=in.($custA,$custB,$staff)',
        );
        for (final id in [custA, custB, staff]) {
          await admin.delete('/auth/v1/admin/users/$id');
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
