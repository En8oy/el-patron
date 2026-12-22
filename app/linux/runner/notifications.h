#ifndef RUNNER_NOTIFICATIONS_H_
#define RUNNER_NOTIFICATIONS_H_

#include <flutter_linux/flutter_linux.h>
#include <gio/gio.h>

// The notifications of the desktop, over D-Bus. @bus is null in a session
// without it, where every call fails.

// Shows what the arguments of @call say, with the picture in the file @icon,
// and answers with the number that the desktop gives it.
void notifications_show(GDBusConnection* bus, FlMethodCall* call,
                        const char* icon);

// Closes the one whose number is the argument of @call, if it is still there.
void notifications_close(GDBusConnection* bus, FlMethodCall* call);

// Calls "touched" and "closed" on @channel with the number of each notification
// that is, also those of other programs, "serviceHere" when the service that
// numbers them starts and "serviceGone" when it ends. Goes on until this
// program ends.
void notifications_listen(GDBusConnection* bus, FlMethodChannel* channel);

#endif  // RUNNER_NOTIFICATIONS_H_
