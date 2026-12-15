import 'language.dart';

/// What a task of the bank says in one language.
class BankTexts {
  const BankTexts({
    required this.name,
    required this.messages,
    this.steps = const [],
  });

  final String name;
  final List<String> messages;
  final List<String> steps;
}

/// The texts of every task of the bank, by id, in each language. The tasks
/// themselves are in `task_bank.dart`.
const bankTexts = <AppLanguage, Map<String, BankTexts>>{
  AppLanguage.english: {
    'bank-leg-day': BankTexts(
      name: 'Leg day',
      messages: [
        'Leg day. The stairs already know you are coming.',
        'Nobody skips leg day in this office.',
      ],
      steps: [
        'Warm up, 5 minutes',
        'Squats, 4 sets of 10',
        'Lunges, 3 sets of 12',
        'Glute bridges, 3 sets of 15',
        'Calf raises, 3 sets of 15',
        'Stretch, 5 minutes',
      ],
    ),
    'bank-push-ups': BankTexts(
      name: '10 push-ups',
      messages: [
        'Ten push-ups. The floor has been asking about you.',
        'Down, up, ten times. I will count, slowly.',
      ],
    ),
    'bank-stretching': BankTexts(
      name: 'Stretching',
      messages: [
        'You are folded like a lawn chair. Stretch.',
        'Reach for your toes. Wave at them if they are too far.',
      ],
      steps: ['Neck and shoulders', 'Back', 'Hips', 'Legs'],
    ),
    'bank-language-practice': BankTexts(
      name: 'Language practice',
      messages: [
        'I want to hear verbs. Conjugated ones.',
        'Today you speak. Tomorrow they understand you. Maybe.',
      ],
      steps: [
        'Listen to something short',
        'Repeat it out loud',
        'Write five sentences of your own',
      ],
    ),
    'bank-vocabulary-review': BankTexts(
      name: 'Vocabulary review',
      messages: [
        'Yesterday you knew that word. Where did you leave it?',
        'Ten minutes with your words. They miss you.',
      ],
    ),
    'bank-foreign-show': BankTexts(
      name: 'Watch a show without subtitles',
      messages: [
        'Yes, I am ordering you to watch television. Without subtitles.',
        'Tell me the plot later. I will know if you made it up.',
      ],
    ),
    'bank-focused-study': BankTexts(
      name: 'Focused study',
      messages: [
        'Fifty minutes, one subject. The phone can wait in the hall.',
        'Sit. Open the book. Amaze me.',
      ],
      steps: [
        'Put the phone out of reach',
        'Choose one topic',
        'Study it',
        'Write down what you learned',
      ],
    ),
    'bank-read': BankTexts(
      name: 'Read',
      messages: [
        'That book has been holding your page for weeks. Respect it.',
        'Twenty minutes of reading. Captions do not count.',
      ],
    ),
    'bank-review-notes': BankTexts(
      name: 'Review your notes',
      messages: [
        'You wrote it. Now find out what it says.',
        'Your notes from this week want a meeting with you.',
      ],
    ),
    'bank-work': BankTexts(
      name: 'Work',
      messages: [
        'The office is open. Look busy, or better, be busy.',
        'Eight hours. I brought my own chair.',
      ],
    ),
    'bank-plan-the-day': BankTexts(
      name: 'Plan the day',
      messages: [
        'What is the plan? "We will see" is not a plan.',
        'Three things for today. Not thirty. Three.',
      ],
      steps: [
        'Look at the calendar',
        'Choose three things to finish',
        'Decide which one goes first',
      ],
    ),
    'bank-check-email': BankTexts(
      name: 'Check email',
      messages: [
        'Open the inbox. Answer, file, close. In and out.',
        'Somebody is "just following up". Make their day.',
      ],
    ),
    'bank-drink-water': BankTexts(
      name: 'Drink water',
      messages: [
        'Water. The clear one. No, coffee does not count.',
        'Even my cactus drinks more than you.',
      ],
    ),
    'bank-walk': BankTexts(
      name: 'Go for a walk',
      messages: [
        'Outside. The sun has been asking for you by name.',
        'Walk. The sofa will be there when you return. I checked.',
      ],
    ),
    'bank-bedtime': BankTexts(
      name: 'Go to bed on time',
      messages: [
        'Bed. The internet will still be there tomorrow.',
        'One more episode? I was not born yesterday. Lights out.',
      ],
      steps: [
        'Set the alarm for tomorrow',
        'Leave the phone away from the bed',
        'Lights out',
      ],
    ),
  },
  AppLanguage.spanish: {
    'bank-leg-day': BankTexts(
      name: 'Día de pierna',
      messages: [
        'Hoy toca pierna. Las escaleras ya saben que vienes.',
        'En esta oficina nadie se salta el día de pierna.',
      ],
      steps: [
        'Calentamiento, 5 minutos',
        'Sentadillas, 4 series de 10',
        'Desplantes, 3 series de 12',
        'Puentes de glúteo, 3 series de 15',
        'Elevaciones de pantorrilla, 3 series de 15',
        'Estiramiento, 5 minutos',
      ],
    ),
    'bank-push-ups': BankTexts(
      name: '10 lagartijas',
      messages: [
        'Diez lagartijas. El piso anda preguntando por ti.',
        'Abajo, arriba, diez veces. Yo cuento, y cuento despacio.',
      ],
    ),
    'bank-stretching': BankTexts(
      name: 'Estiramiento',
      messages: [
        'Estás más doblado que silla de jardín. Estírate.',
        'Tócate la punta de los pies. Si no llegas, salúdalos de lejos.',
      ],
      steps: ['Cuello y hombros', 'Espalda', 'Cadera', 'Piernas'],
    ),
    'bank-language-practice': BankTexts(
      name: 'Practicar idiomas',
      messages: [
        'Quiero oír verbos. Y bien conjugados.',
        'Hoy hablas. Mañana te entienden. A lo mejor.',
      ],
      steps: [
        'Escucha algo corto',
        'Repítelo en voz alta',
        'Escribe cinco frases tuyas',
      ],
    ),
    'bank-vocabulary-review': BankTexts(
      name: 'Repasar vocabulario',
      messages: [
        'Ayer te sabías esa palabra. ¿Dónde la dejaste?',
        'Diez minutos con tus palabras. Te extrañan.',
      ],
    ),
    'bank-foreign-show': BankTexts(
      name: 'Ver una serie sin subtítulos',
      messages: [
        'Sí, te estoy ordenando ver la tele. Sin subtítulos.',
        'Luego me cuentas de qué trató. Si lo inventas, me voy a dar cuenta.',
      ],
    ),
    'bank-focused-study': BankTexts(
      name: 'Estudio concentrado',
      messages: [
        'Cincuenta minutos, una sola materia. El celular espera en el pasillo.',
        'Siéntate. Abre el libro. Sorpréndeme.',
      ],
      steps: [
        'Deja el celular lejos',
        'Elige un solo tema',
        'Estúdialo',
        'Escribe lo que aprendiste',
      ],
    ),
    'bank-read': BankTexts(
      name: 'Leer',
      messages: [
        'Ese libro lleva semanas cuidándote la página. Respétalo.',
        'Veinte minutos de lectura. Los memes no cuentan.',
      ],
    ),
    'bank-review-notes': BankTexts(
      name: 'Repasar tus notas',
      messages: [
        'Tú lo escribiste. Ahora averigua qué dice.',
        'Tus notas de la semana quieren una junta contigo.',
      ],
    ),
    'bank-work': BankTexts(
      name: 'Trabajo',
      messages: [
        'La oficina está abierta. Haz como que trabajas. O mejor, trabaja.',
        'Ocho horas. Yo traje mi propia silla.',
      ],
    ),
    'bank-plan-the-day': BankTexts(
      name: 'Planear el día',
      messages: [
        '¿Cuál es el plan? «Ahí vemos» no es un plan.',
        'Tres cosas para hoy. No treinta. Tres.',
      ],
      steps: [
        'Revisa el calendario',
        'Elige tres cosas por terminar',
        'Decide cuál va primero',
      ],
    ),
    'bank-check-email': BankTexts(
      name: 'Revisar el correo',
      messages: [
        'Abre el correo. Contesta, archiva y cierra. Entras y sales.',
        'Alguien «nomás quería dar seguimiento». Hazle el día.',
      ],
    ),
    'bank-drink-water': BankTexts(
      name: 'Tomar agua',
      messages: [
        'Agua. La transparente. No, el café no cuenta.',
        'Hasta mi cactus toma más agua que tú.',
      ],
    ),
    'bank-walk': BankTexts(
      name: 'Salir a caminar',
      messages: [
        'Para afuera. El sol anda preguntando por ti.',
        'Camina. El sillón va a seguir ahí cuando vuelvas. Ya revisé.',
      ],
    ),
    'bank-bedtime': BankTexts(
      name: 'Dormir a tiempo',
      messages: [
        'A la cama. El internet va a seguir ahí mañana.',
        '¿Un capítulo más? No nací ayer. Apaga la luz.',
      ],
      steps: [
        'Pon la alarma de mañana',
        'Deja el celular lejos de la cama',
        'Apaga la luz',
      ],
    ),
  },
};
