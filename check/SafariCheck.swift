// Uses Living Blob in Safari on a simulated iPhone like a person would. Every step writes PASS or FAIL and takes a picture.
import XCTest
import UIKit

final class SafariCheck: XCTestCase {
  let out = "/tmp/pictures/", here = "http://localhost:8090/apps/living-blob/", env = ProcessInfo.processInfo.environment
  static var lines: [String] = [], count = 0
  @MainActor var safari: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.mobilesafari") }
  @MainActor var home: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }
  @MainActor var webapp: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.webapp") }

  func say(_ line: String) { Self.lines.append(line); try? Self.lines.joined(separator: "\n").write(toFile: out + "log.txt", atomically: true, encoding: .utf8) }
  func ok(_ pass: Bool, _ what: String, _ more: String = "") { say((pass ? "PASS " : "FAIL ") + what + (more.isEmpty ? "" : "  [\(more)]")) }
  @MainActor func shot(_ name: String) { Self.count += 1; try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: out + String(format: "%02d-", Self.count) + name + ".png")) }
  @MainActor func tree(_ app: XCUIApplication, _ name: String) { try? app.debugDescription.write(toFile: out + "tree-" + name + ".txt", atomically: true, encoding: .utf8) }
  func rest(_ s: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }

  // what the page itself reports, twice a second
  func now() -> [String: Any] { guard let d = try? Data(contentsOf: URL(fileURLWithPath: "/tmp/report.json")), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }; return o }
  func soon(_ wait: TimeInterval = 8, _ test: ([String: Any]) -> Bool) -> Bool { let end = Date().addingTimeInterval(wait); repeat { if test(now()) { return true }; rest(0.25) } while Date() < end; return false }
  func box(_ o: [String: Any], _ k: String) -> [Double] { (o[k] as? [NSNumber])?.map { $0.doubleValue } ?? [] }
  func number(_ o: [String: Any], _ k: String) -> Double { (o[k] as? NSNumber)?.doubleValue ?? -1 }
  func text(_ o: [String: Any], _ k: String) -> String { o[k].map { "\($0)".replacingOccurrences(of: "\n", with: " ") } ?? "-" }

  @MainActor func find(_ app: XCUIApplication, _ labels: [String], _ wait: TimeInterval = 8) -> XCUIElement? {
    let end = Date().addingTimeInterval(wait)
    repeat {
      for label in labels { let q = app.descendants(matching: .any).matching(NSPredicate(format: "label ==[c] %@ OR identifier == %@", label, label)); let all = q.allElementsBoundByIndex; if let e = all.last(where: { $0.isHittable }) ?? all.last { return e } }
      rest(0.4)
    } while Date() < end
    return nil
  }
  @MainActor @discardableResult func tap(_ app: XCUIApplication, _ labels: String..., wait: TimeInterval = 8) -> Bool {
    guard let e = find(app, labels, wait) else { say("     not there: \(labels.joined(separator: " / "))"); return false }
    if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }; rest(0.8); return true
  }
  // places on the page: Safari's own bars lie above it, so measure from the Controls button
  @MainActor func at(_ x: Double, _ y: Double) -> XCUICoordinate? {
    guard let b = find(safari, ["Controls"], 4) else { return nil }; let r = box(now(), "ddb"); guard r.count == 4 else { return nil }
    let f = b.frame; return safari.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x + f.midX - (r[0] + r[2]) / 2, dy: y + f.midY - (r[1] + r[3]) / 2))
  }
  @MainActor func pull(up: Bool) { let r = box(now(), "panel"); guard r.count == 4, let a = at((r[0] + r[2]) / 2, r[1] + (r[3] - r[1]) * (up ? 0.75 : 0.45)), let b = at((r[0] + r[2]) / 2, r[1] + (r[3] - r[1]) * (up ? 0.45 : 0.75)) else { return }; a.press(forDuration: 0.05, thenDragTo: b, withVelocity: 500, thenHoldForDuration: 0.2); rest(0.5) }
  @MainActor func reach(_ label: String) -> XCUIElement? { // scrolls the panel until the button is well inside
    for i in 0..<9 { let r = box(now(), "panel"); if let e = find(safari, [label], 2), let b = find(safari, ["Controls"], 2) { let d = box(now(), "ddb"); if r.count == 4, d.count == 4 { let y = e.frame.midY - b.frame.midY + (d[1] + d[3]) / 2; if y > r[1] + 130, y < r[3] - 90 { return e }; pull(up: y >= r[3] - 90) } else { return e } } else { pull(up: i < 6) } }
    return nil
  }
  @MainActor func allow() { for _ in 0..<2 { for app in [safari, home] { for word in ["Allow", "OK"] { let b = app.buttons[word]; if b.waitForExistence(timeout: 1.5) { b.tap(); rest(1) } } } } }

  @MainActor func testHere() {
    XCUIDevice.shared.orientation = .portrait
    XCUIDevice.shared.system.open(URL(string: here)!); rest(6); for word in ["Continue", "Not Now", "Close"] { let b = safari.buttons[word]; if b.waitForExistence(timeout: 1) { shot("safari-greets"); b.tap(); rest(1) } }
    ok(find(safari, ["Controls"], 30) != nil, "opens in Safari on \(UIDevice.current.name), iOS \(UIDevice.current.systemVersion)"); rest(3); shot("open"); tree(safari, "open")
    var o = now(); say("     page: \(["secure", "standalone", "helper", "inner", "screen", "stage", "view", "safe", "scroll", "fps", "full", "share", "letters", "session"].map { "\($0) \(text(o, $0))" }.joined(separator: ", "))")
    ok((o["errors"] as? [Any])?.isEmpty == true, "no errors", text(o, "errors")); ok(text(o, "letters").contains("Bagel"), "its own lettering"); let s = box(o, "stage"), i = box(o, "inner"); ok(s.count == 4 && i.count == 2 && s[1] <= 0 && abs(s[3] - i[1]) < 1, "fills the page", "\(s) in \(i)")

    // the blob follows a finger: its label hangs below it
    let t = box(o, "tag"); if t.count == 4, i.count == 2 { let x = (t[0] + t[2]) / 2, y = t[1] - 110, to = x > i[0] / 2 ? 90.0 : i[0] - 90; let start = Date().timeIntervalSince1970 * 1000
      if let a = at(x, y), let b = at(to, y - 40) { a.press(forDuration: 0.15, thenDragTo: b, withVelocity: 260, thenHoldForDuration: 1.6) }; shot("dragged")
      let seen = ((try? String(contentsOfFile: "/tmp/reports.jsonl", encoding: .utf8)) ?? "").split(separator: "\n").suffix(40).compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }.filter { number($0, "at") > start }.map { r -> Double in let b = box(r, "tag"); return b.count == 4 ? abs((b[0] + b[2]) / 2 - to) : 999 }
      ok((seen.min() ?? 999) < 70, "the blob follows a finger", "from \(Int(x)) to \(Int(to)), came as close as \(Int(seen.min() ?? 999))") }
    o = now(); ok(number(o, "wake") == 1, "a touch keeps the screen on", "\(text(o, "wake")) \(text(o, "wakeError"))"); ok(text(o, "sound") == "running", "a touch wakes its sounds", "\(text(o, "sound")), session \(text(o, "session"))")

    tap(safari, "Controls"); ok(soon { ($0["open"] as? Bool) == true }, "the panel opens"); rest(1); shot("panel")
    if let m = reach("Microphone") { m.tap(); rest(1.5); shot("may-it-listen"); tree(safari, "microphone"); allow() }
    ok(soon { self.text($0, "session") == "play-and-record" } && find(safari, ["Stop listening"], 6) != nil, "the microphone starts after Allow", "level \(text(now(), "mic")), \(text(now(), "status"))"); shot("listening"); if let e = reach("Stop listening") { e.tap(); rest(1) }

    // a song from the iPhone's own files
    if let e = reach("Add songs or files") { e.tap(); rest(1.5); shot("which-files"); tree(safari, "files-menu"); tap(safari, "Choose Files", "Choose File", wait: 4); rest(3); shot("files"); tree(safari, "files")
      if find(safari, ["beat", "beat.wav", "beat, wav"], 3) == nil { tap(safari, "Browse", wait: 2); tap(safari, "On My iPhone", wait: 3); rest(1.5); shot("files-on-my-iphone"); tree(safari, "files-2") }
      let cell = safari.cells.matching(NSPredicate(format: "label CONTAINS[c] 'beat' OR identifier CONTAINS[c] 'beat'")).firstMatch; if cell.waitForExistence(timeout: 3) { cell.tap() } else { tap(safari, "beat", "beat.wav") }; rest(1.2); shot("song-chosen"); tree(safari, "song-chosen"); if let b = find(safari, ["Open", "Done"], 2) { b.tap(); rest(1) } }
    ok(soon(10) { self.text($0, "dockText").contains("beat") && self.number($0, "level") > 0.005 }, "a song from Files plays", "\(text(now(), "dockText")), level \(text(now(), "level")), session \(text(now(), "session"))"); shot("song")

    // the wallpaper file
    tap(safari, "Wallpaper"); if let e = reach("Save wallpaper file") { shot("wallpaper-tab"); e.tap(); rest(3); shot("share"); tree(safari, "share"); if tap(safari, "Save to Files", wait: 5) { rest(2); shot("save-where"); tree(safari, "save"); tap(safari, "Save", wait: 5); rest(2); shot("saved") } else { tap(safari, "Close", wait: 2) } }
    let folder = env["FILES"] ?? "", files = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []; ok(files.contains { $0.hasSuffix(".html") }, "the wallpaper file is saved", files.joined(separator: ", ") + " | " + text(now(), "status"))

    // typing a name must not zoom the page
    tap(safari, "Looks"); if let e = reach("Name for your preset") { e.tap(); rest(1.5); shot("typing"); e.typeText("Jellybean"); let v = box(now(), "view"); ok(v.count == 4 && v[3] == 1, "typing does not zoom the page", "\(v), scrolled \(text(now(), "scroll"))"); tap(safari, "Save", "Save blob", wait: 2); if let d = find(safari, ["Done"], 1) { d.tap() } }
    XCUIDevice.shared.orientation = .landscapeLeft; rest(3); shot("sideways"); o = now(); let p = box(o, "panel"), w = box(o, "inner"); ok(p.count == 4 && w.count == 2 && w[0] > w[1] && p[0] >= 0 && p[1] >= 0 && p[2] <= w[0] + 1 && p[3] <= w[1] + 1, "turns with the phone and the panel fits", "\(p) in \(w), safe \(text(o, "safe"))"); XCUIDevice.shared.orientation = .portrait; rest(2.5); tap(safari, "Close controls"); rest(1); shot("upright-again")
    ok((now()["errors"] as? [Any])?.isEmpty == true, "no errors in all of this", text(now(), "errors"))
  }

  @MainActor func toHomeScreen(_ part: String) -> Bool { // the steps from the website
    tree(safari, part + "-toolbar"); say("     buttons in Safari: " + safari.buttons.allElementsBoundByIndex.prefix(30).map { "\($0.label)(\($0.identifier)) \(Int($0.frame.midX)),\(Int($0.frame.midY))" }.joined(separator: "; "))
    tap(safari, "PageMenu", "Page Menu", "MoreMenuButton", "More", "ShareButton", "Share"); rest(1.2); shot(part + "-menu"); tree(safari, part + "-menu"); if find(safari, ["Add to Home Screen"], 1) == nil { tap(safari, "Share", "Share…", "Share...", wait: 4); rest(1.5) }; shot(part + "-share"); tree(safari, part + "-share")
    for _ in 0..<5 { if let e = find(safari, ["Add to Home Screen"], 1), e.isHittable { break }; let a = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)), b = safari.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)); a.press(forDuration: 0.05, thenDragTo: b); rest(0.8) }; shot(part + "-share-below")
    guard tap(safari, "Add to Home Screen", wait: 3) else { return false }; rest(2); shot(part + "-add"); tree(safari, part + "-add"); say("     switches: " + safari.switches.allElementsBoundByIndex.map { "\($0.label) = \($0.value ?? "?")" }.joined(separator: ", ")); tap(safari, "Add"); rest(3)
    XCUIDevice.shared.press(.home); rest(2); shot(part + "-home-screen"); return home.icons["Living Blob"].waitForExistence(timeout: 5)
  }

  @MainActor func testHomeScreen() {
    XCUIDevice.shared.system.open(URL(string: here)!); rest(5); _ = find(safari, ["Controls"], 20); rest(3)
    ok(toHomeScreen("add"), "Add to Home Screen puts Living Blob there"); let icon = home.icons["Living Blob"]; guard icon.exists else { return }; icon.tap(); rest(7); shot("as-an-app"); tree(webapp, "webapp")
    var o = now(); let s = box(o, "stage"), full = box(o, "screen"); ok((o["standalone"] as? Bool) == true, "opens like an app, without Safari's bars", "mode \(text(o, "mode")), inner \(text(o, "inner")), screen \(text(o, "screen")), stage \(text(o, "stage")), safe \(text(o, "safe"))"); ok(s.count == 4 && full.count == 2 && s[1] <= 0 && s[3] >= full[1] - 1, "fills the whole screen", "\(s) of \(full)")
    ok(soon(20) { (($0["kept"] as? [String]) ?? []).filter { $0.contains("woff2") }.count >= 2 && (($0["kept"] as? [String]) ?? []).count >= 8 }, "keeps itself for later", text(now(), "kept")); o = now(); ok((o["errors"] as? [Any])?.isEmpty == true, "no errors", text(o, "errors"))
    FileManager.default.createFile(atPath: "/tmp/server-down", contents: nil); webapp.terminate(); rest(2); XCUIDevice.shared.press(.home); rest(1); icon.tap(); rest(8); shot("no-internet"); ok(find(webapp, ["Controls"], 10) != nil, "opens without internet"); tap(webapp, "Controls"); rest(1); shot("no-internet-panel"); ok(find(webapp, ["Surprise me"], 4) != nil, "and works"); try? FileManager.default.removeItem(atPath: "/tmp/server-down")
  }

  @MainActor func testWebsite() { // the public website, as a visitor sees it
    guard let site = env["SITE"], !site.isEmpty else { return }
    XCUIDevice.shared.system.open(URL(string: site)!); rest(9); shot("website"); tree(safari, "website"); if tap(safari, env["OPENER"] ?? "Play it now", wait: 6) { ok(find(safari, ["Controls"], 20) != nil, "the website's button opens the blob"); rest(3); shot("website-blob") } else { ok(false, "the website has the button") }
  }
}
