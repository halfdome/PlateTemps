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
    let files=fresh.files.filter{$0.key.hasPrefix("BBL/filament/") || $0.key.hasPrefix("user/") || fresh.machinePaths.values.contains($0.key)}
    guard !files.isEmpty else {throw Problem("No system filaments were found.")}
    _ = try persist(Snapshot(folder:catalog.root.path,date:Date(),purpose:"Manual • Temperatures and virtual plates", originals:files,replacements:[:],version:catalog.version))
    return files.count
  }

  func apply(_ plan: Plan, to catalog: Catalog, purpose:String? = nil, idle: () -> Bool) throws {
    if let reference = plan.factoryReference {
      guard try Data(contentsOf:reference.url) == reference.bytes else {
        throw Problem("Studio defaults changed. Reload before applying.")
      }
    }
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
      let saved = Set(snap.originals.keys)
      let all = paths.union(catalog.machinePaths.values)
      guard saved == paths || saved == all || saved == all.union(catalog.files.keys.filter{$0.hasPrefix("user/")}) else {throw Problem("The filament list has changed. Restore stopped.")}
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
      if current.machinePaths.values.contains(path) {
        let keys: Set<String> = ["platetemps_aliases", "platetemps_descriptions", "not_support_bed_type"]
        guard let raw = current.files[path],
          let old = try JSONSerialization.jsonObject(with: raw) as? JSON,
          let new = try JSONSerialization.jsonObject(with: bytes) as? JSON,
          NSDictionary(dictionary:old.filter{!keys.contains($0.key)}).isEqual(to:new.filter{!keys.contains($0.key)}),
          let before = old["not_support_bed_type"] as? String,
          let after = new["not_support_bed_type"] as? String,
          unknownExclusions(before) == unknownExclusions(after),
          new["platetemps_descriptions"] == nil || new["platetemps_descriptions"] is [String:String],
          new["platetemps_aliases"] == nil || new["platetemps_aliases"] is [String:String]
        else { throw Problem("Unexpected printer profile change in " + path + ".") }
        originals[path] = raw
        continue
      }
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


private func unknownExclusions(_ value: String) -> [String] {
  let known = Set(Plate.choices.map(\.name)).union(["Supertack Plate"])
  return value.components(separatedBy: ";").filter { !$0.isEmpty && !known.contains($0) }
}

extension Vault {
  func saveSlots(_ slots: [VirtualSlot], model: String, in catalog: Catalog,
                 factory: Factory, idle: () -> Bool) throws {
    let plan = try Plan(catalog, models:[model], batch:[:], slots:slots, factory:factory)
    try apply(plan,to:catalog,idle:idle)
  }
}

extension Catalog {
  func slotEdit(_ slots: [VirtualSlot], model:String, factory:Factory) throws -> (path:String, bytes:Data, reference:(url:URL,bytes:Data)) {
    let catalog = self
    let original = catalog.slots(model, factory: factory)
    guard !catalog.readOnly, !original.isEmpty, slots.map(\.plate) == original.map(\.plate),
          let path = catalog.machinePaths[model], let raw = catalog.files[path],
          var obj = try JSONSerialization.jsonObject(with: raw) as? JSON,
          let excluded = obj["not_support_bed_type"] as? String,
          let source = factory.catalog.machinePaths[model],
          let referenceBytes = factory.catalog.files[source],
          try Data(contentsOf: checkedPath(factory.catalog.root,source)) == referenceBytes
    else { throw Problem("Printer defaults missing or changed. Reload before editing virtual plates.") }
    var notes = catalog.plateDescriptions[model] ?? [:]
    var names = catalog.plateAliases[model] ?? [:]
    var hidden = excluded.components(separatedBy: ";").filter { !$0.isEmpty }
    var labels = Set<String>()
    for slot in slots {
      let key = slot.plate.name
      let alias = slot.alias.trimmingCharacters(in: .whitespacesAndNewlines)
      guard alias.count <= 60, !alias.contains(where: { $0.isNewline }),
            alias.isEmpty || labels.insert(alias.lowercased()).inserted else {
        throw Problem("Choose distinct names of up to 60 characters each.")
      }
      let note = slot.description.trimmingCharacters(in: .whitespacesAndNewlines)
      notes[key] = note.isEmpty ? nil : note
      names[key] = alias.isEmpty || alias == key ? nil : alias
      if slot.enabled {
        hidden.removeAll { $0 == key || (slot.id == "supertack" && $0 == "Supertack Plate") }
      } else if catalog.supports(model,slot.plate) {
        hidden.append(key)
      }
    }
    if notes.isEmpty { obj.removeValue(forKey: "platetemps_descriptions") }
    else { obj["platetemps_descriptions"] = notes }
    if names.isEmpty { obj.removeValue(forKey: "platetemps_aliases") }
    else { obj["platetemps_aliases"] = names }
    obj["not_support_bed_type"] = hidden.joined(separator: ";")
    let bytes = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
    return (path,bytes,(try checkedPath(factory.catalog.root,source),referenceBytes))
  }
}
