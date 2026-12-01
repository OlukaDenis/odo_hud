import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/route_point.dart';
import 'package:odo_hud/services/app_job_queue.dart';

void main() {
  group('AppJobQueue', () {
    test('executes queued jobs sequentially in strict FIFO order', () async {
      final queue = AppJobQueue.forTesting();
      final order = <String>[];

      final f1 = queue.enqueueJob(
        type: AppJobType.custom,
        title: 'Job 1',
        runner: () async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          order.add('job-1');
          return 'done-1';
        },
      );
      final f2 = queue.enqueueJob(
        type: AppJobType.custom,
        title: 'Job 2',
        runner: () async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          order.add('job-2');
          return 'done-2';
        },
      );
      final f3 = queue.enqueueJob(
        type: AppJobType.custom,
        title: 'Job 3',
        runner: () async {
          order.add('job-3');
          return 'done-3';
        },
      );

      final results = await Future.wait([f1, f2, f3]);
      expect(results, ['done-1', 'done-2', 'done-3']);
      expect(order, ['job-1', 'job-2', 'job-3']);
      expect(queue.state.isBusy, isFalse);
      expect(queue.state.lastCompleted?.status, AppJobStatus.completed);
      expect(queue.state.lastCompleted?.message, 'done-3');
    });

    test('continues processing subsequent jobs when an earlier job fails',
        () async {
      final queue = AppJobQueue.forTesting();

      final f1 = queue.enqueueJob(
        type: AppJobType.custom,
        title: 'Failing Job',
        runner: () async {
          throw StateError('simulated failure');
        },
      );
      final f2 = queue.enqueueJob(
        type: AppJobType.custom,
        title: 'Recovery Job',
        runner: () async => 'recovered',
      );

      await expectLater(f1, throwsA(isA<StateError>()));
      expect(await f2, 'recovered');
      expect(queue.state.lastCompleted?.status, AppJobStatus.completed);
    });

    test('round-trips TripRecord CSV encoding & parsing inside background isolates',
        () async {
      final trip = TripRecord()
        ..title = 'Evening Highway Run, Stage 1'
        ..rideMode = 'motorbike'
        ..startTime = DateTime.utc(2026, 6, 15, 17, 30, 0)
        ..endTime = DateTime.utc(2026, 6, 15, 18, 5, 0)
        ..distanceKm = 42.75
        ..durationSeconds = 2100
        ..movingDurationSeconds = 1980
        ..pauseDurationSeconds = 120
        ..avgSpeedKmh = 77.73
        ..topSpeedKmh = 138.4
        ..isCompleted = true;

      trip.events = [
        TripEvent(
          type: 'start',
          timestamp: DateTime.utc(2026, 6, 15, 17, 30, 0),
          distanceKm: 0.0,
          latitude: -1.2921,
          longitude: 36.8219,
          address: 'Kenyatta Ave, Nairobi',
        ),
        TripEvent(
          type: 'stop',
          timestamp: DateTime.utc(2026, 6, 15, 18, 5, 0),
          distanceKm: 42.75,
          latitude: -1.1635,
          longitude: 36.9581,
          address: 'Thika Road, Ruiru',
        ),
      ];
      trip.routePoints = [
        RoutePoint(
          latitude: -1.2921,
          longitude: 36.8219,
          speedKmh: 48.0,
          timestampMs: DateTime.utc(2026, 6, 15, 17, 30, 0).millisecondsSinceEpoch,
          segmentIndex: 0,
        ),
      ];

      final csv = await AppJobQueue.encodeTripsInBackground([trip]);
      expect(csv, contains('Evening Highway Run, Stage 1'));
      expect(csv, contains('motorbike'));

      final parsed = await AppJobQueue.parseCsvInBackground(csv);
      expect(parsed.length, 1);
      final restored = parsed.first;
      expect(restored.title, trip.title);
      expect(restored.rideMode, 'motorbike');
      expect(restored.distanceKm, closeTo(42.75, 0.001));
      expect(restored.events.length, 2);
      expect(restored.events.first.address, 'Kenyatta Ave, Nairobi');
      expect(restored.routePoints.length, 1);
    });
  });
}
