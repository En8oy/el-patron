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
  String get thenNoRoutine => 'Después ninguna rutina queda activa.';

  @override
  String get thenItKeepsPlaying => 'Después sigue activa.';

  @override
  String thenRoutineReturns(String routine) {
    return 'Después vuelve $routine.';
  }

  @override
  String get untilYouChangeIt => 'Hasta que la cambies.';

  @override
  String untilDay(String day, String afterwards) {
    return 'Hasta el $day. $afterwards';
  }

  @override
  String deletingPlaying(String routine) {
    return '$routine está activa. Sin ella, ninguna rutina queda activa.';
  }

  @override
  String deletingPlayingUntil(String routine, String day, String next) {
    return '$routine está activa. Sin ella, ninguna rutina queda activa hasta que termine el $day. Después vuelve $next.';
  }

  @override
  String playRoutine(String routine) {
    return 'Activar $routine';
  }

  @override
  String get howLong => '¿Por cuánto tiempo?';

  @override
  String get untilIChangeIt => 'Hasta que la cambie';

  @override
  String get untilIChangeItHint => 'Páusala o activa otra cuando quieras.';

  @override
  String get untilADay => 'Hasta el día que elija';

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
  String get frequencyEvery => 'Cada';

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
      'Escribes lo que hiciste. Sin nota, no terminas.';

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
}
