#ifndef RUNNER_ALERT_WINDOW_H_
#define RUNNER_ALERT_WINDOW_H_

#include <gtk/gtk.h>

// Whether this process is an alert, which --alert says.
gboolean alert_window_is_asked(char** arguments);

// Ends this process when the app that started it ends in any way.
void alert_window_end_with_app();

// Makes @window cover the monitor that --monitor=N says, over everything else.
// Without that monitor, or in a desktop that does not allow it, it is an
// ordinary window in full screen. Must run before @window is realized: a layer
// cannot be made from an ordinary window.
void alert_window_cover(GtkWindow* window, char** arguments);

#endif  // RUNNER_ALERT_WINDOW_H_
