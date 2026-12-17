import 'package:el_patron/components/entry_problem.dart';
import 'package:el_patron/components/name_dialog.dart';
import 'package:el_patron/components/plan_row.dart';
import 'package:el_patron/components/play_dialog.dart';
import 'package:el_patron/components/schedule_editor.dart';
import 'package:el_patron/components/screen_band.dart';
import 'package:el_patron/components/supervision_text.dart';
import 'package:el_patron/components/task_form.dart';
import 'package:el_patron/domain/routine.dart';
import 'package:el_patron/domain/schedule.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:el_patron/domain/task.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'harness.dart';

const hours = Window(ClockTime(8, 0), ClockTime(16, 0));
const block = Schedule(weekdays: {1, 3}, frequency: Block(hours));

const gym = Task(
  id: 'gym',
  name: 'Gym',
  type: TaskType.exercise,
  closing: Closing.optionalNote,
  goal: Minutes(45),
  messages: ['Move'],
  steps: ['Lift'],
  usualSchedule: Schedule(
    weekdays: {1},
    frequency: Every(90, window: hours),
  ),
);

void main() {
  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text));

  void expectTexts(Iterable<String> texts) {
    for (final text in texts) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  }

  /// Runs [body] with the component that [build] returns, in Spanish: in a
  /// common window, and in the narrowest one with the largest text.
  void testSpanish(
    String name,
    WidgetBuilder build,
    Future<void> Function(WidgetTester tester) body,
  ) {
    for (final (size, textScale) in [
      (const Size(390, 844), 1.0),
      (const Size(320, 568), 2.0),
    ]) {
      testWidgets('$name, at ${size.width} px and $textScale text', (
        tester,
      ) async {
        setView(tester, size: size, textScale: textScale);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          testApp(
            locale: const Locale('es'),
            home: Scaffold(body: Builder(builder: build)),
          ),
        );
        await tester.pumpAndSettle();
        await body(tester);
        semantics.dispose();
      });
    }
  }

  /// A button that says Open and calls [open].
  Widget opener(BuildContext context, void Function(BuildContext) open) =>
      Center(
        child: ShadButton(
          onPressed: () => open(context),
          child: const Text('Open'),
        ),
      );

  testSpanish(
    'the form of a task',
    (_) => TaskForm(
      initial: gym,
      inLibrary: true,
      onSave: (_) {},
      onDelete: () {},
    ),
    (tester) async {
      await expectReachableControls(tester);
      expectTexts([
        'Nombre',
        'Tipo',
        'Estudio',
        'Ejercicio',
        'Otro',
        'Meta',
        'Ninguna',
        'Minutos',
        'Repeticiones',
        'Minutos cada vez',
        'Al terminar',
        'Escribir una nota',
        'Escribes lo que hiciste. Sin nota no terminas.',
        'Nota si quieres',
        'Puedes escribir una nota o terminar sin ella.',
        'Confirmar cuánto',
        'Dices cuánto hiciste. Puedes agregar una nota si quieres.',
        'Mensajes del patrón',
        'Lo que te grita cuando llega la hora.',
        'Agregar un mensaje',
        'Pasos',
        'Las partes de la tarea, como cada ejercicio.',
        'Agregar un paso',
        'Horario habitual',
        'Cuándo toca hacerla, a menos que una rutina diga otra cosa.',
        'Borrar tarea',
      ]);
      expect(textIn(tester, 'Nombre'), 'Gym');
      expect(textIn(tester, 'Mensaje 1'), 'Move');
      expect(textIn(tester, 'Paso 1'), 'Lift');
      expect(find.bySemanticsLabel('Quitar mensaje 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Quitar paso 1'), findsOneWidget);

      await tapText(tester, 'Quitar el horario habitual');
      expectTexts([
        'Las rutinas que ya usan el horario lo conservan.',
        'Agregar un horario habitual',
      ]);

      await type(tester, 'Nombre', '');
      await tapText(tester, 'Repeticiones');
      await type(tester, 'Repeticiones cada vez', '');
      await tapText(tester, 'Guardar');
      expectTexts([
        'Ponle un nombre a la tarea',
        'Pon un número mayor que cero',
      ]);

      await tapText(tester, 'Cancelar');
      await expectReachableControls(tester);
      expectTexts([
        '¿Salir sin guardar?',
        'Se perderán tus cambios en esta tarea.',
        'Salir',
      ]);
      await tapText(tester, 'Seguir editando');
      expect(find.text('¿Salir sin guardar?'), findsNothing);
    },
  );

  testSpanish(
    'the form of a supervised task',
    (_) => TaskForm(
      initial: gym.copyWith(
        clearGoal: true,
        steps: [],
        supervision: const Supervision(
          totalSeconds: 60,
          parts: [
            Part(name: 'Plancha', seconds: 20),
            Part(reps: 4),
          ],
        ),
      ),
      onSave: (_) {},
    ),
    (tester) async {
      expectTexts([
        'Cómo la haces',
        'Simple',
        'Una meta y una lista de pasos, sin nadie detrás de ti.',
        'Supervisión del patrón',
        'Te lleva parte por parte, con los descansos. Para cuando de verdad '
            'la vas a cumplir.',
        'Tiempo total',
        'Incluye los descansos. Se reparte entre las partes sin tiempo propio.',
        'Descanso después de cada parte',
        'Después de la última no hay.',
        'Partes',
        'Parte 1',
        'Parte 2',
        'Tiempo de la parte 1',
        'Descanso después de la parte 1',
        'Si los dejas vacíos, le toca su parte del tiempo total y el mismo '
            'descanso que a las demás.',
        'Tiempo propio',
        'Agregar una parte',
        'En total: 2 partes, 1 min',
        'Cuando se acaba el tiempo de una parte',
        'Avanzar solo',
        'Esperarme',
      ]);
      for (final name in [
        'Nombre de la parte 1',
        'Repeticiones de la parte 1',
        'Tiempo total, minutos',
        'Tiempo total, segundos',
      ]) {
        expect(field(name), findsOneWidget, reason: name);
      }
      for (final name in [
        'Tiempo propio, parte 2',
        'Subir la parte 2',
        'Bajar la parte 1',
        'Duplicar la parte 1',
        'Quitar la parte 1',
      ]) {
        expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
      }
    },
  );

  test('every problem of a supervision says how to fix it', () {
    final t = textsIn('es');
    String say(SupervisionProblem problem, [int? part]) =>
        (problem: problem, part: part).messageIn(t);
    expect(say(SupervisionProblem.noParts), 'Agrega al menos una parte');
    expect(
      say(SupervisionProblem.tooManyParts),
      'Máximo 50 partes. Quita algunas',
    );
    expect(
      say(SupervisionProblem.namelessPart, 1),
      'Ponle nombre o repeticiones a la parte 2',
    );
    expect(
      say(SupervisionProblem.badReps, 1),
      'La parte 2 puede tener de 1 a 10,000 repeticiones',
    );
    expect(
      say(SupervisionProblem.missingTime, 1),
      'La parte 2 no tiene tiempo. Pon el tiempo total o uno propio',
    );
    expect(
      say(SupervisionProblem.tooShort, 1),
      'A la parte 2 le tocan menos de 5 segundos. Dale más tiempo',
    );
    expect(
      say(SupervisionProblem.tooLong, 1),
      'La parte 2 dura más de 4 horas. Dale menos tiempo',
    );
    expect(
      say(SupervisionProblem.badRest),
      'El descanso puede ser de 4 horas como máximo',
    );
    expect(
      say(SupervisionProblem.badRest, 1),
      'El descanso después de la parte 2 puede ser de 4 horas como máximo',
    );
    expect(
      say(SupervisionProblem.totalTooLong),
      'Dura más de 12 horas, contando los descansos. Ponle menos tiempo',
    );
  });

  for (final (what, schedule, texts) in const [
    (
      'the schedule of a block',
      Schedule(weekdays: {}, frequency: Every(60)),
      [
        'Frecuencia',
        'Cada cierto tiempo',
        'Minutos entre alertas',
        'Desde',
        'Hasta',
        'Las mismas horas que el bloque, de 08:00 a 16:00',
        'Días',
        'Los mismos días que el bloque: lun, mié',
        'Recordatorio, minutos antes',
        'Déjalo vacío si no quieres recordatorio',
        '9 alertas al día',
      ],
    ),
    (
      'a schedule of its own inside a block',
      Schedule(
        weekdays: {1},
        frequency: TimesPerDay(1, window: hours),
      ),
      [
        'Veces al día',
        'Alertas al día',
        'Usar las horas del bloque',
        'Usar los días del bloque',
        '1 alerta al día',
      ],
    ),
    (
      'exact times',
      Schedule(weekdays: {1}, frequency: ExactTimes([ClockTime(8, 0)])),
      ['Horas exactas', 'Hora 1', 'Agregar una hora'],
    ),
  ]) {
    testSpanish(
      what,
      (_) => SingleChildScrollView(
        child: ScheduleEditor(value: schedule, block: block, onChanged: (_) {}),
      ),
      (tester) async {
        await expectReachableControls(tester);
        expectTexts(texts);
      },
    );
  }

  testSpanish(
    'what is spoken in a schedule',
    (_) => SingleChildScrollView(
      child: ScheduleEditor(
        value: const Schedule(
          weekdays: {1},
          frequency: ExactTimes([ClockTime(8, 0)]),
        ),
        onChanged: (_) {},
      ),
    ),
    (tester) async {
      expect(
        find.bySemanticsLabel(RegExp('Frecuencia: Horas exactas')),
        findsOneWidget,
      );
      for (final name in [
        'Quitar hora 1',
        'Hora 1, horas',
        'Hora 1, minutos',
        'Lunes',
        'Miércoles',
        'Domingo',
      ]) {
        expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
      }
      expectTexts(['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do']);
      await chooseFrequency(tester, 'Bloque de tiempo');
    },
  );

  test('every problem of a schedule says how to fix it', () {
    expect(
      {
        for (final problem in ScheduleProblem.values)
          problem: problem.messageIn(textsIn('es')),
      },
      {
        ScheduleProblem.noDays: 'Elige al menos un día',
        ScheduleProblem.noTimes: 'Agrega al menos una hora',
        ScheduleProblem.noWindow: 'Pon la hora de inicio y la de fin',
        ScheduleProblem.windowBackwards:
            'La hora de fin debe ser posterior a la de inicio, el mismo día',
        ScheduleProblem.tooOften:
            'Debe haber al menos 5 minutos entre alertas. Sepáralas más o pon '
            'menos',
      },
    );
  });

  PlayChoice? chosen;
  testSpanish(
    'how long to play a routine',
    (context) => opener(context, (context) async {
      chosen = await askHowLong(
        context,
        name: "{Plan} \$a 'b'",
        now: () => DateTime(2026, 12, 15, 11, 5),
      );
    }),
    (tester) async {
      await tapText(tester, 'Open');
      expectTexts([
        "Activar {Plan} \$a 'b'",
        '¿Por cuánto tiempo?',
        'Hasta que yo la cambie',
        'Páusala o activa otra cuando quieras.',
        'Hasta el día que yo elija',
        'Después vuelve lo que estaba activo antes.',
        'Cancelar',
      ]);
      await tapText(tester, 'Hasta el día que yo elija');
      await tapText(tester, 'Activar');
      expectTexts(['Último día', 'Elige el último día']);
      expect(find.bySemanticsLabel('Último día, Elige un día'), findsOneWidget);

      await tapText(tester, 'Elige un día');
      await expectReachableControls(tester);
      expectTexts(['Diciembre de 2026', 'Lu', 'Mi', 'Sá']);
      await tapOn(tester, find.bySemanticsLabel('Mes siguiente'));
      expectTexts(['Enero de 2027']);
      await tapOn(tester, find.bySemanticsLabel('Mes anterior'));
      await tapText(tester, '18');
      // It stands alone, so it has a capital.
      expectTexts(['Viernes 18 de diciembre']);
      await tapText(tester, 'Activar');
      expect(chosen, (until: DateTime(2026, 12, 18)));
    },
  );

  testSpanish(
    'asking for a name',
    (context) => opener(
      context,
      (context) => askName(context, title: 'Title', action: 'Action'),
    ),
    (tester) async {
      await tapText(tester, 'Open');
      await expectReachableControls(tester);
      expectTexts(['Nombre', 'Cancelar']);
      expect(field('Nombre'), findsOneWidget);
      await tapText(tester, 'Action');
      expectTexts(['Ponle un nombre']);
    },
  );

  testSpanish(
    'the plan of a day and the band',
    (_) => BandPage(
      title: 'Title',
      onBack: () {},
      child: const Column(
        children: [
          PlanRow(
            time: '08:00',
            name: 'One',
            detail: '',
            state: PlanState.passed,
          ),
          PlanRow(
            time: '09:00',
            name: 'Two',
            detail: '',
            state: PlanState.next,
          ),
        ],
      ),
    ),
    (tester) async {
      await expectReachableControls(tester);
      expectTexts(['Atrás', 'Ya pasó', 'Siguiente']);
    },
  );

  group('what is wrong with an entry', () {
    Task task(String name, Schedule? usual) => Task(
      id: name,
      name: name,
      type: TaskType.other,
      closing: Closing.optionalNote,
      usualSchedule: usual,
    );
    const evening = Schedule(
      weekdays: {1},
      frequency: ExactTimes([ClockTime(19, 0)]),
    );
    const noDays = Schedule(
      weekdays: {},
      frequency: ExactTimes([ClockTime(19, 0)]),
    );

    for (final (inside, outside, warned, english, spanish) in [
      (
        null,
        null,
        'out',
        'It will not alert. It has no schedule. Open it and set one.',
        'No tendrá alertas. No tiene horario. Ábrela y ponle uno.',
      ),
      (
        null,
        noDays,
        'out',
        'It will not alert. Choose at least one day.',
        'No tendrá alertas. Elige al menos un día.',
      ),
      (
        block,
        block,
        'in',
        'A time block cannot go inside another. Take it out of Trabajo.',
        'Un bloque de tiempo no puede ir dentro de otro. Sácalo de Trabajo.',
      ),
      (
        evening,
        evening,
        'in',
        'Trabajo is not a time block any more. Make it one again, or take '
            'this task out of it.',
        'Trabajo ya no es un bloque de tiempo. Haz que vuelva a serlo, o saca '
            'esta tarea de ahí.',
      ),
      (
        evening,
        evening,
        'out',
        'It has tasks inside, so it must be a time block. Take them out first '
            'to change that.',
        'Tiene tareas dentro, así que debe ser un bloque de tiempo. Para '
            'cambiarlo, primero sácalas.',
      ),
    ]) {
      test(spanish, () {
        final routine = Routine(
          id: 'routine',
          name: 'Routine',
          entries: [
            RoutineEntry(id: 'out', task: task('Trabajo', outside)),
            if (inside != null)
              RoutineEntry(
                id: 'in',
                task: task('Inside', inside),
                blockEntryId: 'out',
              ),
          ],
        );
        final entry = routine.entries.firstWhere((e) => e.id == warned);
        expect(routine.warningFor(entry, textsIn('en')), english);
        expect(routine.warningFor(entry, textsIn('es')), spanish);
      });
    }
  });
}
