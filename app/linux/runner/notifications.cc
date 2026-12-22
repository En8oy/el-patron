#include "notifications.h"

#include <cstring>

static const char kService[] = "org.freedesktop.Notifications";
static const char kPath[] = "/org/freedesktop/Notifications";
static const char kError[] = "notifications";

// What touching the notification itself does, and not a button of it.
static const char kDefaultAction[] = "default";

// Longer than any desktop takes, in milliseconds.
static const int kTimeout = 5000;

static void respond_without_bus(FlMethodCall* call) {
  fl_method_call_respond_error(call, kError, "There is no D-Bus", nullptr,
                               nullptr);
}

// Ends notifications_show. Owns the call in @user_data.
static void shown_cb(GObject* bus, GAsyncResult* result, gpointer user_data) {
  g_autoptr(FlMethodCall) call = FL_METHOD_CALL(user_data);
  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) reply =
      g_dbus_connection_call_finish(G_DBUS_CONNECTION(bus), result, &error);
  if (reply == nullptr) {
    fl_method_call_respond_error(call, kError, error->message, nullptr,
                                 nullptr);
    return;
  }
  guint32 number = 0;
  g_variant_get(reply, "(u)", &number);
  g_autoptr(FlValue) value = fl_value_new_int(number);
  fl_method_call_respond_success(call, value, nullptr);
}

void notifications_show(GDBusConnection* bus, FlMethodCall* call,
                        const char* icon) {
  if (bus == nullptr) {
    respond_without_bus(call);
    return;
  }
  FlValue* arguments = fl_method_call_get_args(call);
  auto text = [arguments](const char* key) {
    return fl_value_get_string(fl_value_lookup_string(arguments, key));
  };
  auto is_on = [arguments](const char* key) {
    return fl_value_get_bool(fl_value_lookup_string(arguments, key));
  };
  const gboolean stays = is_on("stays");

  GVariantBuilder actions;
  g_variant_builder_init(&actions, G_VARIANT_TYPE("as"));
  g_variant_builder_add(&actions, "s", kDefaultAction);
  g_variant_builder_add(&actions, "s", text("openLabel"));

  GVariantBuilder hints;
  g_variant_builder_init(&hints, G_VARIANT_TYPE("a{sv}"));
  // Critical (2) ones wait for the person; the others are normal (1).
  g_variant_builder_add(&hints, "{sv}", "urgency",
                        g_variant_new_byte(stays ? 2 : 1));
  if (is_on("silent")) {
    g_variant_builder_add(&hints, "{sv}", "suppress-sound",
                          g_variant_new_boolean(TRUE));
  } else {
    g_variant_builder_add(&hints, "{sv}", "sound-name",
                          g_variant_new_string("message-new-instant"));
  }

  // The last value is how long it is shown: 0 is until it is closed, and -1 is
  // as the desktop does.
  g_dbus_connection_call(
      bus, kService, kPath, kService, "Notify",
      g_variant_new("(susssasa{sv}i)", "El Patrón", 0u, icon, text("title"),
                    text("text"), &actions, &hints, stays ? 0 : -1),
      G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, kTimeout, nullptr,
      shown_cb, g_object_ref(call));
}

// Ends notifications_close. Owns the call in @user_data.
static void closed_cb(GObject* bus, GAsyncResult* result, gpointer user_data) {
  g_autoptr(FlMethodCall) call = FL_METHOD_CALL(user_data);
  // It fails when it was already gone, which is what was asked.
  g_autoptr(GVariant) reply =
      g_dbus_connection_call_finish(G_DBUS_CONNECTION(bus), result, nullptr);
  fl_method_call_respond_success(call, nullptr, nullptr);
}

void notifications_close(GDBusConnection* bus, FlMethodCall* call) {
  if (bus == nullptr) {
    respond_without_bus(call);
    return;
  }
  const guint32 number = fl_value_get_int(fl_method_call_get_args(call));
  g_dbus_connection_call(bus, kService, kPath, kService, "CloseNotification",
                         g_variant_new("(u)", number), nullptr,
                         G_DBUS_CALL_FLAGS_NONE, kTimeout, nullptr, closed_cb,
                         g_object_ref(call));
}

static void action_cb(GDBusConnection* bus, const char* sender,
                      const char* path, const char* interface,
                      const char* signal, GVariant* parameters,
                      gpointer user_data) {
  if (!g_variant_is_of_type(parameters, G_VARIANT_TYPE("(us)"))) {
    return;
  }
  guint32 number = 0;
  const char* action = nullptr;
  g_variant_get(parameters, "(u&s)", &number, &action);
  if (strcmp(action, kDefaultAction) != 0) {
    return;
  }
  g_autoptr(FlValue) value = fl_value_new_int(number);
  fl_method_channel_invoke_method(FL_METHOD_CHANNEL(user_data), "touched",
                                  value, nullptr, nullptr, nullptr);
}

static void notice_closed_cb(GDBusConnection* bus, const char* sender,
                             const char* path, const char* interface,
                             const char* signal, GVariant* parameters,
                             gpointer user_data) {
  if (!g_variant_is_of_type(parameters, G_VARIANT_TYPE("(uu)"))) {
    return;
  }
  guint32 number = 0;
  g_variant_get(parameters, "(uu)", &number, nullptr);
  g_autoptr(FlValue) value = fl_value_new_int(number);
  fl_method_channel_invoke_method(FL_METHOD_CHANNEL(user_data), "closed", value,
                                  nullptr, nullptr, nullptr);
}

static void service_here_cb(GDBusConnection* bus, const char* name,
                            const char* owner, gpointer user_data) {
  fl_method_channel_invoke_method(FL_METHOD_CHANNEL(user_data), "serviceHere",
                                  nullptr, nullptr, nullptr, nullptr);
}

static void service_gone_cb(GDBusConnection* bus, const char* name,
                            gpointer user_data) {
  fl_method_channel_invoke_method(FL_METHOD_CHANNEL(user_data), "serviceGone",
                                  nullptr, nullptr, nullptr, nullptr);
}

void notifications_listen(GDBusConnection* bus, FlMethodChannel* channel) {
  if (bus == nullptr) {
    return;
  }
  g_dbus_connection_signal_subscribe(
      bus, kService, kService, "ActionInvoked", kPath, nullptr,
      G_DBUS_SIGNAL_FLAGS_NONE, action_cb, g_object_ref(channel),
      g_object_unref);
  g_dbus_connection_signal_subscribe(
      bus, kService, kService, "NotificationClosed", kPath, nullptr,
      G_DBUS_SIGNAL_FLAGS_NONE, notice_closed_cb, g_object_ref(channel),
      g_object_unref);
  g_bus_watch_name_on_connection(bus, kService, G_BUS_NAME_WATCHER_FLAGS_NONE,
                                 service_here_cb, service_gone_cb,
                                 g_object_ref(channel), g_object_unref);
}
