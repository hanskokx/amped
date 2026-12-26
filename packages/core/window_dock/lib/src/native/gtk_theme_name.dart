/// The light counterpart of the GTK theme [name]: GTK keeps a dark variant
/// under the same name with a mark at its end.
String lightThemeName(String name) =>
    name.replaceFirst(RegExp(r"[-:]dark$", caseSensitive: false), "");
