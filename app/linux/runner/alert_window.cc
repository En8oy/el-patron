#include "alert_window.h"

#include <csignal>
#include <cstdlib>
#include <cstring>

#include <gtk-layer-shell.h>
#include <sys/prctl.h>
#include <unistd.h>

// The code of a process whose monitor went away. lib/alerts/linux_alerts.dart
// has it too.
static const int kMonitorGone = 14;

gboolean alert_window_is_asked(char** arguments) {
  return g_strv_contains(arguments, "--alert");
}

void alert_window_end_with_app() {
  // Dart also ends with its standard input, which covers an app that dies
  // before this line, but not an alert that hangs.
  prctl(PR_SET_PDEATHSIG, SIGKILL);
}

// The number of the monitor to cover, or -1 without one.
static int asked_monitor(char** arguments) {
  static const char kPrefix[] = "--monitor=";
  for (char** argument = arguments; *argument != nullptr; argument++) {
    if (g_str_has_prefix(*argument, kPrefix)) {
      return atoi(*argument + strlen(kPrefix));
    }
  }
  return -1;
}

// Nobody would see a layer without its monitor. The app starts another process
// if the monitor comes back.
static void monitor_removed_cb(GdkDisplay* display, GdkMonitor* removed,
                               gpointer covered) {
  if (removed == covered) {
    // At once: there is nothing to save, and quitting has no code of its own.
    _exit(kMonitorGone);
  }
}

void alert_window_cover(GtkWindow* window, char** arguments) {
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  const int number = asked_monitor(arguments);
  GdkMonitor* monitor =
      number >= 0 && number < gdk_display_get_n_monitors(display)
          ? gdk_display_get_monitor(display, number)
          : nullptr;

  if (monitor == nullptr || !gtk_layer_is_supported()) {
    gtk_window_set_keep_above(window, TRUE);
    if (monitor == nullptr) {
      gtk_window_fullscreen(window);
    } else {
      gtk_window_fullscreen_on_monitor(window, gtk_window_get_screen(window),
                                       number);
    }
    return;
  }

  gtk_layer_init_for_window(window);
  gtk_layer_set_namespace(window, "el-patron");
  gtk_layer_set_layer(window, GTK_LAYER_SHELL_LAYER_OVERLAY);
  gtk_layer_set_monitor(window, monitor);
  // Also over the bars of the desktop.
  gtk_layer_set_exclusive_zone(window, -1);
  for (int edge = 0; edge < GTK_LAYER_SHELL_EDGE_ENTRY_NUMBER; edge++) {
    gtk_layer_set_anchor(window, static_cast<GtkLayerShellEdge>(edge), TRUE);
  }
  // Only one can own the keyboard, so the others do not compete for it.
  gtk_layer_set_keyboard_mode(window,
                              number == 0
                                  ? GTK_LAYER_SHELL_KEYBOARD_MODE_EXCLUSIVE
                                  : GTK_LAYER_SHELL_KEYBOARD_MODE_ON_DEMAND);
  g_signal_connect(display, "monitor-removed", G_CALLBACK(monitor_removed_cb),
                   monitor);
}
