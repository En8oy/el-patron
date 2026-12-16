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
    'bank-squats': BankTexts(
      name: '20 squats',
      messages: [
        'Twenty squats. Sitting down does not count as half.',
        'Down like you dropped a coin. Twenty coins.',
      ],
    ),
    'bank-plank': BankTexts(
      name: 'Plank',
      messages: [
        'Two minutes of plank. They will feel like a whole meeting.',
        'Elbows down, back straight. Do not negotiate with the floor.',
      ],
    ),
    'bank-run': BankTexts(
      name: 'Go for a run',
      messages: [
        'Run. Nobody is chasing you. Yet.',
        'The shoes are by the door. They are getting bored.',
      ],
      steps: [
        'Warm up, 5 minutes',
        'Run, 20 minutes',
        'Walk to cool down, 5 minutes',
      ],
    ),
    'bank-bike': BankTexts(
      name: 'Ride a bike',
      messages: [
        'That bicycle is not a coat rack. Ride it.',
        'Two wheels, two legs, no excuses.',
      ],
    ),
    'bank-yoga': BankTexts(
      name: 'Yoga',
      messages: [
        'Breathe. Bend. Try not to make that noise.',
        'Find your balance. I will wait by the mat.',
      ],
    ),
    'bank-dance': BankTexts(
      name: 'Dance',
      messages: [
        'Three songs. Move everything. Nobody is looking, except me.',
        'Dance as if the neighbors had gone on vacation.',
      ],
    ),
    'bank-conversation': BankTexts(
      name: 'Conversation practice',
      messages: [
        'Talk to a person. A real one, with a face.',
        'Make mistakes out loud. Those are the ones you remember.',
      ],
      steps: [
        'Choose a topic',
        'Talk without switching to your language',
        'Write down the words you were missing',
      ],
    ),
    'bank-song-lyrics': BankTexts(
      name: 'Learn the lyrics of a song',
      messages: [
        'You have sung that song wrong for years. Today we fix it.',
        'Learn what it says. You may be surprised, or ashamed.',
      ],
      steps: [
        'Listen without reading',
        'Read the lyrics and look up the words',
        'Sing it',
      ],
    ),
    'bank-foreign-journal': BankTexts(
      name: 'Write in another language',
      messages: [
        'Tell me about your day. In the other language, do not cheat.',
        'Five lines. The verbs are watching you.',
      ],
    ),
    'bank-foreign-podcast': BankTexts(
      name: 'Listen to a podcast in another language',
      messages: [
        'Put on your headphones. Understanding half of it is a start.',
        'Let them talk fast. Your ear needs to toughen up.',
      ],
    ),
    'bank-online-course': BankTexts(
      name: 'Take an online course',
      messages: [
        'You paid for that course. The course remembers.',
        'One lesson. Not the trailer of the lesson. The lesson.',
      ],
      steps: [
        'Watch one lesson',
        'Do its exercise',
        'Write down what you learned',
      ],
    ),
    'bank-flashcards': BankTexts(
      name: 'Study flashcards',
      messages: [
        'Shuffle the cards. This is the only game I allow.',
        'Front, think, back. Looking first is cheating.',
      ],
    ),
    'bank-practice-problems': BankTexts(
      name: 'Solve practice problems',
      messages: [
        'Reading the answer is not solving it. Pencil.',
        'Five problems. They are smaller than yours.',
      ],
    ),
    'bank-homework': BankTexts(
      name: 'Do your homework',
      messages: [
        'Homework. The dog already said it will not take the blame.',
        'Start it today. Tomorrow you will thank me, in silence.',
      ],
    ),
    'bank-teach-it': BankTexts(
      name: 'Explain what you learned',
      messages: [
        'Explain it to me as if I were five. Careful, I ask questions.',
        'If you cannot explain it, you do not know it. Let us see.',
      ],
      steps: [
        'Choose something from this week',
        'Explain it out loud in simple words',
        'Look up what you could not explain',
      ],
    ),
    'bank-deep-work': BankTexts(
      name: 'Deep work',
      messages: [
        'Ninety minutes, one thing. The chat will survive without you.',
        'Close the door. If there is no door, close the tabs.',
      ],
      steps: [
        'Choose one task',
        'Silence notifications',
        'Work on it without switching',
        'Write down where you stopped',
      ],
    ),
    'bank-active-break': BankTexts(
      name: 'Take a break',
      messages: [
        'Get up. The chair also needs a rest from you.',
        'Five minutes away from the screen. All screens.',
      ],
    ),
    'bank-close-the-day': BankTexts(
      name: 'Close the workday',
      messages: [
        'Before you run: what did you finish today?',
        'Leave it written. Tomorrow you will not remember a thing.',
      ],
      steps: [
        'Write down what you finished',
        'Write down what is left',
        'Close everything',
      ],
    ),
    'bank-weekly-review': BankTexts(
      name: 'Review the week',
      messages: [
        'Friday. Let us see the accounts of the week, you and I.',
        'What went well, what did not, and whose fault it was. Briefly.',
      ],
      steps: ['What went well', 'What did not', 'What changes next week'],
    ),
    'bank-look-for-a-job': BankTexts(
      name: 'Look for a job',
      messages: [
        'Send that application. The worst they can say is nothing.',
        'Two good applications beat twenty copied ones.',
      ],
      steps: [
        'Choose two openings',
        'Adapt your resume',
        'Send it',
        'Write down where you applied',
      ],
    ),
    'bank-medicine': BankTexts(
      name: 'Take your medicine',
      messages: [
        'Your medicine. With this one I do not joke.',
        'Take it now, not "in a minute". I know your minutes.',
      ],
    ),
    'bank-rest-your-eyes': BankTexts(
      name: 'Rest your eyes',
      messages: [
        'Look out the window for a while. The far part, not the glass.',
        'Blink. You forgot again, right?',
      ],
    ),
    'bank-no-phone': BankTexts(
      name: 'An hour without the phone',
      messages: [
        'Put the phone in a drawer. Yes, I know I live in it.',
        'One hour. Nobody is going to become famous without you.',
      ],
    ),
    'bank-posture': BankTexts(
      name: 'Check your posture',
      messages: [
        'Back straight. You look like a question mark.',
        'Shoulders down. They are not earrings.',
      ],
    ),
    'bank-breakfast': BankTexts(
      name: 'Eat breakfast',
      messages: [
        'Breakfast. Coffee with nothing is not breakfast, it is a cry for help.',
        'Sit down and eat. Standing by the fridge does not count.',
      ],
    ),
    'bank-eat-fruit': BankTexts(
      name: 'Eat fruit',
      messages: [
        'A fruit. The flavor of the soda does not count.',
        'That banana has one day left. Do something.',
      ],
    ),
    'bank-cook': BankTexts(
      name: 'Cook at home',
      messages: [
        'Today you cook. The delivery driver deserves a day off.',
        'Turn on the stove. Stay near it, please.',
      ],
      steps: [
        'Choose a recipe',
        'Take everything out',
        'Cook',
        'Wash what you used',
      ],
    ),
    'bank-plan-meals': BankTexts(
      name: 'Plan the meals of the week',
      messages: [
        '"What do we eat?" Answer it seven times today and rest.',
        'Make the menu. Staring into the fridge is not a menu.',
      ],
      steps: [
        'See what is left in the fridge',
        'Choose the meals',
        'Make the shopping list',
      ],
    ),
    'bank-groceries': BankTexts(
      name: 'Buy groceries',
      messages: [
        'To the store. With a list, and after eating.',
        'Vegetables go in the cart. The bag of chips walks alone.',
      ],
    ),
    'bank-lunch-for-tomorrow': BankTexts(
      name: 'Prepare food for tomorrow',
      messages: [
        'Tomorrow at two you will be hungry and I will not be there. Prepare it.',
        'Fill that container. And find its lid, if it exists.',
      ],
    ),
    'bank-make-the-bed': BankTexts(
      name: 'Make the bed',
      messages: [
        'Make the bed. The first win of the day, and it is easy.',
        'That is not a bed, it is a crime scene. Fix it.',
      ],
    ),
    'bank-wash-dishes': BankTexts(
      name: 'Wash the dishes',
      messages: [
        'Those dishes are not soaking. They are abandoned.',
        'Soap, sponge, courage.',
      ],
    ),
    'bank-tidy-up': BankTexts(
      name: 'Tidy up for 15 minutes',
      messages: [
        'Fifteen minutes. Whatever is on the floor does not live there.',
        'Start with the chair full of clothes. You know which one.',
      ],
    ),
    'bank-laundry': BankTexts(
      name: 'Do the laundry',
      messages: [
        'Laundry. Smelling the shirt to decide is not a system.',
        'Wash, dry, fold. The last one exists too.',
      ],
      steps: ['Separate the colors', 'Wash', 'Dry', 'Fold and put away'],
    ),
    'bank-trash': BankTexts(
      name: 'Take out the trash',
      messages: [
        'The trash does not walk out by itself. I checked.',
        'Take it out before it asks for a room of its own.',
      ],
    ),
    'bank-clean-bathroom': BankTexts(
      name: 'Clean the bathroom',
      messages: [
        'The bathroom. Somebody has to, and I am the boss.',
        'Gloves on. You have faced worse in the office.',
      ],
      steps: ['Toilet', 'Shower', 'Sink and mirror', 'Floor'],
    ),
    'bank-brush-teeth': BankTexts(
      name: 'Brush your teeth',
      messages: [
        'Two minutes. The back ones are teeth too.',
        'Brush. The dentist charges more than I shout.',
      ],
    ),
    'bank-shower': BankTexts(
      name: 'Take a shower',
      messages: [
        'To the shower. I say it with affection, and from a distance.',
        'Water and soap. The concert is optional.',
      ],
    ),
    'bank-skin-care': BankTexts(
      name: 'Take care of your skin',
      messages: [
        'Wash that face. You only got one.',
        'Cream. Cheaper than regret.',
      ],
    ),
    'bank-sunscreen': BankTexts(
      name: 'Put on sunscreen',
      messages: [
        'Sunscreen. You are not a lizard.',
        'Also when it is cloudy. The sun does not take days off.',
      ],
    ),
    'bank-clothes-for-tomorrow': BankTexts(
      name: "Get tomorrow's clothes ready",
      messages: [
        'Choose the clothes now, while your brain still works.',
        'Both socks. From the same pair, if possible.',
      ],
    ),
    'bank-breathe': BankTexts(
      name: 'Breathe',
      messages: [
        'In, out. You have done it all your life, now do it well.',
        'Three minutes. The world will not end. If it does, I will tell you.',
      ],
      steps: [
        'Breathe in, 4 seconds',
        'Hold, 4 seconds',
        'Breathe out, 6 seconds',
      ],
    ),
    'bank-meditate': BankTexts(
      name: 'Meditate',
      messages: [
        'Sit down and think about nothing. Not about me either.',
        'Ten minutes of silence. It is hard for me too.',
      ],
    ),
    'bank-journal': BankTexts(
      name: 'Write in your journal',
      messages: [
        'Write down what happened today. I do not read, I only give orders.',
        'Put it on paper, so it stops spinning in your head.',
      ],
    ),
    'bank-gratitude': BankTexts(
      name: 'Three good things today',
      messages: [
        'Three good things from today. Surviving me counts as one.',
        'Something went well today. Think harder.',
      ],
    ),
    'bank-do-nothing': BankTexts(
      name: 'Do nothing',
      messages: [
        'I order you to do nothing. Do not get used to it.',
        'Twenty minutes without being useful. You can do it.',
      ],
    ),
    'bank-instrument': BankTexts(
      name: 'Practice an instrument',
      messages: [
        'That instrument is not furniture. Play it.',
        'Again, slower. The neighbors already learned it, you have not.',
      ],
      steps: [
        'Tune and warm up',
        'The difficult part, slowly',
        'A whole piece, for pleasure',
      ],
    ),
    'bank-draw': BankTexts(
      name: 'Draw',
      messages: [
        'Draw something. If it looks like a potato, say it was a potato.',
        'Pencil and paper. The eraser is also allowed.',
      ],
    ),
    'bank-creative-writing': BankTexts(
      name: 'Write a story',
      messages: [
        'That novel is not going to write itself.',
        'One page. Bad ones count too, they can be fixed.',
      ],
    ),
    'bank-photo': BankTexts(
      name: 'Take a photo you like',
      messages: [
        'Go out and look for a photo. Your food does not count.',
        'Look first, shoot later. The photo, I mean.',
      ],
    ),
    'bank-crafts': BankTexts(
      name: 'Make something with your hands',
      messages: [
        'Finish that project. The box has been saying "soon" for a year.',
        'Glue, paper, wood, yarn. Choose your weapon.',
      ],
    ),
    'bank-record-expenses': BankTexts(
      name: 'Write down what you spent',
      messages: [
        'What did you spend today? All of it. That one too.',
        'The small expenses also talk. Write them down.',
      ],
    ),
    'bank-review-budget': BankTexts(
      name: 'Review your budget',
      messages: [
        'Let us see those numbers. Do not close your eyes.',
        'The money did not disappear. It went somewhere. Investigate.',
      ],
      steps: [
        'See how much came in',
        'See how much went out',
        'Decide one thing to change',
      ],
    ),
    'bank-pay-bills': BankTexts(
      name: 'Check what has to be paid',
      messages: [
        'Electricity, water, internet. In that order you will miss them.',
        'Pay before the date. Late fees do not even say thank you.',
      ],
    ),
    'bank-save-money': BankTexts(
      name: 'Put money aside',
      messages: [
        'Put something aside today. Even if it is little, it is yours.',
        'Pay yourself first. Then the rest, in line.',
      ],
    ),
    'bank-subscriptions': BankTexts(
      name: 'Check your subscriptions',
      messages: [
        'You pay for things you do not even open. Find them.',
        'Cancel one today. It will not cry.',
      ],
    ),
    'bank-call-family': BankTexts(
      name: 'Call your family',
      messages: [
        'Call home. A thumbs up is not a conversation.',
        'They ask about you. I have nothing good to tell them, call them.',
      ],
    ),
    'bank-write-to-a-friend': BankTexts(
      name: 'Write to a friend',
      messages: [
        'That message you left unanswered three weeks ago. That one.',
        'Say hello first. Somebody has to be the mature one.',
      ],
    ),
    'bank-time-together': BankTexts(
      name: 'Time with the people you love',
      messages: [
        'An hour with your people. Without phones on the table.',
        'Work does not hug. Go with your people.',
      ],
    ),
    'bank-play-with-kids': BankTexts(
      name: 'Play with the kids',
      messages: [
        'Today they are the boss. I respect ranks.',
        'On the floor, with the toys. Your back will forgive you.',
      ],
    ),
    'bank-plan-outing': BankTexts(
      name: 'Plan to see someone',
      messages: [
        '"We should get together" needs a date. Set it.',
        'Day, time and place. Without that, it is just a wish.',
      ],
      steps: ['Choose who', 'Propose a day, a time and a place'],
    ),
    'bank-feed-pet': BankTexts(
      name: 'Feed your pet',
      messages: [
        'Somebody is staring at their empty plate. And at you.',
        'Serve the food. There it is, the only employee who never complains.',
      ],
    ),
    'bank-walk-the-dog': BankTexts(
      name: 'Walk the dog',
      messages: [
        'The leash. They already heard it, there is no way back.',
        'To the street, both of you. One of you will be very happy.',
      ],
    ),
    'bank-play-with-pet': BankTexts(
      name: 'Play with your pet',
      messages: [
        'Throw the ball. Then throw it again. And again.',
        'Fifteen minutes. For them it is the event of the day.',
      ],
    ),
    'bank-clean-pet-area': BankTexts(
      name: "Clean your pet's space",
      messages: [
        'You know that smell. So does the neighbor.',
        'They do not know how to use a broom. You do.',
      ],
    ),
    'bank-water-plants': BankTexts(
      name: 'Water the plants',
      messages: [
        'The plant is not sleeping. Water.',
        'Water them, but without drowning them. There are two ways to lose.',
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
        'Pareces silla de jardín doblada. Estírate.',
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
        'Elige tres cosas que vas a terminar',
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
    'bank-squats': BankTexts(
      name: '20 sentadillas',
      messages: [
        'Veinte sentadillas. Sentarte en la silla no cuenta como media.',
        'Baja como si se te cayera una moneda. Veinte monedas.',
      ],
    ),
    'bank-plank': BankTexts(
      name: 'Plancha',
      messages: [
        'Dos minutos de plancha. Se sienten como una junta completa.',
        'Codos al piso, espalda recta. Con el piso no se negocia.',
      ],
    ),
    'bank-run': BankTexts(
      name: 'Salir a correr',
      messages: [
        'Corre. Nadie te persigue. Todavía.',
        'Los tenis están junto a la puerta. Ya se aburrieron.',
      ],
      steps: [
        'Calentamiento, 5 minutos',
        'Corre, 20 minutos',
        'Camina para enfriar, 5 minutos',
      ],
    ),
    'bank-bike': BankTexts(
      name: 'Andar en bici',
      messages: [
        'Esa bicicleta no es un perchero. Súbete.',
        'Dos ruedas, dos piernas, cero pretextos.',
      ],
    ),
    'bank-yoga': BankTexts(
      name: 'Yoga',
      messages: [
        'Respira. Dóblate. Trata de no hacer ese ruido.',
        'Encuentra tu equilibrio. Te espero junto al tapete.',
      ],
    ),
    'bank-dance': BankTexts(
      name: 'Bailar',
      messages: [
        'Tres canciones. Mueve todo. Nadie te ve, solo yo.',
        'Baila como si los vecinos se hubieran ido de vacaciones.',
      ],
    ),
    'bank-conversation': BankTexts(
      name: 'Practicar conversación',
      messages: [
        'Habla con una persona. De las de verdad, con cara.',
        'Equivócate en voz alta. Esos errores sí se recuerdan.',
      ],
      steps: [
        'Elige un tema',
        'Habla sin cambiar a tu idioma',
        'Apunta las palabras que te faltaron',
      ],
    ),
    'bank-song-lyrics': BankTexts(
      name: 'Aprender la letra de una canción',
      messages: [
        'Llevas años cantando mal esa canción. Hoy se arregla.',
        'Entérate de qué dice. A lo mejor te sorprende, o te da pena.',
      ],
      steps: [
        'Escúchala sin leer',
        'Lee la letra y busca las palabras',
        'Cántala',
      ],
    ),
    'bank-foreign-journal': BankTexts(
      name: 'Escribir en otro idioma',
      messages: [
        'Cuéntame tu día. En el otro idioma, sin trampas.',
        'Cinco renglones. Los verbos te están viendo.',
      ],
    ),
    'bank-foreign-podcast': BankTexts(
      name: 'Escuchar un podcast en otro idioma',
      messages: [
        'Ponte los audífonos. Entender la mitad ya es un comienzo.',
        'Que hablen rápido. Tu oído tiene que curtirse.',
      ],
    ),
    'bank-online-course': BankTexts(
      name: 'Avanzar en un curso en línea',
      messages: [
        'Ese curso ya lo pagaste. El curso se acuerda.',
        'Una lección. No el avance de la lección. La lección.',
      ],
      steps: [
        'Ve una lección',
        'Haz su ejercicio',
        'Escribe lo que aprendiste',
      ],
    ),
    'bank-flashcards': BankTexts(
      name: 'Estudiar con tarjetas',
      messages: [
        'Baraja las tarjetas. Es el único juego que permito.',
        'Lees, piensas y volteas. Voltear antes es trampa.',
      ],
    ),
    'bank-practice-problems': BankTexts(
      name: 'Resolver ejercicios',
      messages: [
        'Leer la respuesta no es resolverlo. Agarra el lápiz.',
        'Cinco ejercicios. Son problemas más chicos que los tuyos.',
      ],
    ),
    'bank-homework': BankTexts(
      name: 'Hacer la tarea',
      messages: [
        'La tarea. El perro ya avisó que no se echa la culpa.',
        'Empiézala hoy. Mañana me lo agradeces, en silencio.',
      ],
    ),
    'bank-teach-it': BankTexts(
      name: 'Explicar lo que aprendiste',
      messages: [
        'Explícamelo como si tuviera cinco años. Ojo, yo sí pregunto.',
        'Si no lo puedes explicar, no te lo sabes. A ver.',
      ],
      steps: [
        'Elige algo de esta semana',
        'Explícalo en voz alta con palabras sencillas',
        'Busca lo que no pudiste explicar',
      ],
    ),
    'bank-deep-work': BankTexts(
      name: 'Trabajo sin interrupciones',
      messages: [
        'Noventa minutos, una sola cosa. El chat sobrevive sin ti.',
        'Cierra la puerta. Si no hay puerta, cierra las pestañas.',
      ],
      steps: [
        'Elige una sola tarea',
        'Silencia las notificaciones',
        'Trabaja en ella sin cambiar a otra',
        'Apunta en qué te quedaste',
      ],
    ),
    'bank-active-break': BankTexts(
      name: 'Hacer una pausa',
      messages: [
        'Párate. La silla también necesita descansar de ti.',
        'Cinco minutos lejos de la pantalla. De todas las pantallas.',
      ],
    ),
    'bank-close-the-day': BankTexts(
      name: 'Cerrar el día de trabajo',
      messages: [
        'Antes de que huyas: ¿qué terminaste hoy?',
        'Déjalo escrito. Mañana no te vas a acordar de nada.',
      ],
      steps: ['Apunta lo que terminaste', 'Apunta lo que falta', 'Cierra todo'],
    ),
    'bank-weekly-review': BankTexts(
      name: 'Revisar la semana',
      messages: [
        'Viernes. Vamos a hacer cuentas de la semana, tú y yo.',
        'Qué salió bien, qué no y de quién fue la culpa. Rapidito.',
      ],
      steps: ['Qué salió bien', 'Qué no salió', 'Qué cambia la próxima semana'],
    ),
    'bank-look-for-a-job': BankTexts(
      name: 'Buscar trabajo',
      messages: [
        'Manda esa solicitud. Lo peor que puede pasar es que te dejen en visto.',
        'Dos solicitudes bien hechas valen más que veinte copiadas.',
      ],
      steps: [
        'Elige dos vacantes',
        'Adapta tu currículum',
        'Mándalo',
        'Apunta a dónde lo mandaste',
      ],
    ),
    'bank-medicine': BankTexts(
      name: 'Tomar la medicina',
      messages: [
        'Tu medicina. Con esto no bromeo.',
        'Tómatela ya, no «ahorita». Ya conozco tus ahoritas.',
      ],
    ),
    'bank-rest-your-eyes': BankTexts(
      name: 'Descansar la vista',
      messages: [
        'Mira un rato por la ventana. Lo de lejos, no el vidrio.',
        'Parpadea. Se te había olvidado, ¿verdad?',
      ],
    ),
    'bank-no-phone': BankTexts(
      name: 'Una hora sin celular',
      messages: [
        'Guarda el celular en un cajón. Sí, ya sé que ahí vivo yo.',
        'Una hora. Nadie se va a hacer famoso sin ti.',
      ],
    ),
    'bank-posture': BankTexts(
      name: 'Corregir la postura',
      messages: [
        'Espalda derecha. Pareces signo de interrogación.',
        'Baja los hombros. No son aretes.',
      ],
    ),
    'bank-breakfast': BankTexts(
      name: 'Desayunar',
      messages: [
        'A desayunar. Un café solo no es desayuno, es un grito de ayuda.',
        'Siéntate y come. De pie frente al refri no cuenta.',
      ],
    ),
    'bank-eat-fruit': BankTexts(
      name: 'Comer fruta',
      messages: [
        'Una fruta. El sabor del refresco no cuenta.',
        'A ese plátano le queda un día. Haz algo.',
      ],
    ),
    'bank-cook': BankTexts(
      name: 'Cocinar en casa',
      messages: [
        'Hoy cocinas tú. El repartidor merece un día libre.',
        'Prende la estufa. Y no te alejes mucho, por favor.',
      ],
      steps: [
        'Elige una receta',
        'Saca todo lo que lleva',
        'Cocina',
        'Lava lo que usaste',
      ],
    ),
    'bank-plan-meals': BankTexts(
      name: 'Planear las comidas de la semana',
      messages: [
        '«¿Qué comemos?» Contéstalo siete veces hoy y descansa.',
        'Haz el menú. Abrir el refri a ver qué hay no es un menú.',
      ],
      steps: [
        'Revisa qué queda en el refri',
        'Elige las comidas',
        'Haz la lista del súper',
      ],
    ),
    'bank-groceries': BankTexts(
      name: 'Ir al súper',
      messages: [
        'Al súper. Con lista, y sin hambre.',
        'Las verduras van en el carrito. Las papitas no se suben solas.',
      ],
    ),
    'bank-lunch-for-tomorrow': BankTexts(
      name: 'Preparar la comida de mañana',
      messages: [
        'Mañana a las dos vas a tener hambre y prisa. Prepárala hoy.',
        'Llena ese tóper. Y encuentra su tapa, si es que existe.',
      ],
    ),
    'bank-make-the-bed': BankTexts(
      name: 'Tender la cama',
      messages: [
        'Tiende la cama. Primera victoria del día, y es de las fáciles.',
        'Eso no es una cama, es la escena de un crimen. Arréglala.',
      ],
    ),
    'bank-wash-dishes': BankTexts(
      name: 'Lavar los trastes',
      messages: [
        'Esos trastes no están remojándose. Están abandonados.',
        'Jabón, esponja y valor.',
      ],
    ),
    'bank-tidy-up': BankTexts(
      name: 'Recoger 15 minutos',
      messages: [
        'Quince minutos. Lo que está en el piso no vive ahí.',
        'Empieza por la silla de la ropa. Ya sabes cuál.',
      ],
    ),
    'bank-laundry': BankTexts(
      name: 'Lavar la ropa',
      messages: [
        'A lavar. Oler la playera para decidir no es un sistema.',
        'Lavar, secar y doblar. Sí, lo último también existe.',
      ],
      steps: ['Separa los colores', 'Lava', 'Tiende o seca', 'Dobla y guarda'],
    ),
    'bank-trash': BankTexts(
      name: 'Sacar la basura',
      messages: [
        'La basura no sale caminando. Ya revisé.',
        'Sácala antes de que pida su propio cuarto.',
      ],
    ),
    'bank-clean-bathroom': BankTexts(
      name: 'Lavar el baño',
      messages: [
        'Toca lavar el baño. Alguien tiene que hacerlo, y yo soy el patrón.',
        'Ponte los guantes. Cosas peores has visto en la oficina.',
      ],
      steps: ['Taza', 'Regadera', 'Lavabo y espejo', 'Piso'],
    ),
    'bank-brush-teeth': BankTexts(
      name: 'Lavarte los dientes',
      messages: [
        'Dos minutos. Las muelas de atrás también cuentan.',
        'Cepíllate. El dentista cobra más de lo que yo grito.',
      ],
    ),
    'bank-shower': BankTexts(
      name: 'Bañarte',
      messages: [
        'A bañarse. Te lo digo con cariño, y de lejitos.',
        'Agua y jabón. El concierto es opcional.',
      ],
    ),
    'bank-skin-care': BankTexts(
      name: 'Cuidarte la piel',
      messages: [
        'Lávate esa cara. Solo te dieron una.',
        'Crema. Sale más barata que arrepentirse.',
      ],
    ),
    'bank-sunscreen': BankTexts(
      name: 'Ponerte protector solar',
      messages: [
        'Protector solar. No eres lagartija.',
        'También si está nublado. El sol no descansa.',
      ],
    ),
    'bank-clothes-for-tomorrow': BankTexts(
      name: 'Preparar la ropa de mañana',
      messages: [
        'Elige la ropa ahorita, que todavía te funciona la cabeza.',
        'Los dos calcetines. Del mismo par, si se puede.',
      ],
    ),
    'bank-breathe': BankTexts(
      name: 'Respirar',
      messages: [
        'Adentro, afuera. Lo haces desde que naciste, ahora hazlo bien.',
        'Tres minutos. No se va a acabar el mundo. Si se acaba, te aviso.',
      ],
      steps: [
        'Toma aire, 4 segundos',
        'Aguanta, 4 segundos',
        'Suelta el aire, 6 segundos',
      ],
    ),
    'bank-meditate': BankTexts(
      name: 'Meditar',
      messages: [
        'Siéntate y no pienses en nada. Tampoco en mí.',
        'Diez minutos de silencio. A mí también me cuesta.',
      ],
    ),
    'bank-journal': BankTexts(
      name: 'Escribir en tu diario',
      messages: [
        'Escribe qué pasó hoy. Yo no leo, yo nomás doy órdenes.',
        'Ponlo por escrito, para que deje de darte vueltas en la cabeza.',
      ],
    ),
    'bank-gratitude': BankTexts(
      name: 'Tres cosas buenas de hoy',
      messages: [
        'Tres cosas buenas de hoy. Aguantarme cuenta como una.',
        'Algo salió bien hoy. Piénsale.',
      ],
    ),
    'bank-do-nothing': BankTexts(
      name: 'No hacer nada',
      messages: [
        'Te ordeno no hacer nada. No te acostumbres.',
        'Veinte minutos sin servir para nada. Tú puedes.',
      ],
    ),
    'bank-instrument': BankTexts(
      name: 'Practicar un instrumento',
      messages: [
        'Ese instrumento no es un mueble. Tócalo.',
        'Otra vez, más lento. Los vecinos ya se la saben, tú no.',
      ],
      steps: [
        'Afina y calienta',
        'La parte difícil, despacio',
        'Una pieza completa, por gusto',
      ],
    ),
    'bank-draw': BankTexts(
      name: 'Dibujar',
      messages: [
        'Dibuja algo. Si te sale una papa, dices que era una papa.',
        'Lápiz y papel. También se vale borrar.',
      ],
    ),
    'bank-creative-writing': BankTexts(
      name: 'Escribir una historia',
      messages: [
        'Esa novela no se va a escribir sola.',
        'Una página. Las malas también cuentan, luego se arreglan.',
      ],
    ),
    'bank-photo': BankTexts(
      name: 'Tomar una foto que te guste',
      messages: [
        'Sal a buscar una foto. La de tu comida no cuenta.',
        'Primero mira, luego dispara. La foto, digo.',
      ],
    ),
    'bank-crafts': BankTexts(
      name: 'Hacer algo con las manos',
      messages: [
        'Termina ese proyecto. La caja lleva un año diciendo «ya mero».',
        'Pegamento, papel, madera, estambre. Elige tu arma.',
      ],
    ),
    'bank-record-expenses': BankTexts(
      name: 'Anotar tus gastos',
      messages: [
        '¿Cuánto gastaste hoy? Todo. Ese también.',
        'Los gastos hormiga ya hicieron hormiguero. Anótalos.',
      ],
    ),
    'bank-review-budget': BankTexts(
      name: 'Revisar tu presupuesto',
      messages: [
        'A ver esos números. No cierres los ojos.',
        'El dinero no desapareció. Se fue a algún lado. Investiga.',
      ],
      steps: [
        'Revisa cuánto entró',
        'Revisa cuánto salió',
        'Decide una cosa que vas a cambiar',
      ],
    ),
    'bank-pay-bills': BankTexts(
      name: 'Revisar qué hay que pagar',
      messages: [
        'Luz, agua, internet. En ese orden los vas a extrañar.',
        'Paga antes de la fecha. Los recargos ni las gracias dan.',
      ],
    ),
    'bank-save-money': BankTexts(
      name: 'Ahorrar',
      messages: [
        'Aparta algo hoy. Aunque sea poquito, es tuyo.',
        'Primero te pagas a ti. Los demás, que hagan fila.',
      ],
    ),
    'bank-subscriptions': BankTexts(
      name: 'Revisar tus suscripciones',
      messages: [
        'Pagas cosas que ni abres. Encuéntralas.',
        'Cancela una hoy. No va a llorar.',
      ],
    ),
    'bank-call-family': BankTexts(
      name: 'Llamar a tu familia',
      messages: [
        'Llama a tu casa. Un pulgar arriba no es una conversación.',
        'Preguntan por ti y ya no sé qué decirles. Llámales.',
      ],
    ),
    'bank-write-to-a-friend': BankTexts(
      name: 'Escribirle a una amistad',
      messages: [
        'Ese mensaje que dejaste en visto hace tres semanas. Ese.',
        'Saluda tú primero. Alguien tiene que dar el paso.',
      ],
    ),
    'bank-time-together': BankTexts(
      name: 'Tiempo con los tuyos',
      messages: [
        'Una hora con tu gente. Sin celulares en la mesa.',
        'El trabajo no abraza. Vete con los tuyos.',
      ],
    ),
    'bank-play-with-kids': BankTexts(
      name: 'Jugar con los niños',
      messages: [
        'Hoy mandan ellos. Yo respeto los rangos.',
        'Al piso, con los juguetes. Tu espalda te perdonará.',
      ],
    ),
    'bank-plan-outing': BankTexts(
      name: 'Organizar una salida',
      messages: [
        '«A ver cuándo nos vemos» necesita fecha. Pónsela.',
        'Día, hora y lugar. Sin eso es puro deseo.',
      ],
      steps: ['Elige con quién', 'Propón día, hora y lugar'],
    ),
    'bank-feed-pet': BankTexts(
      name: 'Darle de comer a tu mascota',
      messages: [
        'Alguien está mirando su plato vacío. Y luego a ti.',
        'Sirve la comida. Esa mirada ya es una demanda laboral.',
      ],
    ),
    'bank-walk-the-dog': BankTexts(
      name: 'Pasear al perro',
      messages: [
        'La correa. Ya la oyó, no hay vuelta atrás.',
        'A la calle, los dos. Uno de ustedes va a ir feliz.',
      ],
    ),
    'bank-play-with-pet': BankTexts(
      name: 'Jugar con tu mascota',
      messages: [
        'Lanza la pelota. Luego otra vez. Y otra.',
        'Quince minutos. Para tu mascota es el evento del día.',
      ],
    ),
    'bank-clean-pet-area': BankTexts(
      name: 'Limpiar el espacio de tu mascota',
      messages: [
        'Ese olor lo conoces. El vecino también.',
        'Tu mascota no sabe usar la escoba. Tú sí.',
      ],
    ),
    'bank-water-plants': BankTexts(
      name: 'Regar las plantas',
      messages: [
        'La planta no está dormida. Échale agua.',
        'Riégalas, pero no las ahogues. Hay dos maneras de perder.',
      ],
    ),
  },
};
