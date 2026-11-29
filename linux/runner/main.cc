#include "my_application.h"

int main(int argc, char** argv) {
  // Wayland lets no client place its own windows, which dragging, docking and
  // restoring the skinned windows all need, so run on X11 (XWayland in a
  // Wayland session). This also avoids the engine's separate Wayland renderer.
  // Wayland is still used without an X server, and GDK_BACKEND overrides the
  // order. Must come before GTK starts.
  gdk_set_allowed_backends("x11,*");

  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
