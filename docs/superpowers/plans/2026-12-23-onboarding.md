# Onboarding Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La primera vez en un dispositivo, El Patrón se presenta por pasos, ayuda con los permisos y termina en un login rediseñado.

**Architecture:** `WelcomeScreen` decide entre la presentación y el login, y lleva el paso actual. Los pasos y el login comparten una página nueva, `BossPage`. Permisos e inicio con la sesión usan los `AlertOptions` que ya existen; no se toca Kotlin ni la base de datos.

**Tech Stack:** Flutter 3.50.3, shadcn_ui, drift, gen-l10n. Sin dependencias nuevas.

**Spec:** `docs/superpowers/specs/2026-12-23-onboarding-design.md`

## Global Constraints

- Código, comentarios y commits en inglés. Todo texto visible, en `app_en.arb` y `app_es.arb`, seguido de `flutter gen-l10n`.
- Nada bloquea: saltar o seguir sin permisos siempre funciona.
- Cuatro estilos, claro y oscuro, controles de 44 × 44 o más. Sin animación si el sistema las apaga.
- Los comandos se corren desde `app`. Commits como pide `.gitmessage`, con la línea `Co-Authored-By`.
- Al empezar, copiar este plan a `docs/superpowers/plans/2026-12-23-onboarding.md`.

## Review Focus

- Alguien que ya usaba la app actualiza y luego cierra sesión: ve el login, no la presentación (tarea 4).
- "Atrás" de Android en el código o en Google dentro del login: retrocede una sola cosa, no dos (tarea 4).
- No se pueden leer los permisos: se dice y se puede seguir (tarea 3).
- Pantalla de 320 × 568 con texto al 200 %: todo se alcanza con scroll, nada se corta (tareas 2 y 4).
- El permiso se niega o se vuelve sin darlo: sigue pendiente, con su botón activo (tarea 3).

---

### Task 1: Recordar que ya se vio

**Files:** Modify `lib/data/settings_repository.dart`; Test `test/data/settings_repository_test.dart`

**Produces:** `Future<bool> onboardingSeen()` y `Future<void> setOnboardingSeen()`, con la clave `onboarding_seen`, igual que `closingTold`.

- [ ] Prueba `remembers that the onboarding was seen`: `false` al inicio; tras guardarlo, `true` también en otro `SettingsRepository(db)`.
- [ ] Correr `flutter test test/data/settings_repository_test.dart`: falla porque no existe el método.
- [ ] Implementar y correr de nuevo: pasa.
- [ ] Commit `feat: remember that the onboarding was seen`.

### Task 2: La página con El Patrón y el login nuevo

**Files:** Create `lib/components/boss_page.dart`, `lib/components/step_progress.dart`; Modify `lib/components/boss.dart`, `lib/screens/sign_in_screen.dart`, los `.arb`; Test `test/components/boss_page_test.dart`, `test/screens/sign_in_test.dart`

**Produces:**
- `typedef Progress = ({int step, int count})`, con `step` desde 1.
- `StepProgress(Progress progress)`: puntos, y "Paso 2 de 4" / "Step 2 of 4" para lectores de pantalla.
- `BossPage({Key? scrollKey, Progress? progress, required BossTemper temper, BossPose? pose, required String title, bool isName = false, String? subtitle, VoidCallback? onBack, VoidCallback? onSkip, required List<Widget> children})`.
- `Boss` recibe `bool onBand = false` y lo pasa a su dibujo.
- `SignInScreen` recibe `Progress? progress`. Si no es null, el atrás del sistema en su primer paso llama a `onBack`.

**Aspecto:**
- Celular: franja del color principal con progreso, El Patrón de cuerpo entero (180 px), título y subtítulo; el contenido va debajo.
- Desde `wideWindow` (900): dos mitades. La franja ocupa la izquierda a toda la altura, con El Patrón de 320 px; el contenido va centrado a la derecha, de `narrowPageWidth` como máximo.
- Con menos de 640 px de alto, solo la cara, de 96 px.
- Login: `watching` con `hips` en el primer paso; `suspicious`, solo la cara, en código y contraseña. No cambian campos, textos ni comportamiento.

- [ ] Pruebas de `BossPage`: `puts the boss beside the content in a wide window`, `above it on a phone`, `reads the progress aloud`, y `fits 320 by 568 with text at 200%` sin excepciones y con `expectReachableControls`, en los dos idiomas.
- [ ] Prueba del login: `shows the boss, and keeps its fields`; encuentra `Boss`, Google, correo y contraseña.
- [ ] Correrlas: fallan. Implementar y cambiar `NarrowPage` por `BossPage` en `SignInScreen`.
- [ ] Correr `flutter test test/components test/screens/sign_in_test.dart`: pasan, también las anteriores.
- [ ] Commit `feat: show the boss on the sign-in`.

### Task 3: El paso de este dispositivo

**Files:** Create `lib/components/device_setup.dart`, `lib/components/reads_when_shown.dart`; Modify `lib/components/alerts_section.dart`, los `.arb`; Test `test/components/device_setup_test.dart`

**Produces:**
- `mixin ReadsWhenShown`: el `_ReadsWhenShown` de `alerts_section.dart`, movido sin cambios.
- `DeviceSetup({required AlertOptions options})` y `static bool DeviceSetup.isNeeded(AlertOptions options)`: verdadero si hay `permissions` o `autostart`.

**Comportamiento:**
- Android: una fila por permiso que faltaba al abrir, con su porqué y el botón "Permitir". Al volver a la app se leen otra vez; los dados quedan con palomita y "Listo".
- Sin faltantes: "Todo listo por aquí." Si falla la lectura: "No pude revisar los permisos. Los encuentras después en Ajustes."
- Siempre en Android, la nota `xiaomiSteps` que ya existe.
- Linux: el selector "Iniciar con la sesión" con Sí y No, como en Ajustes.

**Porqués (es):**
- Notificaciones: "Para avisarte a la hora."
- Pantalla completa: "Para que no puedas hacerte el que no vio."
- Sobre otras apps: "Para aparecer aunque estés en otra cosa."
- Batería: "Para que el ahorro de energía no me duerma."
- Alarmas exactas: "Para llegar puntual, no más o menos."

- [ ] Pruebas con permisos y autostart falsos: `lists only what is missing`; `marks a permission once given` (cambia la lista y manda `AppLifecycleState.resumed`); `keeps one that was denied`; `goes on when they cannot be read`; `starts with the session on Linux`; `is not needed without permissions or autostart`.
- [ ] Correrlas: fallan. Implementar.
- [ ] Correr `flutter test test/components/device_setup_test.dart test/components/alerts_section_test.dart`: pasan.
- [ ] Commit `feat: set up the device step by step`.

### Task 4: La presentación, conectada a la app

**Files:** Create `lib/screens/welcome_screen.dart`; Modify `lib/app.dart`, los `.arb`; Test `test/screens/welcome_test.dart`, y las pruebas que abren sin sesión

**Consumes:** todo lo anterior.

**Produces:** `WelcomeScreen({required SettingsRepository settings, required AlertOptions options, required AuthApi auth, required DateTime Function() now, required bool emailCodes})`. En `app.dart` toma el lugar de `SignInScreen` para `SignedOut`.

**Pasos (es):**
1. `proud`, `hips`. "Soy El Patrón" / "Tú dices qué quieres lograr. Yo me encargo de que no se te olvide."
2. `watching`, `fist`. "Así trabajamos", con tres líneas: "Armas tu rutina: qué tareas y a qué hora." "Te aviso cuando toca, aunque estés en otra cosa." "Te superviso mientras la haces. Sin parpadear."
3. `suspicious`, `hat`. "Déjame hacer mi trabajo", con `DeviceSetup`. Solo si `isNeeded`; en Windows quedan 3 pasos. En Windows, la segunda línea del paso 2 es "Ves el plan de tu día, tarea por tarea.", porque ahí aún no hay alertas.
4. `SignInScreen` con progreso.

**Reglas:**
- Botones "Siguiente" y "Atrás"; "Saltar" arriba. Saltar va a la cuenta, y su "Atrás" regresa al paso donde se saltó.
- Se guarda como vista al llegar a la cuenta. También al abrir la app con sesión, en `_openAccount`, para quien actualiza.
- Mientras se lee, solo el fondo. Si no se puede leer, el login; si no se puede guardar, se sigue igual.
- El atrás del sistema retrocede un paso; en el primero sale de la app.

- [ ] Pruebas: `goes through every step to the account`; `skips to the account and comes back`; `has three steps without a device to set up`; `is not shown again`; `shows it again when closed halfway`; `goes straight to the sign-in after signing out`; `goes back one thing at a time from a code`; `shows the sign-in when the choice cannot be read`; `fits every window, style and language` (320 × 568 al 200 %, 390 × 844, 1200 × 800).
- [ ] Correr `flutter test test/screens/welcome_test.dart`: fallan. Implementar.
- [ ] En `sign_in_test.dart` y `styles_test.dart`, guardar la presentación como vista antes de abrir.
- [ ] Correr `flutter analyze` y `flutter test`: sin avisos y todo pasa.
- [ ] Commit `feat: introduce the app before the sign-in`.

### Task 5: Verlo de verdad y documentarlo

**Files:** Modify `README.md`

- [ ] Correrla en Linux con una carpeta de datos temporal, para no tocar tu cuenta ni tus rutinas. Revisar capturas de cada paso, ancho y angosto, claro y oscuro, en los cuatro estilos, y corregir lo que se vea mal.
- [ ] `flutter build apk --debug` compila. Si hay un celular conectado, probar los permisos ahí solo con tu permiso; si no, reportarlo como no probado.
- [ ] Añadir al README, en "Your account", que la primera vez la app se presenta y ofrece los permisos.
- [ ] Commit `docs: tell about the onboarding`.
