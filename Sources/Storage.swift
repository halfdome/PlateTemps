import Darwin
import Foundation

struct Snapshot: Codable {
  let folder: String
  let date: Date
  let purpose: String
  let originals: [String: Data]
  let replacements: [String: Data]
  let version: String
  var manual:Bool {replacements.isEmpty && !originals.isEmpty}
}

struct Vault {
  let directory: URL
  static let standard = Vault(
    directory: FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Application Support/PlateTemps/Backups", isDirectory: true))

  func snapshots(for root: URL) throws -> [(URL, Snapshot)] {
    guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
    return try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil
    )
    .filter { $0.pathExtension == "backup" }
    .compactMap { url -> (URL, Snapshot)? in
      let record = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: url))
      return record.folder == root.path ? (url, record) : nil
    }.sorted { $0.1.date > $1.1.date }
  }

  private func persist(_ record:Snapshot) throws -> URL {
    let file = directory.appendingPathComponent(UUID().uuidString + ".backup")
    let packed = try JSONEncoder().encode(record)
    try packed.write(to: file, options: .atomic)
    guard try Data(contentsOf: file) == packed else {
      throw Problem("Backup verification failed. No edits made.")
    }
    return file
  }

  func backup(_ catalog:Catalog) throws -> Int {
    guard !catalog.readOnly else {throw Problem("Select a working catalog first.")}
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    let fd = open(directory.appendingPathComponent(".lock").path,O_CREAT | O_RDWR,0o600)
    guard fd >= 0 else {throw Problem("Cannot open the backup folder.")}
    defer {close(fd)}
    guard flock(fd,LOCK_EX | LOCK_NB)==0 else {throw Problem("An update is running.")}
    let fresh=try Catalog(catalog.root)
    guard fresh.files==catalog.files else {throw Problem("Profiles changed on disk. Reload before taking a backup.")}
    let files=fresh.files.filter{$0.key.hasPrefix("BBL/filament/")}
    guard !files.isEmpty else {throw Problem("No system filaments were found.")}
    _ = try persist(Snapshot(folder:catalog.root.path,date:Date(),purpose:"Manual • All system filaments", originals:files,replacements:[:],version:catalog.version))
    return files.count
  }

  func apply(_ plan: Plan, to catalog: Catalog, purpose:String? = nil, idle: () -> Bool) throws {
    try commit(catalog, edits: plan.edits, purpose: purpose ?? plan.summary, idle: idle)
  }

  func undo(_ snap: Snapshot, in catalog: Catalog, idle: () -> Bool) throws {
    guard snap.folder == catalog.root.path, snap.version == catalog.version,
      snap.manual || Set(snap.originals.keys) == Set(snap.replacements.keys)
    else {
      throw Problem("This backup is for a different folder or catalog version.")
    }
    if snap.manual {
      let paths = Set(catalog.files.keys.filter{$0.hasPrefix("BBL/filament/")})
      guard paths == Set(snap.originals.keys) else {throw Problem("The system filament list has changed. Restore stopped.")}
    }
    for (path, value) in snap.replacements {
      guard catalog.files[path] == value || catalog.files[path] == snap.originals[path] else {
        throw Problem("Restore stopped. A newer edit exists in " + path)
      }
    }
    try commit(
      catalog, edits: snap.originals.filter { catalog.files[$0.key] != $0.value },
      purpose: "Restore • " + snap.date.formatted(), idle: idle)
  }

  private func commit(_ catalog: Catalog, edits: [String: Data], purpose: String, idle: () -> Bool)
    throws
  {
    guard !catalog.readOnly, !edits.isEmpty else { throw Problem("No files need changing.") }
    guard idle() else {
      throw Problem("Quit Bambu Studio with ⌘Q before applying or restoring changes.")
    }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let descriptor = open(directory.appendingPathComponent(".lock").path, O_CREAT | O_RDWR, 0o600)
    guard descriptor >= 0 else { throw Problem("Cannot open the backup folder.") }
    defer { close(descriptor) }
    guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
      throw Problem("Another update is running.")
    }
    let current = try Catalog(catalog.root)
    guard current.files == catalog.files else {
      throw Problem("Bambu profiles changed since the preview. Reload and review again.")
    }
    let paths = Set(catalog.visible.map(\.path))
    let allowed = Set(Plate.choices.flatMap(\.keys))
    var originals = [String: Data]()
    for (path, bytes) in edits {
      guard paths.contains(path), let raw = current.files[path],
        let old = try JSONSerialization.jsonObject(with: raw) as? JSON,
        let new = try JSONSerialization.jsonObject(with: bytes) as? JSON,
        NSDictionary(dictionary: old.filter { !allowed.contains($0.key) }).isEqual(
          to: new.filter { !allowed.contains($0.key) })
      else { throw Problem("Unexpected profile change in " + path) }
      for k in allowed where (old[k] as? [String]) != (new[k] as? [String]) && new[k] != nil {
        guard let strings = new[k] as? [String], strings.count == 1, let temp = Int(strings[0]),
          (1...120).contains(temp)
        else { throw Problem("Invalid temperature in " + path) }
      }
      originals[path] = raw
    }
    let record = Snapshot(
      folder: catalog.root.path, date: Date(), purpose: purpose, originals: originals,
      replacements: edits, version: catalog.version)
    let file = try persist(record)
    var touched = [String]()
    do {
      for path in edits.keys.sorted() {
        let url = try checkedPath(catalog.root, path)
        guard idle(), try Data(contentsOf: url) == originals[path] else {
          throw Problem("Studio opened or a file changed. Update stopped.")
        }
        try edits[path]!.write(to: url, options: .atomic)
        touched.append(path)
      }
      for path in touched {
        guard try Data(contentsOf: checkedPath(catalog.root, path)) == edits[path] else {
          throw Problem("Verification failed for " + path)
        }
      }
    } catch {
      var failures = [String]()
      for path in touched.reversed() {
        do {
          let url = try checkedPath(catalog.root, path)
          guard try Data(contentsOf: url) == edits[path] else {
            failures.append(path)
            continue
          }
          try originals[path]!.write(to: url, options: .atomic)
          guard try Data(contentsOf: url) == originals[path] else {
            failures.append(path)
            continue
          }
        } catch { failures.append(path) }
      }
      if !failures.isEmpty {
        throw Problem(
          "Incomplete rollback. Keep Studio closed and inspect \(file.path). Files: "
            + failures.joined(separator: ", "))
      }
      throw Problem("No changes kept. " + error.localizedDescription)
    }
  }
}

struct PlateNames: Codable, Equatable {
  var plateAliases: [String: [String: String]] = [:]
  static let file = Vault.standard.directory.deletingLastPathComponent()
    .appendingPathComponent("PlateNames.json")

  static func read(_ url: URL = file) throws -> PlateNames {
    do { return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url)) }
    catch CocoaError.fileReadNoSuchFile { return Self() }
  }

  func saving(_ names: [String: String], for model: String, to url: URL = file) throws -> Self {
    guard try Self.read(url) == self else {
      throw Problem("Plate names changed on disk. Reopen Plate names to reload them.")
    }
    var updated = self
    let clean = names.mapValues { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.value.isEmpty && $0.value != $0.key }
    updated.plateAliases[model] = clean.isEmpty ? nil : clean
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                             withIntermediateDirectories: true)
    try encoder.encode(updated).write(to: url, options: .atomic)
    return updated
  }

  func label(_ plate: Plate, _ models: Set<String>) -> String {
    guard models.count == 1, let model = models.first,
          let alias = plateAliases[model]?[plate.name] else { return plate.name }
    return alias + " (" + plate.name + ")"
  }
}
