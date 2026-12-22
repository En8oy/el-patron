#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "alert_window.h"
#include "flutter/generated_plugin_registrant.h"
#include "notifications.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;

  // Null in an alert, like the channel.
  GtkWindow* window;
  // Talks with lib/device/linux_desktop.dart.
  FlMethodChannel* channel;

  // Whether Flutter has something to show.
  gboolean is_drawn;
  // Whether the window stays hidden until someone opens the app.
  gboolean in_background;
  // Whether closing the window hides it, instead of ending the app.
  gboolean hides_on_close;
  // Whether it asks Dart first, where it would hide it.
  gboolean asks_on_close;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  self->is_drawn = TRUE;
  if (!self->in_background) {
    gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
  }
}

// The file of the icon that is installed beside the program, or null. The
// caller frees it.
static gchar* icon_file() {
  g_autofree gchar* program = g_file_read_link("/proc/self/exe", nullptr);
  if (program == nullptr) return nullptr;
  g_autofree gchar* folder = g_path_get_dirname(program);
  return g_build_filename(folder, "data", "app_icon.png", nullptr);
}

// Without the file, the desktop shows its own icon.
static void set_icon(GtkWindow* window) {
  g_autofree gchar* icon = icon_file();
  if (icon == nullptr) return;
  gtk_window_set_icon_from_file(window, icon, nullptr);
}

// Shows the window of the app, in front, also if it was hidden.
static void show_window(MyApplication* self) {
  self->in_background = FALSE;
  // Otherwise its first frame shows it.
  if (self->is_drawn) {
    gtk_window_present(self->window);
  }
}

// Hides the window of the app, which goes on, and tells Dart.
static void hide_window(MyApplication* self) {
  if (!gtk_widget_get_visible(GTK_WIDGET(self->window))) {
    return;
  }
  gtk_widget_hide(GTK_WIDGET(self->window));
  fl_method_channel_invoke_method(self->channel, "hidden", nullptr, nullptr,
                                  nullptr, nullptr);
}

// Handles the closing of the window before Flutter, which ends the app.
static gboolean delete_event_cb(GtkWidget* window, GdkEvent* event,
                                gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (!self->hides_on_close) {
    return FALSE;
  }
  if (self->asks_on_close) {
    fl_method_channel_invoke_method(self->channel, "closeAsked", nullptr,
                                    nullptr, nullptr, nullptr);
  } else {
    hide_window(self);
  }
  return TRUE;
}

// Tells Dart that a monitor came or went.
static void monitors_changed_cb(MyApplication* self) {
  fl_method_channel_invoke_method(self->channel, "monitorsChanged", nullptr,
                                  nullptr, nullptr, nullptr);
}

// The ids of the monitors, in the order of their numbers. Each one keeps its id
// while it is there, and no other gets it later. The caller frees the list.
static FlValue* monitor_ids(GdkDisplay* display) {
  static const char kId[] = "el-patron-id";
  static int last_id = 0;
  FlValue* ids = fl_value_new_list();
  for (int i = 0; i < gdk_display_get_n_monitors(display); i++) {
    GObject* monitor = G_OBJECT(gdk_display_get_monitor(display, i));
    int id = GPOINTER_TO_INT(g_object_get_data(monitor, kId));
    if (id == 0) {
      id = ++last_id;
      g_object_set_data(monitor, kId, GINT_TO_POINTER(id));
    }
    fl_value_append_take(ids, fl_value_new_int(id));
  }
  return ids;
}

// Does what linux_desktop.dart asks.
static void method_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                           gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  GDBusConnection* bus =
      g_application_get_dbus_connection(G_APPLICATION(self));
  const gchar* method = fl_method_call_get_name(call);
  if (strcmp(method, "notify") == 0) {
    g_autofree gchar* icon = icon_file();
    notifications_show(bus, call, icon == nullptr ? "" : icon);
  } else if (strcmp(method, "closeNotification") == 0) {
    notifications_close(bus, call);
  } else if (strcmp(method, "monitorIds") == 0) {
    g_autoptr(FlValue) ids =
        monitor_ids(gtk_widget_get_display(GTK_WIDGET(self->window)));
    fl_method_call_respond_success(call, ids, nullptr);
  } else if (strcmp(method, "hideOnClose") == 0) {
    self->hides_on_close = fl_value_get_bool(fl_method_call_get_args(call));
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (strcmp(method, "askOnClose") == 0) {
    self->asks_on_close = fl_value_get_bool(fl_method_call_get_args(call));
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (strcmp(method, "hideWindow") == 0) {
    hide_window(self);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else if (strcmp(method, "showWindow") == 0) {
    show_window(self);
    fl_method_call_respond_success(call, nullptr, nullptr);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  // The app was opened again.
  if (self->window != nullptr) {
    show_window(self);
    return;
  }

  const gboolean is_alert =
      alert_window_is_asked(self->dart_entrypoint_arguments);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "El Patrón");
  set_icon(window);
  if (is_alert) {
    alert_window_cover(window, self->dart_entrypoint_arguments);
  } else {
    self->window = window;
    // Before the view is realized, which is when Flutter connects its own.
    g_signal_connect(window, "delete-event", G_CALLBACK(delete_event_cb), self);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  // An alert only shows its screen.
  if (!is_alert) {
    fl_register_plugins(FL_PLUGIN_REGISTRY(view));

    g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
    self->channel = fl_method_channel_new(
        fl_engine_get_binary_messenger(fl_view_get_engine(view)),
        "dev.elpatron.app/linux", FL_METHOD_CODEC(codec));
    fl_method_channel_set_method_call_handler(self->channel, method_call_cb,
                                              self, nullptr);
    notifications_listen(g_application_get_dbus_connection(application),
                         self->channel);

    GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
    g_signal_connect_swapped(display, "monitor-added",
                             G_CALLBACK(monitors_changed_cb), self);
    g_signal_connect_swapped(display, "monitor-removed",
                             G_CALLBACK(monitors_changed_cb), self);
  }

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  if (alert_window_is_asked(self->dart_entrypoint_arguments)) {
    alert_window_end_with_app();
    // There is one for each monitor, besides the app.
    g_application_set_flags(application, G_APPLICATION_NON_UNIQUE);
  } else {
    self->in_background =
        g_strv_contains(self->dart_entrypoint_arguments, "--background");
  }

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  // In the app that is already open this shows its window, which nobody asked
  // for in the background.
  if (!self->in_background || !g_application_get_is_remote(application)) {
    g_application_activate(application);
  }
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->channel);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  // Without flags there is a single one: opening it again shows its window.
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     nullptr));
}
