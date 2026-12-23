// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_texts.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppTextsEs extends AppTexts {
  AppTextsEs([String locale = 'es']) : super(locale);

  @override
  String get today => 'Hoy';

  @override
  String get routines => 'Rutinas';

  @override
  String get library => 'Biblioteca';

  @override
  String get settings => 'Ajustes';

  @override
  String get noRoutinePlays => 'Ninguna rutina está activa';

  @override
  String get switchRoutine => 'Cambiar';

  @override
  String get nothingToday => 'Nada para hoy';

  @override
  String get nothingLeftToday => 'Nada más por hoy';

  @override
  String taskAtTime(String task, String time) {
    return '$task, $time';
  }

  @override
  String get language => 'Idioma';

  @override
  String get sameAsSystem => 'Igual que el sistema';

  @override
  String get languageNotSaved => 'El idioma no se guardó';

  @override
  String get appearance => 'Apariencia';

  @override
  String get light => 'Clara';

  @override
  String get dark => 'Oscura';

  @override
  String get appearanceNotSaved => 'La apariencia no se guardó';

  @override
  String listWithAnd(String items, String last) {
    return '$items y $last';
  }

  @override
  String listWithAndBeforeI(String items, String last) {
    return '$items e $last';
  }

  @override
  String get back => 'Atrás';

  @override
  String get close => 'Cerrar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get play => 'Activar';

  @override
  String get name => 'Nombre';

  @override
  String get leaveWithoutSaving => '¿Salir sin guardar?';

  @override
  String get leave => 'Salir';

  @override
  String get keepEditing => 'Seguir editando';

  @override
  String get giveItAName => 'Ponle un nombre';

  @override
  String get nothingIsLost => 'No se perdió nada. Inténtalo de nuevo.';

  @override
  String get routineGone => 'Esta rutina ya no existe.';

  @override
  String get mondayShort => 'Lu';

  @override
  String get tuesdayShort => 'Ma';

  @override
  String get wednesdayShort => 'Mi';

  @override
  String get thursdayShort => 'Ju';

  @override
  String get fridayShort => 'Vi';

  @override
  String get saturdayShort => 'Sá';

  @override
  String get sundayShort => 'Do';

  @override
  String get chooseADay => 'Elige un día';

  @override
  String get previousMonth => 'Mes anterior';

  @override
  String get nextMonth => 'Mes siguiente';

  @override
  String dayOfThisYear(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat(
      'EEEE d \'de\' MMMM',
      localeName,
    );
    final String dayString = dayDateFormat.format(day);

    return '$dayString';
  }

  @override
  String dayOfAnotherYear(DateTime day) {
    final intl.DateFormat dayDateFormat = intl.DateFormat(
      'EEEE d \'de\' MMMM \'de\' y',
      localeName,
    );
    final String dayString = dayDateFormat.format(day);

    return '$dayString';
  }

  @override
  String get noTimesYet => 'aún sin horas';

  @override
  String atTimes(String times) {
    return '$times';
  }

  @override
  String everyHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cada $count horas',
      one: 'cada hora',
    );
    return '$_temp0';
  }

  @override
  String everyMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'cada $count minutos',
      one: 'cada minuto',
    );
    return '$_temp0';
  }

  @override
  String timesADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count veces al día',
      one: 'una vez al día',
    );
    return '$_temp0';
  }

  @override
  String hoursFromTo(String from, String to) {
    return 'de $from a $to';
  }

  @override
  String get everyDay => 'todos los días';

  @override
  String daysFromTo(String first, String last) {
    return '$first a $last';
  }

  @override
  String get noUsualSchedule => 'sin horario habitual';

  @override
  String goalMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutos',
      one: '1 minuto',
    );
    return '$_temp0';
  }

  @override
  String goalRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count repeticiones',
      one: '1 repetición',
    );
    return '$_temp0';
  }

  @override
  String routinePlays(String routine) {
    return '$routine está activa';
  }

  @override
  String routinePlaysUntil(String routine, String day) {
    return '$routine está activa hasta el $day';
  }

  @override
  String get thenNoRoutine => 'Después no queda ninguna rutina activa.';

  @override
  String get thenItKeepsPlaying => 'Después sigue activa.';

  @override
  String thenRoutineReturns(String routine) {
    return 'Después vuelve $routine.';
  }

  @override
  String get untilYouChangeIt => 'Hasta que cambies de rutina.';

  @override
  String untilDay(String day, String afterwards) {
    return 'Hasta el $day. $afterwards';
  }

  @override
  String deletingPlaying(String routine) {
    return '$routine está activa. Sin ella no queda ninguna rutina activa.';
  }

  @override
  String deletingPlayingUntil(String routine, String day, String next) {
    return '$routine está activa. Sin ella no queda ninguna rutina activa hasta que termine el $day. Después vuelve $next.';
  }

  @override
  String playRoutine(String routine) {
    return 'Activar $routine';
  }

  @override
  String get howLong => '¿Por cuánto tiempo?';

  @override
  String get untilIChangeIt => 'Hasta que yo la cambie';

  @override
  String get untilIChangeItHint => 'Páusala o activa otra cuando quieras.';

  @override
  String get untilADay => 'Hasta el día que yo elija';

  @override
  String get untilADayHint => 'Después vuelve lo que estaba activo antes.';

  @override
  String get lastDay => 'Último día';

  @override
  String get chooseLastDay => 'Elige el último día';

  @override
  String get dayIsOver => 'Ese día ya pasó. Elige otro';

  @override
  String get alertPassed => 'Ya pasó';

  @override
  String get alertNext => 'Siguiente';

  @override
  String blockInUse(String task, String routines) {
    return '$task tiene tareas dentro en $routines. Su horario habitual debe seguir siendo un bloque de tiempo hasta que las saques.';
  }

  @override
  String blockInsideBlock(String block) {
    return 'Un bloque de tiempo no puede ir dentro de otro. Sácalo de $block.';
  }

  @override
  String noLongerABlock(String block) {
    return '$block ya no es un bloque de tiempo. Haz que vuelva a serlo, o saca esta tarea de ahí.';
  }

  @override
  String get mustBeABlock =>
      'Tiene tareas dentro, así que debe ser un bloque de tiempo. Para cambiarlo, primero sácalas.';

  @override
  String get taskWithoutSchedule => 'No tiene horario. Ábrela y ponle uno.';

  @override
  String willNotAlert(String reason) {
    return 'No tendrá alertas. $reason';
  }

  @override
  String get chooseDays => 'Elige al menos un día';

  @override
  String get addTimes => 'Agrega al menos una hora';

  @override
  String get setBothTimes => 'Pon la hora de inicio y la de fin';

  @override
  String get endBeforeStart =>
      'La hora de fin debe ser posterior a la de inicio, el mismo día';

  @override
  String get alertsTooClose =>
      'Debe haber al menos 5 minutos entre alertas. Sepáralas más o pon menos';

  @override
  String get days => 'Días';

  @override
  String get reminderMinutes => 'Recordatorio, minutos antes';

  @override
  String get reminderHint => 'Déjalo vacío si no quieres recordatorio';

  @override
  String sameHoursAsBlock(String from, String to) {
    return 'Las mismas horas que el bloque, de $from a $to';
  }

  @override
  String get useBlockHours => 'Usar las horas del bloque';

  @override
  String sameDaysAsBlock(String days) {
    return 'Los mismos días que el bloque: $days';
  }

  @override
  String get useBlockDays => 'Usar los días del bloque';

  @override
  String alertsPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alertas al día',
      one: '1 alerta al día',
    );
    return '$_temp0';
  }

  @override
  String get howOften => 'Frecuencia';

  @override
  String howOftenChosen(String frequency) {
    return 'Frecuencia: $frequency';
  }

  @override
  String get frequencyExactTimes => 'Horas exactas';

  @override
  String get frequencyEvery => 'Cada cierto tiempo';

  @override
  String get frequencyTimesADay => 'Veces al día';

  @override
  String get frequencyBlock => 'Bloque de tiempo';

  @override
  String get minutesBetweenAlerts => 'Minutos entre alertas';

  @override
  String get alertsADayLabel => 'Alertas al día';

  @override
  String get windowStart => 'Desde';

  @override
  String get windowEnd => 'Hasta';

  @override
  String timeNumber(int number) {
    return 'Hora $number';
  }

  @override
  String removeTime(int number) {
    return 'Quitar hora $number';
  }

  @override
  String get addTime => 'Agregar una hora';

  @override
  String hourOf(String time) {
    return '$time, horas';
  }

  @override
  String minuteOf(String time) {
    return '$time, minutos';
  }

  @override
  String get taskChangesLost => 'Se perderán tus cambios en esta tarea.';

  @override
  String get giveTaskAName => 'Ponle un nombre a la tarea';

  @override
  String get setAmount => 'Pon un número mayor que cero';

  @override
  String get taskType => 'Tipo';

  @override
  String get typeStudy => 'Estudio';

  @override
  String get typeExercise => 'Ejercicio';

  @override
  String get typeOther => 'Otro';

  @override
  String get goal => 'Meta';

  @override
  String get goalNone => 'Ninguna';

  @override
  String get goalInMinutes => 'Minutos';

  @override
  String get goalInRepetitions => 'Repeticiones';

  @override
  String get minutesEachTime => 'Minutos cada vez';

  @override
  String get repetitionsEachTime => 'Repeticiones cada vez';

  @override
  String get whenYouFinish => 'Al terminar';

  @override
  String get requiredNote => 'Escribir una nota';

  @override
  String get requiredNoteHint =>
      'Escribes lo que hiciste. Sin nota no terminas.';

  @override
  String get optionalNote => 'Nota si quieres';

  @override
  String get optionalNoteHint =>
      'Puedes escribir una nota o terminar sin ella.';

  @override
  String get confirmQuantity => 'Confirmar cuánto';

  @override
  String get confirmQuantityHint =>
      'Dices cuánto hiciste. Puedes agregar una nota si quieres.';

  @override
  String get bossMessages => 'Mensajes del patrón';

  @override
  String get bossMessagesHint => 'Lo que te grita cuando llega la hora.';

  @override
  String messageNumber(int number) {
    return 'Mensaje $number';
  }

  @override
  String removeMessage(int number) {
    return 'Quitar mensaje $number';
  }

  @override
  String get addMessage => 'Agregar un mensaje';

  @override
  String get steps => 'Pasos';

  @override
  String get stepsHint => 'Las partes de la tarea, como cada ejercicio.';

  @override
  String stepNumber(int number) {
    return 'Paso $number';
  }

  @override
  String removeStep(int number) {
    return 'Quitar paso $number';
  }

  @override
  String get addStep => 'Agregar un paso';

  @override
  String get howYouDoIt => 'Cómo la haces';

  @override
  String get simpleTask => 'Simple';

  @override
  String get simpleTaskHint =>
      'Una meta y una lista de pasos, sin nadie detrás de ti.';

  @override
  String get supervisedTask => 'Supervisión del patrón';

  @override
  String get supervisedTaskHint =>
      'Te lleva parte por parte, con los descansos. Para cuando de verdad la vas a cumplir.';

  @override
  String get totalTime => 'Tiempo total';

  @override
  String get totalTimeHint =>
      'Incluye los descansos. Se reparte entre las partes sin tiempo propio.';

  @override
  String get restAfterEachPart => 'Descanso después de cada parte';

  @override
  String get restAfterEachPartHint => 'Después de la última no hay.';

  @override
  String get parts => 'Partes';

  @override
  String partNumber(int number) {
    return 'Parte $number';
  }

  @override
  String nameOfPart(int number) {
    return 'Nombre de la parte $number';
  }

  @override
  String get repetitions => 'Repeticiones';

  @override
  String repetitionsOfPart(int number) {
    return 'Repeticiones de la parte $number';
  }

  @override
  String get timeOfItsOwn => 'Tiempo propio';

  @override
  String timeOfItsOwnPart(int number) {
    return 'Tiempo propio, parte $number';
  }

  @override
  String timeOfPart(int number) {
    return 'Tiempo de la parte $number';
  }

  @override
  String restAfterPart(int number) {
    return 'Descanso después de la parte $number';
  }

  @override
  String get ownTimeHint =>
      'Si los dejas vacíos, le toca su parte del tiempo total y el mismo descanso que a las demás.';

  @override
  String movePartUp(int number) {
    return 'Subir la parte $number';
  }

  @override
  String movePartDown(int number) {
    return 'Bajar la parte $number';
  }

  @override
  String duplicatePart(int number) {
    return 'Duplicar la parte $number';
  }

  @override
  String removePart(int number) {
    return 'Quitar la parte $number';
  }

  @override
  String get addPart => 'Agregar una parte';

  @override
  String inTotal(String summary) {
    return 'En total: $summary';
  }

  @override
  String get whenPartTimeEnds => 'Cuando se acaba el tiempo de una parte';

  @override
  String get moveOn => 'Avanzar solo';

  @override
  String get waitForMe => 'Esperarme';

  @override
  String get hoursUnit => 'h';

  @override
  String get minutesUnit => 'min';

  @override
  String get secondsUnit => 's';

  @override
  String minutesOf(String duration) {
    return '$duration, minutos';
  }

  @override
  String secondsOf(String duration) {
    return '$duration, segundos';
  }

  @override
  String partCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count partes',
      one: '1 parte',
    );
    return '$_temp0';
  }

  @override
  String shortRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reps',
      one: '1 rep',
    );
    return '$_temp0';
  }

  @override
  String get partsMissing => 'Agrega al menos una parte';

  @override
  String get tooManyParts => 'Máximo 50 partes. Quita algunas';

  @override
  String partNameless(int number) {
    return 'Ponle nombre o repeticiones a la parte $number';
  }

  @override
  String partBadRepetitions(int number) {
    return 'La parte $number puede tener de 1 a 10,000 repeticiones';
  }

  @override
  String partWithoutTime(int number) {
    return 'La parte $number no tiene tiempo. Pon el tiempo total o uno propio';
  }

  @override
  String partTooShort(int number) {
    return 'A la parte $number le tocan menos de 5 segundos. Dale más tiempo';
  }

  @override
  String partTooLong(int number) {
    return 'La parte $number dura más de 4 horas. Dale menos tiempo';
  }

  @override
  String get restTooLong => 'El descanso puede ser de 4 horas como máximo';

  @override
  String partRestTooLong(int number) {
    return 'El descanso después de la parte $number puede ser de 4 horas como máximo';
  }

  @override
  String get supervisionTooLong =>
      'Dura más de 12 horas, contando los descansos. Ponle menos tiempo';

  @override
  String get usualSchedule => 'Horario habitual';

  @override
  String get usualScheduleHint =>
      'Cuándo toca hacerla, a menos que una rutina diga otra cosa.';

  @override
  String get routinesKeepSchedule =>
      'Las rutinas que ya usan el horario lo conservan.';

  @override
  String get removeUsualSchedule => 'Quitar el horario habitual';

  @override
  String get addUsualSchedule => 'Agregar un horario habitual';

  @override
  String get deleteTask => 'Borrar tarea';

  @override
  String get taskBank => 'Banco de tareas';

  @override
  String get delete => 'Borrar';

  @override
  String deleteNamed(String name) {
    return 'Borrar $name';
  }

  @override
  String deleteQuestion(String name) {
    return '¿Borrar $name?';
  }

  @override
  String get keepIt => 'Conservarla';

  @override
  String get pause => 'Pausar';

  @override
  String pauseRoutine(String routine) {
    return 'Pausar $routine';
  }

  @override
  String get playing => 'Activa';

  @override
  String get routineNotPlayed => 'La rutina no se activó';

  @override
  String get routineNotPaused => 'La rutina no se pausó';

  @override
  String get tasksNotOpened =>
      'No se pudieron abrir tus tareas. Cierra la app y vuelve a abrirla.';

  @override
  String get openingDay => 'Abriendo tu día';

  @override
  String get bossIsQuiet => 'El patrón está callado';

  @override
  String get bossIsQuietHint =>
      'Y no le gusta. Activa una rutina y aquí verás sus tareas del día.';

  @override
  String get chooseRoutine => 'Elegir una rutina';

  @override
  String noAlertsOnDay(String routine, String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': '$routine no tiene alertas los lunes.',
      '2': '$routine no tiene alertas los martes.',
      '3': '$routine no tiene alertas los miércoles.',
      '4': '$routine no tiene alertas los jueves.',
      '5': '$routine no tiene alertas los viernes.',
      '6': '$routine no tiene alertas los sábados.',
      'other': '$routine no tiene alertas los domingos.',
    });
    return '$_temp0';
  }

  @override
  String tasksWithoutAlerts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count tareas no tendrán alertas. Abre la rutina para corregir sus horarios.',
      one:
          '1 tarea no tendrá alertas. Abre la rutina para corregir su horario.',
    );
    return '$_temp0';
  }

  @override
  String openRoutine(String routine) {
    return 'Abrir $routine';
  }

  @override
  String get routinesNotOpened =>
      'No se pudieron abrir tus rutinas. Cierra la app y vuelve a abrirla.';

  @override
  String get openingRoutines => 'Abriendo tus rutinas';

  @override
  String get bossWantsAPlan => 'El patrón quiere un plan';

  @override
  String get bossWantsAPlanHint =>
      'Una rutina es el plan de toda tu semana: qué tareas y a qué hora. Haz una para el trabajo y otra para las vacaciones.';

  @override
  String get createRoutine => 'Crear una rutina';

  @override
  String get newRoutine => 'Nueva rutina';

  @override
  String get nameRoutine => 'Ponle un nombre a tu rutina';

  @override
  String get create => 'Crear';

  @override
  String get routineNotCreated => 'La rutina no se creó';

  @override
  String get nameCopy => 'Ponle un nombre a la copia';

  @override
  String copyOf(String routine) {
    return 'Copia de $routine';
  }

  @override
  String get duplicate => 'Duplicar';

  @override
  String duplicateRoutine(String routine) {
    return 'Duplicar $routine';
  }

  @override
  String get routineNotDuplicated => 'La rutina no se duplicó';

  @override
  String get routineNotDeleted => 'La rutina no se borró';

  @override
  String get deletingRoutine =>
      'El plan desaparecerá. Sus tareas se quedan en tu biblioteca.';

  @override
  String get importRoutine => 'Importar';

  @override
  String importQuestion(String name) {
    return '¿Importar \"$name\"?';
  }

  @override
  String importSummary(String tasks, String days) {
    return '$tasks, $days.';
  }

  @override
  String get importAdds =>
      'Se agrega como rutina nueva. No cambia nada de lo que ya tienes.';

  @override
  String get importNameTaken => 'Ya tienes una rutina con este nombre.';

  @override
  String get routineNotImported => 'La rutina no se importó';

  @override
  String get fileNotOpened => 'No se pudo abrir el archivo';

  @override
  String get fileNotUsable => 'Este archivo no se puede importar';

  @override
  String moreProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Y $count problemas más.',
      one: 'Y 1 problema más.',
    );
    return '$_temp0';
  }

  @override
  String get issueNotJson => 'No es un archivo JSON válido';

  @override
  String get issueTooLarge => 'Pesa más de 1 MB';

  @override
  String get issueNotARoutine => 'No es una rutina de El Patrón';

  @override
  String get issueNewerVersion =>
      'Necesita una versión más nueva de la app. Actualízala e inténtalo de nuevo';

  @override
  String get issueMissing => 'Falta';

  @override
  String get issueWrongType => 'El tipo de valor no es correcto';

  @override
  String get issueUnknownValue =>
      'El valor, o cómo está escrito, no es válido. Las horas van como 08:00';

  @override
  String get issueOutOfRange => 'El número es muy bajo o muy alto';

  @override
  String get issueTooLong => 'El texto es muy largo';

  @override
  String get issueTooMany => 'Hay demasiados';

  @override
  String get issueNotAllowedHere => 'No puede ir aquí';

  @override
  String get issueBadSchedule =>
      'El horario no es válido. Revisa los días, las horas y cómo se repite';

  @override
  String get issueBadSupervision =>
      'Los tiempos de la supervisión no son válidos';

  @override
  String taskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tareas',
      one: '1 tarea',
      zero: 'Sin tareas',
    );
    return '$_temp0';
  }

  @override
  String taskCountAndDuration(String tasks, String duration) {
    return '$tasks. $duration';
  }

  @override
  String get routine => 'Rutina';

  @override
  String get routineNotOpened =>
      'No se pudo abrir esta rutina. Cierra la app y vuelve a abrirla.';

  @override
  String get openingRoutine => 'Abriendo la rutina';

  @override
  String get routineDeleted => 'Esta rutina se borró.';

  @override
  String get routineEmpty => 'Aún no hay nada planeado';

  @override
  String get routineEmptyHint =>
      'Agrega las tareas de tu semana. Un bloque de tiempo, como Trabajo de 08:00 a 16:00, puede tener otras tareas dentro.';

  @override
  String get addTask => 'Agregar una tarea';

  @override
  String get playingNotRead =>
      'No se pudo leer qué rutina está activa, así que esta no se puede activar ni pausar. Cierra la app y vuelve a abrirla.';

  @override
  String get rename => 'Cambiar nombre';

  @override
  String get renameRoutine => 'Cambia el nombre de la rutina';

  @override
  String get routineNotRenamed => 'El nombre de la rutina no se cambió';

  @override
  String get blockEmpty =>
      'Aún no tiene nada dentro. Abre otra tarea para ponerla aquí.';

  @override
  String get noSchedule => 'Sin horario';

  @override
  String get schedule => 'Horario';

  @override
  String taskInRoutine(String task, String routine) {
    return '$task en $routine';
  }

  @override
  String get scheduleNotSaved => 'El horario no se guardó';

  @override
  String get scheduleChangesLost => 'Se perderán tus cambios en este horario.';

  @override
  String get taskNotRead =>
      'No se pudo leer esta tarea. Tus cambios siguen aquí.';

  @override
  String get taskNotOpened =>
      'No se pudo abrir esta tarea. Cierra la app y vuelve a abrirla.';

  @override
  String get openingTask => 'Abriendo la tarea';

  @override
  String get taskGone =>
      'Esta tarea ya no está. Se borró o se sacó de la rutina.';

  @override
  String get whereItApplies => '¿Dónde se aplica?';

  @override
  String whereItAppliesHint(String task) {
    return 'El horario puede cambiar solo aquí o ser el nuevo horario habitual de $task en todas las rutinas que lo usan.';
  }

  @override
  String scheduleNeedsBlock(String block) {
    return 'El horario toma sus días u horas de $block, así que solo funciona en esta rutina.';
  }

  @override
  String get scheduleOnlyHere =>
      'El horario nuevo solo puede aplicarse en esta rutina.';

  @override
  String get onlyInThisRoutine => 'Solo en esta rutina';

  @override
  String get everywhereInherited => 'En todas las rutinas que lo usan';

  @override
  String get takeOut => 'Sacar';

  @override
  String get takeOutOfRoutine => 'Sacar de la rutina';

  @override
  String takeOutQuestion(String task) {
    return '¿Sacar $task de la rutina?';
  }

  @override
  String takingOut(String routine) {
    return 'Sale de $routine, pero se queda en tu biblioteca.';
  }

  @override
  String get takingOutBlock =>
      'Las tareas que tiene dentro se quedan y conservan sus días y horas.';

  @override
  String get taskNotTakenOut => 'La tarea no se sacó de la rutina';

  @override
  String sayWhen(String task) {
    return 'Di cuándo toca $task en esta rutina.';
  }

  @override
  String get theUsualSchedule => 'El horario habitual';

  @override
  String get theUsualScheduleHint =>
      'Sigue los cambios que le hagas en otros lugares.';

  @override
  String get newSchedule => 'Un horario nuevo';

  @override
  String get newScheduleHint => 'Al guardar eliges dónde se aplica.';

  @override
  String get onlyInThisRoutineHint =>
      'No sigue el horario habitual de la tarea.';

  @override
  String get backToUsualSchedule => 'Volver al horario habitual';

  @override
  String get isABlock =>
      'Un bloque de tiempo. Otras tareas de la rutina pueden ir dentro.';

  @override
  String get placeInRoutine => 'Lugar en la rutina';

  @override
  String get notInABlock => 'Sin bloque';

  @override
  String alertsOutsideBlock(String block) {
    return 'Algunas alertas quedan fuera de los días u horas de $block.';
  }

  @override
  String useDaysAndHoursOf(String block) {
    return 'Usar los días y horas de $block';
  }

  @override
  String get libraryNotOpened =>
      'No se pudo abrir tu biblioteca. Cierra la app y vuelve a abrirla.';

  @override
  String get openingLibrary => 'Abriendo tu biblioteca';

  @override
  String get bossHasNothing => 'El patrón no tiene nada que gritarte';

  @override
  String get bossHasNothingHint =>
      'Dale una tarea: algo que quieras hacer, como ir al gimnasio o estudiar inglés. Crea la tuya o toma una del banco.';

  @override
  String get createTask => 'Crear una tarea';

  @override
  String get openTaskBank => 'Abrir el banco de tareas';

  @override
  String get newTask => 'Nueva tarea';

  @override
  String inRoutines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'en $count rutinas',
      one: 'en 1 rutina',
      zero: 'aún sin rutina',
    );
    return '$_temp0';
  }

  @override
  String get pickTask => 'Elige una tarea para cambiarla.';

  @override
  String get taskNotSaved => 'La tarea no se guardó';

  @override
  String get taskNotDeleted => 'La tarea no se borró';

  @override
  String deletingTask(String task, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$task se usa en $count rutinas. También se sacará de ellas.',
      one: '$task se usa en 1 rutina. También se sacará de ella.',
      zero: 'Desaparecerá de tu biblioteca.',
    );
    return '$_temp0';
  }

  @override
  String get bankHint =>
      'Elige una tarea lista para usar y cambia lo que quieras.';

  @override
  String get subjectLanguages => 'Idiomas';

  @override
  String get subjectWork => 'Trabajo';

  @override
  String get subjectHealthyHabits => 'Hábitos saludables';

  @override
  String get subjectFood => 'Comida';

  @override
  String get subjectHome => 'Casa';

  @override
  String get subjectPersonalCare => 'Cuidado personal';

  @override
  String get subjectCalm => 'Calma';

  @override
  String get subjectArtAndMusic => 'Arte y música';

  @override
  String get subjectMoney => 'Dinero';

  @override
  String get subjectPeople => 'Familia y amigos';

  @override
  String get subjectPetsAndPlants => 'Mascotas y plantas';

  @override
  String get search => 'Buscar';

  @override
  String get category => 'Categoría';

  @override
  String get allCategories => 'Todas';

  @override
  String categoryChosen(String category) {
    return 'Categoría: $category';
  }

  @override
  String get noTaskMatches => 'Ninguna tarea coincide con tu búsqueda.';

  @override
  String get showEveryTask => 'Ver todas las tareas';

  @override
  String get yourLibrary => 'Tu biblioteca';

  @override
  String get libraryNotRead => 'No se pudo abrir tu biblioteca.';

  @override
  String get libraryEmpty =>
      'Tu biblioteca está vacía. Toma una tarea del banco o crea una nueva.';

  @override
  String get start => 'Empezar';

  @override
  String startTask(String task) {
    return 'Empezar $task';
  }

  @override
  String get getReady => 'Prepárate';

  @override
  String partOf(int number, int total) {
    return 'Parte $number de $total';
  }

  @override
  String get rest => 'Descanso';

  @override
  String nextPart(String part) {
    return 'Sigue: $part';
  }

  @override
  String get partDone => 'Ya terminé';

  @override
  String get skipRest => 'Saltar descanso';

  @override
  String get addOneMinute => '+1 minuto';

  @override
  String get pauseSupervision => 'Pausa';

  @override
  String get goOn => 'Seguir';

  @override
  String get leaveSupervision => '¿Salir de la supervisión?';

  @override
  String get leavingSupervision =>
      'No se guarda nada. La próxima vez empieza desde la primera parte.';

  @override
  String get stay => 'Quedarme';

  @override
  String get notificationMissing =>
      'Sin permiso no hay notificación con el tiempo y los botones. La supervisión sigue igual, aunque salgas de la app.';

  @override
  String get supervisionFinished => 'Terminaste';

  @override
  String partsDoneOf(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$done de $total partes',
      one: '$done de 1 parte',
    );
    return '$_temp0';
  }

  @override
  String get outOfTheApp => 'Fuera de la app';

  @override
  String get bossStart1 => 'Deja el celular por ahí. Yo de aquí no me muevo.';

  @override
  String get bossStart2 => 'Ya traje mi silla y mi café. Nomás faltas tú.';

  @override
  String get bossStart3 =>
      'Cancelé una carne asada por venir a verte. Que valga la pena.';

  @override
  String get bossPart1 => 'Ándale, que te estoy viendo. Y no parpadeo.';

  @override
  String get bossPart2 => 'Tú a lo tuyo. Yo estoy aquí como plantita.';

  @override
  String get bossPart3 =>
      'Mi abuelita hace esto cargando las bolsas del mandado.';

  @override
  String get bossRest1 => 'Respira. Hoy el aire va por cuenta de la casa.';

  @override
  String get bossRest2 => 'Descansa, pero no te me acomodes.';

  @override
  String get bossRest3 =>
      'Siéntate si quieres. Esa silla también es empleada mía.';

  @override
  String get bossHurry1 => '¿Ya? Ni una sopa instantánea sale tan rápido.';

  @override
  String get bossHurry2 => 'Qué rapidez. Qué casualidad. Qué sospechoso.';

  @override
  String get bossHurry3 =>
      '¿Tan pronto? Si apenas le estaba soplando a mi café.';

  @override
  String get bossInsist1 => '¿Sigues ahí? Ya se me enfrió el café.';

  @override
  String get bossInsist2 => 'Sin prisa. Bueno, con tantita prisa.';

  @override
  String get bossInsist3 => 'Aquí sigo. Ya hasta le puse nombre a la silla.';

  @override
  String get bossEnd1 =>
      '¿Y ahora qué hago con el regaño que ya traía ensayado?';

  @override
  String get bossEnd2 => 'Bien hecho. Si alguien pregunta, yo no dije nada.';

  @override
  String get bossEnd3 => 'No estoy llorando. Es que están picando cebolla.';

  @override
  String get browserSignedIn => 'Listo. Ya puedes volver a El Patrón.';

  @override
  String get browserNotSignedIn =>
      'No iniciaste sesión. Vuelve a El Patrón para intentarlo otra vez.';

  @override
  String get signInWhy =>
      'Con una cuenta, tus tareas y rutinas son las mismas en tu celular y en tu PC.';

  @override
  String get continueWithGoogle => 'Continuar con Google';

  @override
  String get orWithEmail => 'o';

  @override
  String get email => 'Correo';

  @override
  String get password => 'Contraseña';

  @override
  String get showPassword => 'Mostrar contraseña';

  @override
  String get hidePassword => 'Ocultar contraseña';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get oneMoment => 'Un momento…';

  @override
  String get forgotYourPassword => '¿Olvidaste tu contraseña?';

  @override
  String get createAnAccount => 'Crear una cuenta';

  @override
  String get createAccount => 'Crear cuenta';

  @override
  String get createAccountTitle => 'Firma tu contrato';

  @override
  String get createAccountHint =>
      'Escribe tu correo y elige una contraseña. Después escribe el código que llegue a ese correo.';

  @override
  String get passwordLength => 'De 8 a 72 caracteres';

  @override
  String get codeTitle => 'A ver ese código';

  @override
  String codeHint(String email) {
    return 'Escribe el código que llegue a $email.';
  }

  @override
  String get code => 'Código';

  @override
  String get confirm => 'Confirmar';

  @override
  String get noCode =>
      '¿No llega el código? Quizá ya tienes una cuenta: entra con Google o recupera tu contraseña.';

  @override
  String get recoverPassword => 'Recuperar contraseña';

  @override
  String get sendAnotherCode => 'Enviar otro código';

  @override
  String anotherCodeIn(int seconds) {
    return 'Podrás pedir otro código en $seconds s';
  }

  @override
  String get anotherCodeAsked => 'Pediste otro código. Solo sirve el último.';

  @override
  String get neverConfirmed =>
      'Este correo nunca se confirmó, así que le enviamos un código nuevo.';

  @override
  String get forgotTitle => 'A mí también me pasa';

  @override
  String get forgotHint =>
      'Escribe tu correo. Si tiene una cuenta, le llegará un código para elegir una contraseña nueva.';

  @override
  String get sendCode => 'Enviar código';

  @override
  String get newPasswordTitle => 'Que esta no se te olvide';

  @override
  String newPasswordHint(String email) {
    return 'Si $email tiene una cuenta, le llegará un código. Escríbelo aquí y elige una contraseña nueva.';
  }

  @override
  String get newPassword => 'Contraseña nueva';

  @override
  String get saveAndSignIn => 'Guardar y entrar';

  @override
  String get continueInBrowser =>
      'Sigue en el navegador y vuelve aquí cuando termines.';

  @override
  String get typeYourPassword => 'Escribe tu contraseña.';

  @override
  String get typeTheCode => 'Escribe el código del correo.';

  @override
  String get wrongPasswordWithoutCodes =>
      'El correo o la contraseña no son correctos. Revisa los dos o continúa con Google.';

  @override
  String get wrongPassword =>
      'El correo o la contraseña no son correctos. Revisa los dos o recupera tu contraseña.';

  @override
  String get notConfirmedWithoutCodes =>
      'Este correo nunca se confirmó. Continúa con Google usando este correo.';

  @override
  String get notConfirmed =>
      'Este correo nunca se confirmó. Escribe su código o pide otro.';

  @override
  String get wrongCode =>
      'Ese código no es correcto o ya no sirve. Revisa el último correo o pide otro código.';

  @override
  String get codeStillWorks =>
      'Tu código se aceptó y todavía sirve, así que no se envió otro. Escríbelo otra vez.';

  @override
  String get weakPassword => 'Usa una contraseña de 8 a 72 caracteres.';

  @override
  String get invalidEmail =>
      'Revisa tu correo. Debe parecerse a nombre@ejemplo.com.';

  @override
  String get serverNotReached =>
      'No hay conexión con el servidor. Revisa tu internet e inténtalo de nuevo.';

  @override
  String get tooManyAttempts =>
      'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';

  @override
  String get googleCancelled =>
      'No terminaste de entrar con Google. Inténtalo de nuevo o usa tu correo.';

  @override
  String get otherAccount =>
      'Los datos de este dispositivo son de otra cuenta. Primero cierra la sesión de esa.';

  @override
  String get somethingFailed =>
      'Algo falló. Inténtalo de nuevo. Si sigue fallando, cierra la app y vuelve a abrirla.';

  @override
  String get dataNotOpened =>
      'No se pudieron abrir tus datos. Inténtalo de nuevo, o cierra la app y vuelve a abrirla.';

  @override
  String get tryAgain => 'Intentar de nuevo';

  @override
  String get signInUnavailable =>
      'Ahora no se puede iniciar sesión en este dispositivo. Tus datos están a salvo aquí. Cierra la app y vuelve a abrirla más tarde.';

  @override
  String get account => 'Cuenta';

  @override
  String get syncedJustNow => 'Sincronizado hace un momento';

  @override
  String syncedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Sincronizado hace $minutes min',
      one: 'Sincronizado hace 1 min',
    );
    return '$_temp0';
  }

  @override
  String syncedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Sincronizado hace $hours horas',
      one: 'Sincronizado hace 1 hora',
    );
    return '$_temp0';
  }

  @override
  String syncedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Sincronizado hace $days días',
      one: 'Sincronizado hace 1 día',
    );
    return '$_temp0';
  }

  @override
  String get notSyncedYet => 'Aún sin sincronizar';

  @override
  String get syncing => 'Sincronizando…';

  @override
  String waitingForInternet(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Esperando internet, faltan por enviar $count cambios',
      one: 'Esperando internet, falta por enviar 1 cambio',
      zero: 'Esperando internet',
    );
    return '$_temp0';
  }

  @override
  String get signInAgainToSync => 'Vuelve a iniciar sesión para sincronizar';

  @override
  String get sessionEnded =>
      'Tu sesión terminó. Tus datos siguen aquí y tus cambios esperan en este dispositivo.';

  @override
  String get updateAppToSync => 'Actualiza la app para sincronizar';

  @override
  String get syncFailed =>
      'La sincronización falló. Lo volverá a intentar sola.';

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String get syncOff =>
      'La sincronización está apagada en este dispositivo hasta que vuelvas a abrir la app. Tus datos siguen aquí.';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String get deleteAccount => 'Borrar cuenta';

  @override
  String get signOutQuestion => '¿Cerrar sesión?';

  @override
  String get signingOut =>
      'Los datos de tu cuenta se borrarán de este dispositivo. Siguen en tu cuenta, y tus otros dispositivos siguen con la sesión abierta. El idioma, el estilo, los colores y la apariencia se quedan.';

  @override
  String changesWouldBeLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cambios no se pudieron enviar y se perderían.',
      one: '1 cambio no se pudo enviar y se perdería.',
    );
    return '$_temp0';
  }

  @override
  String get staySignedIn => 'Seguir con la sesión';

  @override
  String get notSignedOut => 'No se cerró la sesión';

  @override
  String get deleteAccountQuestion => '¿Borrar tu cuenta?';

  @override
  String get deletingAccount =>
      'No se puede deshacer. Tu cuenta y sus datos se borrarán del servidor y de este dispositivo. Tus otros dispositivos conservan su copia hasta que cierren sesión.';

  @override
  String get removeGoogleAccess =>
      'Si entraste con Google, también puedes quitarle el acceso a El Patrón en tu cuenta de Google, en Seguridad, en tus conexiones con apps de terceros.';

  @override
  String typeEmailToDelete(String email) {
    return 'Escribe $email para confirmar';
  }

  @override
  String get accountNotDeleted => 'No se borró la cuenta';

  @override
  String get chooseWhen => 'Elige cuándo';

  @override
  String leftWithoutWhen(int count, String routines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Después de sincronizar, $count tareas de $routines se quedaron sin días ni horas. No avisarán hasta que elijas cuándo.',
      one:
          'Después de sincronizar, 1 tarea de $routines se quedó sin días ni horas. No avisará hasta que elijas cuándo.',
    );
    return '$_temp0';
  }

  @override
  String get gotIt => 'Entendido';

  @override
  String get deletedElsewhere => 'Se borró en otro dispositivo';

  @override
  String taskDeletedElsewhere(String task) {
    return '$task se borró en otro dispositivo. Puedes guardar lo que escribiste como una tarea nueva, que no estará en las rutinas donde estaba $task.';
  }

  @override
  String get takenOutElsewhere => 'Se sacó en otro dispositivo';

  @override
  String entryTakenOutElsewhere(String task, String routine) {
    return '$task se sacó de $routine en otro dispositivo. Puedes volver a agregarla con lo que elegiste aquí.';
  }

  @override
  String get saveAsNew => 'Guardar como nueva';

  @override
  String get style => 'Estilo';

  @override
  String get mainColor => 'Color principal';

  @override
  String get buttonColor => 'Color de los botones';

  @override
  String get styleComic => 'Cómic';

  @override
  String get stylePixel => 'Pixel art';

  @override
  String get styleNeon => 'Neón';

  @override
  String get styleElegant => 'Elegante';

  @override
  String get originalColor => 'Original';

  @override
  String get colorRed => 'Rojo';

  @override
  String get colorOrange => 'Naranja';

  @override
  String get colorYellow => 'Amarillo';

  @override
  String get colorGreen => 'Verde';

  @override
  String get colorTurquoise => 'Turquesa';

  @override
  String get colorBlue => 'Azul';

  @override
  String get colorPurple => 'Morado';

  @override
  String get colorPink => 'Rosa';

  @override
  String get colorGray => 'Gris';

  @override
  String get styleNotSaved => 'El estilo no se guardó';

  @override
  String get colorNotSaved => 'El color no se guardó';

  @override
  String get howItAlerts => 'Cómo avisa';

  @override
  String get coverTheScreen => 'Cubre la pantalla';

  @override
  String get alertAsNotification => 'Notificación';

  @override
  String get alerts => 'Alertas';

  @override
  String get alertStart => 'Sí, patrón';

  @override
  String get alertSnooze => 'En 5 minutos';

  @override
  String get alertSkip => 'Saltar';

  @override
  String alertIn(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'En $minutes minutos',
      one: 'En 1 minuto',
      zero: 'Ya es hora',
    );
    return '$_temp0';
  }

  @override
  String get alertBlockStarts => 'Ya empieza';

  @override
  String get bossAlert1 =>
      'Ya es hora. Yo puedo esperar, pero me pongo muy intenso.';

  @override
  String get bossAlert2 => 'Ya vi el reloj dos veces. Está de mi lado.';

  @override
  String get bossAlert3 => 'Arriba. Ya me puse el sombrero: esto es oficial.';

  @override
  String get openTheApp => 'Abrir';

  @override
  String get stillHere => 'El Patrón sigue aquí';

  @override
  String get stillHereDetail =>
      'Tus alertas llegan con la ventana cerrada. Para salir, abre la app y ve a Ajustes.';

  @override
  String get alertsOnThisDevice => 'En este dispositivo';

  @override
  String get alertsOn => 'Encendidas';

  @override
  String get alertsOff => 'Apagadas';

  @override
  String get alertsNotSaved => 'No se guardó si las alertas están encendidas';

  @override
  String get tryAlert => 'Probar en 10 segundos';

  @override
  String get tryAlertComing => 'Ya viene…';

  @override
  String get trialTitle => 'Alerta de prueba';

  @override
  String get trialMessage =>
      'Es solo una prueba. Contéstala con cualquier botón.';

  @override
  String get trialNotShown => 'No se pudo mostrar la alerta.';

  @override
  String get alertAlreadyShowing => 'Ya hay una alerta en pantalla.';

  @override
  String get trialSilent =>
      'No se pudo reproducir el sonido. Instala gstreamer1.0-plugins-good (gst-plugins-good en Arch y CachyOS), sal por completo de El Patrón y vuelve a abrirlo.';

  @override
  String get startWithSession => 'Iniciar con la sesión';

  @override
  String get yes => 'Sí';

  @override
  String get no => 'No';

  @override
  String get autostartNotSaved => 'No se guardó el inicio con la sesión';

  @override
  String get appGoesOn =>
      'El Patrón sigue cuando cierras su ventana. Si sales por completo, no hay alertas.';

  @override
  String get quitApp => 'Salir por completo';

  @override
  String get permissionNotifications =>
      'Las notificaciones no están permitidas.';

  @override
  String get permissionFullScreen =>
      'Las alertas no tienen permiso de cubrir la pantalla.';

  @override
  String get permissionOverlay =>
      'El Patrón no tiene permiso de mostrarse sobre otras apps.';

  @override
  String get permissionBattery =>
      'El ahorro de batería puede detener las alertas.';

  @override
  String get permissionExactAlarms =>
      'No se permiten alarmas a una hora exacta.';

  @override
  String get fixPermission => 'Arreglar';

  @override
  String get permissionNotOpened => 'No se abrieron los ajustes del sistema';

  @override
  String get xiaomiSteps =>
      'En un Xiaomi, revisa también lo que ninguna app puede: inicio automático, batería sin restricciones, pantalla de bloqueo y ventanas en segundo plano.';

  @override
  String get alertsAreOff => 'Las alertas están apagadas en este dispositivo.';

  @override
  String get alertsCanFail => 'Las alertas pueden fallar: falta un permiso.';

  @override
  String get alertsCannotNotify =>
      'Las alertas pueden fallar: esta PC no muestra notificaciones.';

  @override
  String get openSettings => 'Abrir Ajustes';

  @override
  String get alertsChannel => 'Alertas que cubren la pantalla';

  @override
  String get alertsAgainChannel => 'Alertas que regresan, sin sonido';

  @override
  String get noticesChannel => 'Alertas como notificación';

  @override
  String get renewTitle => 'Tus alertas se acaban en 2 días';

  @override
  String get renewMessage => 'Abre El Patrón y siguen llegando.';

  @override
  String stepOf(int step, int count) {
    return 'Paso $step de $count';
  }

  @override
  String get skipSteps => 'Saltar';

  @override
  String get allow => 'Permitir';

  @override
  String get allowed => 'Listo';

  @override
  String get nothingToAllow => 'Todo listo por aquí.';

  @override
  String get permissionsNotRead =>
      'No pude revisar los permisos. Los encuentras después en Ajustes.';

  @override
  String get allowNotifications => 'Notificaciones';

  @override
  String get whyNotifications => 'Para avisarte a la hora.';

  @override
  String get allowFullScreen => 'Cubrir la pantalla';

  @override
  String get whyFullScreen => 'Para que no puedas hacerte el que no vio.';

  @override
  String get allowOverlay => 'Mostrarse sobre otras apps';

  @override
  String get whyOverlay => 'Para aparecer aunque estés en otra cosa.';

  @override
  String get allowBattery => 'Batería sin límites';

  @override
  String get whyBattery => 'Para que el ahorro de energía no me duerma.';

  @override
  String get allowExactAlarms => 'Alarmas a la hora exacta';

  @override
  String get whyExactAlarms => 'Para llegar puntual, no más o menos.';

  @override
  String get next => 'Siguiente';

  @override
  String get welcomeTitle => 'Soy El Patrón';

  @override
  String get welcomeWhy =>
      'Tú dices qué quieres lograr. Yo me encargo de que no se te olvide.';

  @override
  String get welcomeWorkTitle => 'Así le hacemos';

  @override
  String get welcomeRoutine => 'Armas tu rutina: qué tareas y a qué hora.';

  @override
  String get welcomeAlerts =>
      'Te aviso cuando toca, aunque estés en otra cosa.';

  @override
  String get welcomePlan => 'Ves el plan de tu día, tarea por tarea.';

  @override
  String get welcomeSupervision =>
      'Te superviso mientras la haces. Sin parpadear.';

  @override
  String get welcomeDeviceTitle => 'Déjame hacer mi trabajo';

  @override
  String get whyStartWithSession => 'Para avisarte desde que prendes la PC.';
}
