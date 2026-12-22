import 'package:drift/drift.dart' show LazyDatabase, TableUpdate;
import 'package:drift/native.dart';
import 'package:el_patron/data/database.dart';
import 'package:el_patron/data/routine_repository.dart';
import 'package:el_patron/data/settings_repository.dart';
import 'package:el_patron/data/task_repository.dart';
import 'package:el_patron/domain/language.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/task.dart';
import 'package:el_patron/screens/entry_screen.dart';
import 'package:el_patron/screens/home_screen.dart';
import 'package:el_patron/screens/routine_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/harness.dart';
import 'signed_in_app.dart';

const spanish = Locale('es', 'MX');
const workdays = {1, 2, 3, 4, 5};
const workHours = Window(ClockTime(8, 0), ClockTime(16, 0));
const evenings = Schedule(
  weekdays: workdays,
  frequency: ExactTimes([ClockTime(18, 0)]),
);
const hourly = Schedule(weekdays: {}, frequency: Every(60));

Task task(String id, String name, [Schedule? usual]) => Task(
  id: id,
  name: name,
  type: TaskType.other,
  closing: Closing.optionalNote,
  usualSchedule: usual,
);

final gym = task('gym', 'Gimnasio', evenings);
final reading = task('reading', 'Lectura');
final work = task(
  'work',
  'Oficina',
  const Schedule(weekdays: workdays, frequency: Block(workHours)),
);

final gymEntry = RoutineEntry(id: 'e-gym', task: gym);
final workEntry = RoutineEntry(id: 'e-work', task: work);
final readingAtWork = RoutineEntry(
  id: 'e-reading',
  task: reading,
  blockEntryId: 'e-work',
  ownSchedule: hourly,
);

/// The routine 'Semana' with these [entries].
Routine week([List<RoutineEntry> entries = const []]) =>
    Routine(id: 'week', name: 'Semana', entries: entries);

void main() {
  setUpAll(loadTitleFont);

  late AppDatabase db;
  late TaskRepository tasks;
  late RoutineRepository routines;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    // Tuesday.
    now = DateTime(2026, 12, 15, 11, 5);
    routines = RoutineRepository(db, now: () => now);
  });
  tearDown(() => db.close());

  Future<void> close(WidgetTester tester) async {
    // Closing the streams of the database takes one more frame.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  /// Runs the app on a system with the language of [locale], in windows of
  /// these [sizes] and text scales: a common one, and the narrowest one with
  /// the largest text. The tasks of the
  /// [saved] routines are in the library, with those in [library].
  void testInApp(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    Locale locale = spanish,
    List<Task> library = const [],
    List<Routine> saved = const [],
    bool playing = false,
    DateTime? at,
    List<(Size, double)> sizes = const [
      (Size(390, 844), 1.0),
      (Size(320, 568), 2.0),
    ],
  }) {
    for (final (size, textScale) in sizes) {
      testWidgets('$name, at ${size.width} px and $textScale text', (
        tester,
      ) async {
        setView(tester, size: size, textScale: textScale);
        tester.platformDispatcher.localesTestValue = [locale];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final semantics = tester.ensureSemantics();
        now = at ?? now;
        await tester.runAsync(() async {
          for (final task in library) {
            await tasks.save(task);
          }
          for (final routine in saved) {
            for (final entry in routine.entries) {
              await tasks.save(entry.task);
            }
            await routines.save(routine);
          }
          if (playing) await routines.play(saved.first.id);
        });
        await tester.pumpWidget(signedInApp(db, now: () => now));
        await tester.pumpAndSettle();
        await body(tester);
        semantics.dispose();
        await close(tester);
      });
    }
  }

  Future<void> tapOnly(WidgetTester tester, Finder finder) async {
    expect(finder, findsOneWidget);
    await tapOn(tester, finder);
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOnly(tester, find.text(text));
  Future<void> tapCalled(WidgetTester tester, String name) =>
      tapOnly(tester, find.bySemanticsLabel(name));
  Future<void> tapInDialog(WidgetTester tester, String text) => tapOnly(
    tester,
    find.descendant(of: find.byType(ShadDialog), matching: find.text(text)),
  );

  /// Brings the task called [name] of the library into view. The list only
  /// builds what is near the window.
  Future<void> findTask(WidgetTester tester, String name) async {
    await tester.scrollUntilVisible(
      find.text(name),
      100,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('library')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> goTo(WidgetTester tester, String section) =>
      tapOn(tester, find.byKey(ValueKey('go to $section')));
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Opens the entry of [task] in the first routine.
  Future<void> openEntry(WidgetTester tester, String task) async {
    await goTo(tester, 'routines');
    await tapText(tester, 'Semana');
    await tapText(tester, task);
  }

  void expectTexts(Iterable<String> texts) {
    for (final text in texts) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  }

  /// Changes the data behind the app's back.
  Future<void> behind(
    WidgetTester tester,
    Future<void> Function() change,
  ) async {
    await tester.runAsync(change);
    await tester.pumpAndSettle();
  }

  /// Makes every change of [table] fail from now on.
  Future<void> refuse(WidgetTester tester, String change, String table) =>
      tester.runAsync(
        () => db.customStatement(
          'CREATE TRIGGER "$change $table" BEFORE $change ON $table '
          "BEGIN SELECT RAISE(FAIL, 'disk full'); END",
        ),
      );

  /// Looks for the toast with [failure], and waits until it is gone.
  Future<void> expectFailure(WidgetTester tester, String failure) async {
    expectTexts([failure, 'No se perdió nada. Inténtalo de nuevo.']);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  }

  testInApp('the whole path in Spanish', library: [gym], (tester) async {
    expectTexts([
      'Ninguna rutina está activa',
      'El patrón está callado',
      'Y no le gusta. Activa una rutina y aquí verás sus tareas del día.',
    ]);
    await expectReachableControls(tester);
    await tapText(tester, 'Elegir una rutina');
    expectTexts([
      'El patrón quiere un plan',
      'Una rutina es el plan de toda tu semana: qué tareas y a qué hora. Haz '
          'una para el trabajo y otra para las vacaciones.',
    ]);
    await tapText(tester, 'Crear una rutina');
    expectTexts(['Ponle un nombre a tu rutina']);
    await type(tester, 'Nombre', 'Semana');
    await tapText(tester, 'Crear');

    expectTexts([
      'Semana',
      'Aún no hay nada planeado',
      'Agrega las tareas de tu semana. Un bloque de tiempo, como Trabajo de '
          '08:00 a 16:00, puede tener otras tareas dentro.',
    ]);
    await expectReachableControls(tester);
    await tapText(tester, 'Agregar una tarea');
    expectTexts(['Nueva tarea', 'Tu biblioteca', 'Banco de tareas']);
    await tapText(tester, 'Gimnasio');
    expectTexts([
      'Gimnasio en Semana',
      'El horario habitual',
      'Sigue los cambios que le hagas en otros lugares.',
    ]);
    await tapText(tester, 'Guardar');
    expectTexts(['Gimnasio', 'Lun a vie, 18:00']);

    await tapText(tester, 'Activar');
    expectTexts(['Activar Semana', '¿Por cuánto tiempo?']);
    await tapInDialog(tester, 'Activar');
    expectTexts(['Activa', 'Hasta que cambies de rutina.', 'Pausar']);
    await expectReachableControls(tester);
    await back(tester);
    expectTexts(['Activa', '1 tarea. Hasta que cambies de rutina.']);
    await goTo(tester, 'today');
    expectTexts(['Gimnasio, 18:00', 'Semana está activa']);
    await expectReachableControls(tester);

    await goTo(tester, 'routines');
    await tapCalled(tester, 'Borrar Semana');
    expectTexts([
      '¿Borrar Semana?',
      'Semana está activa. Sin ella no queda ninguna rutina activa.\n\n'
          'El plan desaparecerá. Sus tareas se quedan en tu biblioteca.',
    ]);
    await tapText(tester, 'Conservarla');
    await tapCalled(tester, 'Pausar Semana');
    expectTexts(['1 tarea']);
    expect(find.bySemanticsLabel('Activar Semana'), findsOneWidget);
    await tapCalled(tester, 'Borrar Semana');
    await tapText(tester, 'Borrar');
    expectTexts(['El patrón quiere un plan']);
  });

  testInApp('a copy is named in the language of the app', saved: [week()], (
    tester,
  ) async {
    await goTo(tester, 'routines');
    await tapCalled(tester, 'Duplicar Semana');
    expectTexts(['Ponle un nombre a la copia']);
    expect(textIn(tester, 'Nombre'), 'Copia de Semana');
    await tapText(tester, 'Duplicar');
    expectTexts(['Copia de Semana']);
  });

  testInApp(
    'the alerts of a routine are chosen in Spanish',
    saved: [
      week([gymEntry]),
    ],
    (tester) async {
      await goTo(tester, 'routines');
      await tapText(tester, 'Semana');
      await tapText(tester, 'Alertas');
      expectTexts(['Alertas', 'Gimnasio', 'Cubre la pantalla', 'Notificación']);
      await expectFits(tester, names: ['Gimnasio']);
    },
  );

  testInApp('a routine can be renamed', saved: [week()], (tester) async {
    await goTo(tester, 'routines');
    await tapText(tester, 'Semana');
    await tapText(tester, 'Cambiar nombre');
    expectTexts(['Cambia el nombre de la rutina']);
    await type(tester, 'Nombre', 'Vacaciones');
    await tapInDialog(tester, 'Cambiar nombre');
    expectTexts(['Vacaciones']);
  });

  testInApp(
    'no alerts today names the day',
    saved: [
      week([gymEntry]),
    ],
    playing: true,
    at: DateTime(2026, 12, 19, 11, 5),
    (tester) async {
      expectTexts([
        'Nada para hoy',
        'Semana no tiene alertas los sábados.',
        'Abrir Semana',
      ]);
      await expectReachableControls(tester);
    },
  );

  for (final (weekday, english, spanish) in const [
    (1, 'Mondays', 'los lunes'),
    (2, 'Tuesdays', 'los martes'),
    (3, 'Wednesdays', 'los miércoles'),
    (4, 'Thursdays', 'los jueves'),
    (5, 'Fridays', 'los viernes'),
    (6, 'Saturdays', 'los sábados'),
    (7, 'Sundays', 'los domingos'),
  ]) {
    test('a day without alerts is one of $english', () {
      expect(
        textsIn('en').noAlertsOnDay('Plan', '$weekday'),
        'Plan has no alerts on $english.',
      );
      expect(
        textsIn('es').noAlertsOnDay('Plan', '$weekday'),
        'Plan no tiene alertas $spanish.',
      );
    });
  }

  testInApp(
    'counts',
    library: [reading],
    saved: [
      week([for (var i = 1; i <= 3; i++) RoutineEntry(id: 'e-$i', task: gym)]),
      Routine(
        id: 'trip',
        name: 'Vacaciones',
        entries: [RoutineEntry(id: 'e-trip', task: gym)],
      ),
      const Routine(id: 'exams', name: 'Exámenes', entries: []),
    ],
    (tester) async {
      await goTo(tester, 'routines');
      expectTexts(['Sin tareas', '1 tarea', '3 tareas']);
      await goTo(tester, 'library');
      expectTexts(['En 2 rutinas']);
      await findTask(tester, 'Lectura');
      expectTexts(['Aún sin rutina']);
      await tapText(tester, 'Gimnasio');
      await tapText(tester, 'Borrar tarea');
      expectTexts([
        '¿Borrar Gimnasio?',
        'Gimnasio se usa en 2 rutinas. También se sacará de ellas.',
      ]);
      await tapText(tester, 'Conservarla');

      await behind(tester, () => routines.delete('trip'));
      await tapText(tester, 'Borrar tarea');
      expectTexts(['Gimnasio se usa en 1 rutina. También se sacará de ella.']);
      await tapText(tester, 'Borrar');
      await tapText(tester, 'Lectura');
      await tapText(tester, 'Borrar tarea');
      expectTexts(['Desaparecerá de tu biblioteca.']);
      await tapText(tester, 'Conservarla');
    },
  );

  testInApp(
    'tasks that will not alert',
    saved: [
      week([gymEntry, RoutineEntry(id: 'e-reading', task: reading)]),
    ],
    playing: true,
    (tester) async {
      expectTexts([
        '1 tarea no tendrá alertas. Abre la rutina para corregir su horario.',
      ]);
      await behind(
        tester,
        () => routines.update(
          'week',
          (r) => r.copyWith(
            entries: [
              ...r.entries,
              RoutineEntry(id: 'e-more', task: reading),
            ],
          ),
        ),
      );
      expectTexts([
        '2 tareas no tendrán alertas. Abre la rutina para corregir sus '
            'horarios.',
      ]);
      await tapText(tester, 'Abrir Semana');
      expect(find.text('Sin horario'), findsNWidgets(2));
    },
  );

  testInApp('the library and the bank', (tester) async {
    await goTo(tester, 'library');
    expectTexts([
      'El patrón no tiene nada que gritarte',
      'Dale una tarea: algo que quieras hacer, como ir al gimnasio o estudiar '
          'inglés. Crea la tuya o toma una del banco.',
    ]);
    await expectReachableControls(tester);
    await tapText(tester, 'Abrir el banco de tareas');
    expectTexts([
      'Banco de tareas',
      'Elige una tarea lista para usar y cambia lo que quieras.',
      'Ejercicio',
      'Idiomas',
      'Estudio',
      'Hábitos saludables',
      'Comida',
      'Casa',
      'Cuidado personal',
      'Calma',
      'Arte y música',
      'Dinero',
      'Familia y amigos',
      'Mascotas y plantas',
      'Buscar',
      'Categoría',
      'Todas',
    ]);
    // The subject and the task of the bank have the same name.
    expect(find.text('Trabajo'), findsNWidgets(2));
    await back(tester);
    await tapText(tester, 'Crear una tarea');
    expectTexts([
      'Nueva tarea',
      'Escribes lo que hiciste. Sin nota no terminas.',
    ]);
    await type(tester, 'Nombre', 'Correr');
    await tapText(tester, 'Guardar');
    expectTexts(['Correr', 'Nueva tarea', 'Banco de tareas']);
  });

  Future<void> changeLanguage(WidgetTester tester, AppLanguage language) =>
      behind(tester, () => SettingsRepository(db).setLanguage(language));

  testInApp('a copy keeps the language it was made in', (tester) async {
    await goTo(tester, 'library');
    await tapText(tester, 'Abrir el banco de tareas');
    expectTexts(['Día de pierna', '10 lagartijas', 'Practicar idiomas']);
    await tapText(tester, '10 lagartijas');
    await tapText(tester, 'Guardar');
    expectTexts(['10 lagartijas']);

    await changeLanguage(tester, AppLanguage.english);
    expectTexts(['10 lagartijas']);
    await tapCalled(tester, 'Task bank');
    expectTexts(['Leg day', '10 push-ups']);
    expect(find.text('10 lagartijas'), findsNothing);
  });

  testInApp('a task from the bank stays as it was if the language changes', (
    tester,
  ) async {
    await goTo(tester, 'library');
    await tapText(tester, 'Abrir el banco de tareas');
    await tapText(tester, 'Día de pierna');
    await type(tester, 'Nombre', 'Mi día de pierna');
    await changeLanguage(tester, AppLanguage.english);
    expect(textIn(tester, 'Name'), 'Mi día de pierna');

    await tapText(tester, 'Save');
    expectTexts(['Mi día de pierna']);
  });

  testInApp(
    'a wide library with nothing open',
    library: [gym],
    sizes: const [(Size(1200, 800), 1)],
    (tester) async {
      await goTo(tester, 'library');
      expectTexts(['Elige una tarea para cambiarla.']);
    },
  );

  testInApp('a task is chosen from an empty library', saved: [week()], (
    tester,
  ) async {
    await goTo(tester, 'routines');
    await tapText(tester, 'Semana');
    await tapText(tester, 'Agregar una tarea');
    expectTexts([
      'Tu biblioteca está vacía. Toma una tarea del banco o crea una nueva.',
    ]);
  });

  testInApp(
    'where a new schedule applies',
    saved: [
      week([gymEntry]),
    ],
    (tester) async {
      await openEntry(tester, 'Gimnasio');
      await expectReachableControls(tester);
      await tapText(tester, 'Ma');
      expectTexts(['Un horario nuevo', 'Al guardar eliges dónde se aplica.']);
      await tapText(tester, 'Cancelar');
      expectTexts(['Se perderán tus cambios en este horario.']);
      await tapText(tester, 'Seguir editando');

      await tapText(tester, 'Guardar');
      expectTexts([
        '¿Dónde se aplica?',
        'El horario puede cambiar solo aquí o ser el nuevo horario habitual de '
            'Gimnasio en todas las rutinas que lo usan.',
        'En todas las rutinas que lo usan',
      ]);
      await expectReachableControls(tester);
      await tapText(tester, 'Solo en esta rutina');
      await tapText(tester, 'Gimnasio');
      expectTexts([
        'Solo en esta rutina',
        'No sigue el horario habitual de la tarea.',
      ]);
      await tapText(tester, 'Volver al horario habitual');
      expectTexts(['El horario habitual']);
    },
  );

  testInApp(
    'a task without a usual schedule',
    saved: [
      week([RoutineEntry(id: 'e-reading', task: reading)]),
    ],
    (tester) async {
      await openEntry(tester, 'Lectura');
      expectTexts([
        'Sin horario habitual',
        'Di cuándo toca Lectura en esta rutina.',
      ]);
    },
  );

  testInApp(
    'an entry inside a block',
    saved: [
      week([workEntry, gymEntry]),
    ],
    (tester) async {
      await openEntry(tester, 'Gimnasio');
      expectTexts(['Lugar en la rutina', 'Sin bloque']);
      await tapText(tester, 'Oficina, de 08:00 a 16:00');
      expectTexts([
        'Algunas alertas quedan fuera de los días u horas de Oficina.',
      ]);
      await chooseFrequency(tester, 'Cada cierto tiempo');
      await tapText(tester, 'Usar los días y horas de Oficina');
      await tapText(tester, 'Guardar');
      expectTexts([
        'El horario toma sus días u horas de Oficina, así que solo funciona en '
            'esta rutina.',
      ]);
      await tapText(tester, 'Solo en esta rutina');
    },
  );

  testInApp(
    'a block, and taking it out',
    library: [reading],
    saved: [
      week([workEntry]),
    ],
    (tester) async {
      await goTo(tester, 'routines');
      await tapText(tester, 'Semana');
      expectTexts([
        'Aún no tiene nada dentro. Abre otra tarea para ponerla aquí.',
      ]);
      await tapText(tester, 'Oficina');
      expectTexts([
        'Un bloque de tiempo. Otras tareas de la rutina pueden ir dentro.',
      ]);
      await tapText(tester, 'Sacar de la rutina');
      expectTexts([
        '¿Sacar Oficina de la rutina?',
        'Sale de Semana, pero se queda en tu biblioteca.',
      ]);
      await tapText(tester, 'Conservarla');
      await behind(
        tester,
        () => routines.update(
          'week',
          (r) => r.copyWith(entries: [...r.entries, readingAtWork]),
        ),
      );
      await tapText(tester, 'Sacar de la rutina');
      expectTexts([
        'Sale de Semana, pero se queda en tu biblioteca. Las tareas que tiene '
            'dentro se quedan y conservan sus días y horas.',
      ]);
      await tapText(tester, 'Sacar');
      expectTexts(['Lectura']);
      expect(find.text('Oficina'), findsNothing);
    },
  );

  testInApp(
    'a block in use elsewhere can only change here',
    saved: [
      week([workEntry, readingAtWork]),
      Routine(
        id: 'trip',
        name: 'Inglés',
        entries: [RoutineEntry(id: 'e-trip', task: work)],
      ),
    ],
    (tester) async {
      await goTo(tester, 'routines');
      await tapText(tester, 'Inglés');
      await tapText(tester, 'Oficina');
      await chooseFrequency(tester, 'Cada cierto tiempo');
      await tapText(tester, 'Guardar');
      expectTexts([
        'Oficina tiene tareas dentro en Semana. Su horario habitual debe '
            'seguir siendo un bloque de tiempo hasta que las saques. El '
            'horario nuevo solo puede aplicarse en esta rutina.',
      ]);
      expect(find.text('En todas las rutinas que lo usan'), findsNothing);
      await tapText(tester, 'Solo en esta rutina');
    },
  );

  testInApp(
    'what is gone',
    saved: [
      week([gymEntry]),
    ],
    (tester) async {
      await openEntry(tester, 'Gimnasio');
      await behind(tester, () => routines.removeEntry('e-gym'));
      expectTexts([
        'Gimnasio se sacó de Semana en otro dispositivo. Puedes volver a '
            'agregarla con lo que elegiste aquí.',
      ]);
      await tapText(tester, 'Guardar');
      expectTexts(['Se sacó en otro dispositivo', 'Guardar como nueva']);
      await tapInDialog(tester, 'Cancelar');
      await behind(tester, () => tasks.delete('gym'));
      expectTexts(['Esta tarea ya no está. Se borró o se sacó de la rutina.']);
      await behind(tester, () => routines.delete('week'));
      expectTexts(['Esta rutina se borró.']);
      await back(tester);
      expectTexts(['Rutina', 'Esta rutina se borró.']);
    },
  );

  testInApp(
    'what could not be changed',
    saved: [
      week([gymEntry]),
    ],
    playing: true,
    (tester) async {
      for (final table in ['routines', 'tasks', 'activations']) {
        for (final change in ['INSERT', 'UPDATE', 'DELETE']) {
          await refuse(tester, change, table);
        }
      }
      for (final change in ['INSERT', 'UPDATE', 'DELETE']) {
        await refuse(tester, change, 'routine_entries');
      }

      await goTo(tester, 'routines');
      await tapCalled(tester, 'Pausar Semana');
      await expectFailure(tester, 'La rutina no se pausó');
      await tapText(tester, 'Nueva rutina');
      await type(tester, 'Nombre', 'Otra');
      await tapText(tester, 'Crear');
      await expectFailure(tester, 'La rutina no se creó');
      await tapCalled(tester, 'Duplicar Semana');
      await tapText(tester, 'Duplicar');
      await expectFailure(tester, 'La rutina no se duplicó');
      await tapCalled(tester, 'Borrar Semana');
      await tapText(tester, 'Borrar');
      await expectFailure(tester, 'La rutina no se borró');

      await tapText(tester, 'Semana');
      await tapText(tester, 'Cambiar nombre');
      await type(tester, 'Nombre', 'Otra');
      await tapInDialog(tester, 'Cambiar nombre');
      await expectFailure(tester, 'El nombre de la rutina no se cambió');
      await tapText(tester, 'Gimnasio');
      await tapText(tester, 'Sacar de la rutina');
      await tapText(tester, 'Sacar');
      await expectFailure(tester, 'La tarea no se sacó de la rutina');
      await tapText(tester, 'Ma');
      await tapText(tester, 'Guardar');
      await tapText(tester, 'Solo en esta rutina');
      await expectFailure(tester, 'El horario no se guardó');
      await tapText(tester, 'Cancelar');
      await tapText(tester, 'Salir');
      await back(tester);

      await goTo(tester, 'library');
      await tapText(tester, 'Gimnasio');
      await type(tester, 'Nombre', 'Nadar');
      await tapText(tester, 'Guardar');
      await expectFailure(tester, 'La tarea no se guardó');
      await tapText(tester, 'Borrar tarea');
      await tapText(tester, 'Borrar');
      await expectFailure(tester, 'La tarea no se borró');
    },
  );

  testInApp('a routine that could not be played', saved: [week()], (
    tester,
  ) async {
    await refuse(tester, 'INSERT', 'activations');
    await goTo(tester, 'routines');
    await tapCalled(tester, 'Activar Semana');
    await tapInDialog(tester, 'Activar');
    await expectFailure(tester, 'La rutina no se activó');
  });

  testWidgets('what could not be opened', (tester) async {
    setView(tester, size: const Size(320, 568), textScale: 2);
    tester.platformDispatcher.localesTestValue = [spanish];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.runAsync(db.close);
    // Never closed: it never opened.
    final broken = AppDatabase(LazyDatabase(() => throw Exception('no disk')));
    await tester.pumpWidget(signedInApp(broken, now: () => now));
    await tester.pumpAndSettle();
    const again = 'Cierra la app y vuelve a abrirla.';
    expectTexts(['No se pudieron abrir tus tareas. $again']);
    await goTo(tester, 'routines');
    expectTexts(['No se pudieron abrir tus rutinas. $again']);
    await goTo(tester, 'library');
    expectTexts(['No se pudo abrir tu biblioteca. $again']);

    await tester.pumpWidget(
      testApp(
        locale: spanish,
        home: EntryScreen(
          tasks: TaskRepository(broken),
          routines: RoutineRepository(broken),
          routineId: 'week',
          entry: const EntryToOpen.adding('gym'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expectTexts(['No se pudo abrir esta tarea. $again']);
    await close(tester);
  });

  /// Makes every read of [table] fail, and those who watch it read again.
  Future<void> lose(WidgetTester tester, String table) =>
      behind(tester, () async {
        await db.customStatement('ALTER TABLE $table RENAME TO lost');
        db.notifyUpdates({TableUpdate(table)});
      });

  testInApp(
    'what can no longer be read',
    saved: [
      week([gymEntry]),
    ],
    (tester) async {
      await openEntry(tester, 'Gimnasio');
      await lose(tester, 'tasks');
      expectTexts(['No se pudo leer esta tarea. Tus cambios siguen aquí.']);
      await tapText(tester, 'Cancelar');
      expectTexts([
        'No se pudo abrir esta rutina. Cierra la app y vuelve a abrirla.',
      ]);
    },
  );

  testInApp('a library that can no longer be read', saved: [week()], (
    tester,
  ) async {
    await goTo(tester, 'routines');
    await tapText(tester, 'Semana');
    await tapText(tester, 'Agregar una tarea');
    await lose(tester, 'tasks');
    expectTexts(['No se pudo abrir tu biblioteca.']);
  });

  testInApp('what plays can no longer be read', saved: [week()], (
    tester,
  ) async {
    await goTo(tester, 'routines');
    await tapText(tester, 'Semana');
    await lose(tester, 'activations');
    expectTexts([
      'No se pudo leer qué rutina está activa, así que esta no se puede '
          'activar ni pausar. Cierra la app y vuelve a abrirla.',
    ]);
  });

  for (final (what, screen, texts)
      in <(String, Widget Function(), List<String>)>[
        (
          'the sections',
          () => HomeScreen(
            account: FakeAccount(),
            tasks: tasks,
            routines: routines,
            settings: SettingsRepository(db),
            now: () => now,
            emailCodes: false,
          ),
          ['Abriendo tu día', 'Abriendo tus rutinas', 'Abriendo tu biblioteca'],
        ),
        (
          'a routine',
          () => RoutineScreen(
            tasks: tasks,
            routines: routines,
            routineId: 'week',
            now: () => now,
          ),
          ['Rutina', 'Abriendo la rutina'],
        ),
        (
          'an entry',
          () => EntryScreen(
            tasks: tasks,
            routines: routines,
            routineId: 'week',
            entry: const EntryToOpen.adding('gym'),
          ),
          ['Horario', 'Abriendo la tarea'],
        ),
      ]) {
    testWidgets('says what is opening: $what', (tester) async {
      await tester.pumpWidget(testApp(locale: spanish, home: screen()));
      for (final text in texts) {
        expect(find.text(text, skipOffstage: false), findsOneWidget);
      }
      await tester.pumpAndSettle();
      await close(tester);
    });
  }

  testInApp(
    'why a block has to stay one follows the language',
    saved: [
      week([workEntry, readingAtWork]),
    ],
    (tester) async {
      await goTo(tester, 'library');
      await findTask(tester, 'Oficina');
      await tapText(tester, 'Oficina');
      await chooseFrequency(tester, 'Cada cierto tiempo');
      await tapText(tester, 'Guardar');
      expectTexts([
        'Oficina tiene tareas dentro en Semana. Su horario habitual debe '
            'seguir siendo un bloque de tiempo hasta que las saques.',
      ]);
      tester.platformDispatcher.localesTestValue = [const Locale('en')];
      await tester.pumpAndSettle();
      expectTexts([
        'Oficina has tasks inside in Semana. Its usual schedule must stay a '
            'time block until they are taken out.',
      ]);
    },
  );

  const odd = "{Plan} \$a 'b'";
  for (final (language, texts) in [
    (
      'en',
      (
        delete: 'Delete $odd',
        question: 'Delete $odd?',
        playing: '$odd is playing. Without it, no routine plays.',
        keep: 'Keep it',
        entry: '$odd in $odd',
        takeOut: 'Take out of the routine',
        takeOutQuestion: 'Take $odd out?',
        leaves: 'It leaves $odd, but stays in your library.',
        deleteTask: 'Delete task',
        used: '$odd is used in 1 routine. It will be taken out of it too.',
      ),
    ),
    (
      'es',
      (
        delete: 'Borrar $odd',
        question: '¿Borrar $odd?',
        playing: '$odd está activa. Sin ella no queda ninguna rutina activa.',
        keep: 'Conservarla',
        entry: '$odd en $odd',
        takeOut: 'Sacar de la rutina',
        takeOutQuestion: '¿Sacar $odd de la rutina?',
        leaves: 'Sale de $odd, pero se queda en tu biblioteca.',
        deleteTask: 'Borrar tarea',
        used: '$odd se usa en 1 rutina. También se sacará de ella.',
      ),
    ),
  ]) {
    testInApp(
      'a name with signs is shown as written in $language',
      locale: Locale(language),
      saved: [
        Routine(
          id: 'odd',
          name: odd,
          entries: [RoutineEntry(id: 'e-odd', task: task('odd', odd))],
        ),
      ],
      playing: true,
      (tester) async {
        await goTo(tester, 'routines');
        await tapCalled(tester, texts.delete);
        expectTexts([texts.question]);
        expect(find.textContaining(texts.playing), findsOneWidget);
        await tapText(tester, texts.keep);

        await tapText(tester, odd);
        // Below the title of the routine.
        await tapOn(tester, find.text(odd).last);
        expectTexts([texts.entry]);
        await tapText(tester, texts.takeOut);
        expectTexts([texts.takeOutQuestion, texts.leaves]);
        await tapText(tester, texts.keep);
        await back(tester);
        await back(tester);

        await goTo(tester, 'library');
        await tapText(tester, odd);
        await tapText(tester, texts.deleteTask);
        expectTexts([texts.question, texts.used]);
        await tapText(tester, texts.keep);
      },
    );
  }
}
