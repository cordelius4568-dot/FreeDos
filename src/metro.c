/* Metro Start screen. Sits on the desktop layer; Win+D returns to it. */
#include <gtk/gtk.h>
#include <stdio.h>

typedef struct { const char *ad, *ikon, *renk, *cmd, *istek, *deger; int x, y, w; } Kutu;

static const Kutu kutular[] = {
  {"Documents",        "folder-documents-symbolic",   "#0076c6", "pcmanfm Documents",       0, 0, 0, 0, 2},
  {"File Explorer",   "system-file-manager-symbolic","#d24726", "pcmanfm /C",              0, 0, 0, 1, 1},
  {"Notepad",     "accessories-text-editor-symbolic","#008a00", "mousepad",            0, 0, 1, 1, 1},
  {"PDF Reader",     "x-office-document-symbolic",  "#b01e00", "zathura",                 0, 0, 2, 0, 1},
  {"Desktop",    "user-desktop-symbolic", "#5133ab", "pcmanfm Desktop", 0, 0, 2, 1, 1},
  {"Import from USB",      "media-removable-symbolic",    "#00829b", "pcmanfm /C/USB",          "usb", "in", 3, 0, 1},
  {"Eject USB",    "media-eject-symbolic",        "#4e6470", 0,                         "usb", "out", 3, 1, 1},
  {"System Monitor",  "org.gnome.SystemMonitor-symbolic", "#2d7d9a", "gnome-system-monitor", 0, 0, 5, 1, 1},
  {"Lock",         "system-lock-screen-symbolic", "#94009c", 0, "action", "lock",     4, 0, 1},
  {"Restart",  "view-refresh-symbolic",       "#7a5a00", 0, "action", "reboot",   4, 1, 1},
  {"Shut down",           "system-shutdown-symbolic",    "#a4133c", 0, "action", "poweroff", 5, 0, 1},
};

static gboolean calistir(gpointer cmd) { g_spawn_command_line_async(cmd, NULL); return G_SOURCE_REMOVE; }

static void tikla(GtkButton *b, gpointer p) {
  const Kutu *k = p;
  if (k->istek) {
    char *yol = g_strdup_printf("/run/metro/req/%s", k->istek);
    g_file_set_contents(yol, k->deger, -1, NULL);
    g_free(yol);
    if (!g_strcmp0(k->istek, "action")) { gtk_main_quit(); return; }
  }
  /* wait for the USB mount */
  if (k->cmd) g_timeout_add(k->istek ? 2000 : 0, calistir, (gpointer)k->cmd);
}

static void stil(const char *css) {
  GtkCssProvider *c = gtk_css_provider_new();
  gtk_css_provider_load_from_data(c, css, -1, NULL);
  gtk_style_context_add_provider_for_screen(gdk_screen_get_default(), GTK_STYLE_PROVIDER(c),
                                            GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
}

int main(int argc, char **argv) {
  gtk_init(&argc, &argv);
  GString *css = g_string_new(
    "#baslat{background:#180052;color:#fff}"
    "#baslik{font:300 44px 'Open Sans'}"
    ".kutu{border:2px solid transparent;border-radius:0;box-shadow:none;background-image:none;color:#fff;padding:10px}"
    ".kutu:hover,.kutu:focus{border-color:#fff}");
  GtkWidget *w = gtk_window_new(GTK_WINDOW_TOPLEVEL), *kok = gtk_box_new(GTK_ORIENTATION_VERTICAL, 40);
  GtkWidget *baslik = gtk_label_new("Start"), *izgara = gtk_grid_new();
  GdkScreen *s = gdk_screen_get_default();
  gtk_widget_set_name(w, "baslat");
  gtk_widget_set_name(baslik, "baslik");
  gtk_widget_set_halign(baslik, GTK_ALIGN_START);
  gtk_container_set_border_width(GTK_CONTAINER(kok), 72);
  gtk_grid_set_row_spacing(GTK_GRID(izgara), 8);
  gtk_grid_set_column_spacing(GTK_GRID(izgara), 8);

  for (guint i = 0; i < G_N_ELEMENTS(kutular); i++) {
    const Kutu *k = &kutular[i];
    GtkWidget *b = gtk_button_new(), *v = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
    GtkWidget *img = gtk_image_new_from_icon_name(k->ikon, GTK_ICON_SIZE_DIALOG);
    GtkWidget *l = gtk_label_new(k->ad);
    char ad[8]; snprintf(ad, sizeof ad, "k%u", i);
    gtk_widget_set_name(b, ad);
    g_string_append_printf(css, "#%s{background-color:%s}", ad, k->renk);
    gtk_style_context_add_class(gtk_widget_get_style_context(b), "kutu");
    gtk_widget_set_size_request(b, k->w * 150 + (k->w - 1) * 8, 150);
    gtk_widget_set_halign(l, GTK_ALIGN_START);
    gtk_box_pack_start(GTK_BOX(v), img, TRUE, TRUE, 0);
    gtk_box_pack_end(GTK_BOX(v), l, FALSE, FALSE, 0);
    gtk_container_add(GTK_CONTAINER(b), v);
    g_signal_connect(b, "clicked", G_CALLBACK(tikla), (gpointer)k);
    gtk_grid_attach(GTK_GRID(izgara), b, k->x, k->y, k->w, 1);
  }
  gtk_box_pack_start(GTK_BOX(kok), baslik, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(kok), izgara, FALSE, FALSE, 0);
  gtk_container_add(GTK_CONTAINER(w), kok);
  stil(css->str);
  gtk_window_set_type_hint(GTK_WINDOW(w), GDK_WINDOW_TYPE_HINT_DESKTOP);
  gtk_window_set_default_size(GTK_WINDOW(w), gdk_screen_get_width(s), gdk_screen_get_height(s));
  g_signal_connect(w, "destroy", G_CALLBACK(gtk_main_quit), NULL);
  gtk_widget_show_all(w);
  gtk_main();
  return 0;
}
