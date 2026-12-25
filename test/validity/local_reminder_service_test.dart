import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prenest/features/reminders/local_reminder_service.dart';
import 'package:prenest/features/reminders/reminder.dart';

void main() {
  late Directory directory;
  late LocalReminderService service;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('prenest-reminders-');
    service = LocalReminderService(directoryProvider: () async => directory);
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('keeps new reminders within the current session', () async {
    final later = Reminder(
      id: 'later',
      title: 'Later reminder',
      scheduledAt: DateTime(2026, 3),
    );
    await service.create(later);
    await service.create(
      Reminder(
        id: 'earlier',
        title: 'Earlier reminder',
        scheduledAt: DateTime(2026, 1),
      ),
    );

    final nextSession = LocalReminderService(
      directoryProvider: () async => directory,
    );
    expect(await nextSession.list(), isEmpty);

    final updated = Reminder(
      id: 'later',
      title: 'Updated reminder',
      scheduledAt: later.scheduledAt,
      note: 'Updated note',
    );
    await service.update(updated);
    expect((await service.list()).last.title, 'Updated reminder');

    await service.delete('earlier');
    expect((await service.list()).map((item) => item.id), ['later']);
  });

  test('preserves reminders saved before session-only mode', () async {
    final savedReminder = Reminder(
      id: 'saved',
      title: 'Saved reminder',
      scheduledAt: DateTime(2026, 1),
    );
    final storage = File(
      '${directory.path}${Platform.pathSeparator}prenest_reminders.json',
    );
    await storage.writeAsString(jsonEncode([savedReminder.toJson()]));

    await service.create(
      Reminder(
        id: 'new',
        title: 'New reminder',
        scheduledAt: DateTime(2026, 2),
      ),
    );

    expect((await service.list()).map((item) => item.id), ['saved', 'new']);
    expect(
      (await LocalReminderService(
        directoryProvider: () async => directory,
      ).list()).map((item) => item.id),
      ['saved'],
    );
  });

  test('rejects duplicate IDs and updates of missing reminders', () async {
    final reminder = Reminder(
      id: 'one',
      title: 'One',
      scheduledAt: DateTime(2026),
    );
    await service.create(reminder);

    await expectLater(service.create(reminder), throwsArgumentError);
    await expectLater(
      service.update(
        Reminder(id: 'missing', title: 'Missing', scheduledAt: DateTime(2026)),
      ),
      throwsStateError,
    );
  });
}
