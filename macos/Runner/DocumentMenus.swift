import Cocoa

/// The menus of a document window, such as the skin studio's, put into the
/// app's menu bar and taken out again.
///
/// The player's Edit and View are hidden under them. Their Window and Help
/// entries join the player's menus, whose own items are left as they are, so
/// that they can still be found by id and updated.
final class DocumentMenus: NSObject {
  /// Called with the id of the item picked.
  var onPick: ((String) -> Void)?

  private var added: [NSMenuItem] = []
  private var hidden: [NSMenuItem] = []
  private var keys: [(NSMenuItem, String, NSEvent.ModifierFlags)] = []

  /// Shows [menus] in [mainMenu] in place of any shown before; nil takes them
  /// away.
  func apply(_ menus: [[String: Any]]?, to mainMenu: NSMenu) {
    restore()
    guard let menus else { return }
    func player(_ id: String) -> NSMenuItem? {
      mainMenu.items.first { $0.identifier?.rawValue == id }
    }
    var used: Set<String> = []
    let window = player("amped.windowMenu")
    let help = player("amped.helpMenu")
    // Before the Window menu, which stays where it was.
    var at = window.map { mainMenu.index(of: $0) } ?? mainMenu.numberOfItems
    for menu in menus {
      guard let id = menu["id"] as? String, let label = menu["label"] as? String
      else { continue }
      let entries = menu["entries"] as? [[String: Any]] ?? []
      let items = entries.map { item(for: $0, used: &used) }
      switch id {
      case "window" where window?.submenu != nil:
        let into = window!.submenu!
        for (index, item) in (items + [NSMenuItem.separator()]).enumerated() {
          into.insertItem(item, at: index)
          added.append(item)
        }
      case "help" where help?.submenu != nil:
        for item in items {
          help!.submenu!.addItem(item)
          added.append(item)
        }
      default:
        let parent = NSMenuItem(title: label, action: nil, keyEquivalent: "")
        parent.submenu = submenu(label, items)
        mainMenu.insertItem(parent, at: at)
        added.append(parent)
        at += 1
      }
    }
    for item in [player("amped.editMenu"), player("amped.viewMenu")] {
      guard let item, !item.isHidden else { continue }
      item.isHidden = true
      hidden.append(item)
    }
    take(used, from: mainMenu)
  }

  private func restore() {
    for item in added {
      item.menu?.removeItem(item)
    }
    for item in hidden {
      item.isHidden = false
    }
    for (item, key, modifiers) in keys {
      item.keyEquivalent = key
      item.keyEquivalentModifierMask = modifiers
    }
    added = []
    hidden = []
    keys = []
  }

  private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
    let menu = NSMenu(title: title)
    menu.autoenablesItems = false
    items.forEach { menu.addItem($0) }
    return menu
  }

  private func item(for entry: [String: Any], used: inout Set<String>) -> NSMenuItem {
    let type = entry["type"] as? String
    if type == "divider" { return NSMenuItem.separator() }
    let label = entry["label"] as? String ?? ""
    if type == "submenu" {
      let parent = NSMenuItem(title: label, action: nil, keyEquivalent: "")
      let entries = entry["entries"] as? [[String: Any]] ?? []
      parent.submenu = submenu(label, entries.map { self.item(for: $0, used: &used) })
      return parent
    }
    let item = NSMenuItem(
      title: label, action: nil, keyEquivalent: entry["key"] as? String ?? "")
    var modifiers: NSEvent.ModifierFlags = []
    for name in entry["modifiers"] as? [String] ?? [] {
      switch name {
      case "command": modifiers.insert(.command)
      case "shift": modifiers.insert(.shift)
      case "option": modifiers.insert(.option)
      case "control": modifiers.insert(.control)
      default: break
      }
    }
    item.keyEquivalentModifierMask = modifiers
    if !item.keyEquivalent.isEmpty { used.insert(Self.chord(item)) }
    // Without an action a menu that enables its own items dims it too.
    item.isEnabled = entry["enabled"] as? Bool ?? false
    if item.isEnabled {
      item.action = #selector(pick(_:))
      item.target = self
    }
    item.representedObject = entry["id"] as? String
    item.state = entry["checked"] as? Bool == true ? .on : .off
    return item
  }

  // The key of [item] with what is held for it. An upper-case key equivalent
  // is one with Shift.
  private static func chord(_ item: NSMenuItem) -> String {
    var modifiers = item.keyEquivalentModifierMask.intersection(
      [.command, .shift, .option, .control])
    let key = item.keyEquivalent
    if key != key.lowercased() { modifiers.insert(.shift) }
    return "\(key.lowercased()) \(modifiers.rawValue)"
  }

  // Takes the keys in [used] from every item that is not one of these menus'.
  private func take(_ used: Set<String>, from menu: NSMenu) {
    for item in menu.items where !added.contains(item) {
      if !item.keyEquivalent.isEmpty, used.contains(Self.chord(item)) {
        keys.append((item, item.keyEquivalent, item.keyEquivalentModifierMask))
        item.keyEquivalent = ""
      }
      if let submenu = item.submenu { take(used, from: submenu) }
    }
  }

  @objc private func pick(_ sender: NSMenuItem) {
    if let id = sender.representedObject as? String {
      onPick?(id)
    }
  }
}
