import Cocoa
import XCTest

@testable import Amped

class DocumentMenusTests: XCTestCase {
  private func submenu(_ title: String, _ id: String, _ items: [NSMenuItem]) -> NSMenuItem {
    let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    parent.identifier = NSUserInterfaceItemIdentifier(id)
    let menu = NSMenu(title: title)
    items.forEach { menu.addItem($0) }
    parent.submenu = menu
    return parent
  }

  private func playerMenu() -> NSMenu {
    let menu = NSMenu(title: "Main Menu")
    let onTop = NSMenuItem(title: "Always on Top", action: nil, keyEquivalent: "t")
    [
      submenu("Amped", "amped.appMenu", []),
      submenu("Edit", "amped.editMenu", [NSMenuItem(title: "Copy", action: nil, keyEquivalent: "c")]),
      submenu("View", "amped.viewMenu", []),
      submenu("Window", "amped.windowMenu", [onTop]),
      submenu("Help", "amped.helpMenu", []),
    ].forEach { menu.addItem($0) }
    return menu
  }

  private func item(_ id: String, key: String? = nil, enabled: Bool = true) -> [String: Any] {
    var item: [String: Any] = [
      "type": "item", "id": id, "label": id, "enabled": enabled,
      "modifiers": key == nil ? [] : ["command"],
    ]
    if let key { item["key"] = key }
    return item
  }

  private var studioMenus: [[String: Any]] {
    ["file", "edit", "document", "layer", "select", "view", "window", "help"].map { id in
      var entries: [[String: Any]] = [item("\(id).one")]
      if id == "edit" { entries.append(item("transform", key: "t")) }
      return ["id": id, "label": "Studio \(id)", "entries": entries]
    }
  }

  private func titles(_ menu: NSMenu, hidden: Bool = false) -> [String] {
    menu.items.filter { hidden || !$0.isHidden }.map { $0.isSeparatorItem ? "-" : $0.title }
  }

  private func snapshot(_ menu: NSMenu) -> [String] {
    menu.items.flatMap { item -> [String] in
      let line = "\(item.title) \(item.keyEquivalent) \(item.keyEquivalentModifierMask.rawValue) \(item.isHidden)"
      return [line] + (item.submenu.map { snapshot($0) } ?? [])
    }
  }

  func testTheStudioMenusAreInOrder() {
    let main = playerMenu()
    DocumentMenus().apply(studioMenus, to: main)
    XCTAssertEqual(
      titles(main),
      ["Amped", "Studio file", "Studio edit", "Studio document", "Studio layer",
       "Studio select", "Studio view", "Window", "Help"])
    XCTAssertEqual(titles(main.items.first { $0.title == "Window" }!.submenu!),
                   ["window.one", "-", "Always on Top"])
    XCTAssertEqual(titles(main.items.first { $0.title == "Help" }!.submenu!), ["help.one"])
  }

  func testAKeyTheStudioUsesIsTakenFromThePlayer() {
    let main = playerMenu()
    DocumentMenus().apply(studioMenus, to: main)
    let window = main.items.first { $0.title == "Window" }!.submenu!
    XCTAssertEqual(window.item(withTitle: "Always on Top")?.keyEquivalent, "")
  }

  func testTakingThemAwayLeavesThePlayersAsTheyWere() {
    let main = playerMenu()
    let before = snapshot(main)
    let menus = DocumentMenus()
    menus.apply(studioMenus, to: main)
    menus.apply(studioMenus, to: main)
    XCTAssertEqual(titles(main).count, 9)
    menus.apply(nil, to: main)
    XCTAssertEqual(snapshot(main), before)
  }

  func testAnItemSaysWhatWasPickedAndADimmedOneCannot() {
    let main = playerMenu()
    let menus = DocumentMenus()
    var picked: [String] = []
    menus.onPick = { picked.append($0) }
    menus.apply(
      [["id": "file", "label": "File",
        "entries": [item("save", key: "s"), item("undo", enabled: false),
                    ["type": "item", "id": "grid", "label": "Grid", "enabled": true,
                     "checked": true, "modifiers": []]]]],
      to: main)
    let file = main.items.first { $0.title == "File" }!.submenu!
    XCTAssertFalse(file.autoenablesItems)
    let save = file.items[0]
    XCTAssertEqual(save.keyEquivalent, "s")
    XCTAssertEqual(save.keyEquivalentModifierMask, .command)
    XCTAssertTrue(NSApplication.shared.sendAction(save.action!, to: save.target, from: save))
    XCTAssertEqual(picked, ["save"])
    XCTAssertFalse(file.items[1].isEnabled)
    XCTAssertEqual(file.items[2].state, .on)
  }
}
