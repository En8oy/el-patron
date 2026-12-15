#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk-layer-shell.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  FlMethodChannel* platform_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Returns the monitor given by --monitor when --alert is present, or -1 when
// the app should open as an ordinary window.
static int alert_monitor(char** arguments) {
  if (!g_strv_contains(arguments, "--alert")) {
    return -1;
  }
  for (char** argument = arguments; *argument != nullptr; argument++) {
    if (g_str_has_prefix(*argument, "--monitor=")) {
      return atoi(*argument + strlen("--monitor="));
    }
  }
  return 0;
}

// Makes the window cover a whole monitor. Must run before it is realized,
// because a layer surface cannot be created from an ordinary window.
static void cover_monitor(GtkWindow* window, int index) {
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  GdkMonitor* monitor = gdk_display_get_monitor(display, index);
  if (monitor == nullptr) {
    g_warning("Monitor %d does not exist", index);
    exit(1);
  }

  if (!gtk_layer_is_supported()) {
    gtk_window_set_keep_above(window, TRUE);
    gtk_window_fullscreen_on_monitor(
        window, gtk_widget_get_screen(GTK_WIDGET(window)), index);
    return;
  }

  gtk_layer_init_for_window(window);
  gtk_layer_set_namespace(window, "el-patron");
  gtk_layer_set_layer(window, GTK_LAYER_SHELL_LAYER_OVERLAY);
  gtk_layer_set_monitor(window, monitor);
  gtk_layer_set_exclusive_zone(window, -1);
  for (int edge = 0; edge < GTK_LAYER_SHELL_EDGE_ENTRY_NUMBER; edge++) {
    gtk_layer_set_anchor(window, static_cast<GtkLayerShellEdge>(edge), TRUE);
  }
  // Only one surface can own the keyboard, so the alerts must not compete.
  gtk_layer_set_keyboard_mode(window,
                              index == 0
                                  ? GTK_LAYER_SHELL_KEYBOARD_MODE_EXCLUSIVE
                                  : GTK_LAYER_SHELL_KEYBOARD_MODE_ON_DEMAND);
}

// The desktop's identifier for our notification, or 0 when there is none.
static guint32 notification_id = 0;

static GVariant* call_notifications(const char* method, GVariant* parameters,
                                    const GVariantType* reply_type,
                                    GError** error) {
  g_autoptr(GDBusConnection) bus =
      g_bus_get_sync(G_BUS_TYPE_SESSION, nullptr, error);
  if (bus == nullptr) {
    g_variant_unref(g_variant_ref_sink(parameters));
    return nullptr;
  }
  return g_dbus_connection_call_sync(
      bus, "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
      "org.freedesktop.Notifications", method, parameters, reply_type,
      G_DBUS_CALL_FLAGS_NONE, 2000, nullptr, error);
}

// Critical notifications stay until closed. Lock screens that list them show
// the message where the alert itself cannot appear.
static gboolean show_notification(const char* message, GError** error) {
  GVariantBuilder hints;
  g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
  g_variant_builder_add(&hints, "{sv}", "urgency", g_variant_new_byte(2));
  // The body allows markup, so the message must be escaped.
  g_autofree char* body = g_markup_escape_text(message, -1);
  g_autoptr(GVariant) reply = call_notifications(
      "Notify",
      g_variant_new("(susssasa{sv}i)", "El Patrón", notification_id,
                    "alarm-symbolic", "El Patrón", body, nullptr, &hints, 0),
      G_VARIANT_TYPE("(u)"), error);
  if (reply == nullptr) {
    return FALSE;
  }
  g_variant_get(reply, "(u)", &notification_id);
  return TRUE;
}

static void clear_notification() {
  if (notification_id == 0) {
    return;
  }
  // It may already be gone, which is what we want.
  g_autoptr(GVariant) reply = call_notifications(
      "CloseNotification", g_variant_new("(u)", notification_id), nullptr,
      nullptr);
  notification_id = 0;
}

static void platform_call_cb(FlMethodChannel* channel, FlMethodCall* call,
                             gpointer user_data) {
  g_autoptr(FlMethodResponse) response = nullptr;
  const char* method = fl_method_call_get_name(call);
  if (strcmp(method, "notify") == 0) {
    g_autoptr(GError) error = nullptr;
    FlValue* message =
        fl_value_lookup_string(fl_method_call_get_args(call), "message");
    if (show_notification(fl_value_get_string(message), &error)) {
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    } else {
      response = FL_METHOD_RESPONSE(
          fl_method_error_response_new("notify", error->message, nullptr));
    }
  } else if (strcmp(method, "clearNotification") == 0) {
    clear_notification();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "monitorCount") == 0) {
    g_autoptr(FlValue) count =
        fl_value_new_int(gdk_display_get_n_monitors(gdk_display_get_default()));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(count));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(call, response, nullptr);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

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

  int monitor = alert_monitor(self->dart_entrypoint_arguments);
  if (monitor >= 0) {
    cover_monitor(window, monitor);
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

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->platform_channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "elpatron/platform", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->platform_channel, platform_call_cb, nullptr, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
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
  g_clear_object(&self->platform_channel);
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

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
