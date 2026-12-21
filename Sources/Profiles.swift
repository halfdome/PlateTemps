import Foundation

typealias JSON = [String: Any]
struct Problem: LocalizedError {
  let errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

struct Plate: Hashable, Identifiable {
  let id: String
  let name: String
  var keys: [String] { ["\(id)_plate_temp_initial_layer", "\(id)_plate_temp"] }
  static let choices = [
    Plate(id: "supertack", name: "Bambu Cool Plate SuperTack"),
    Plate(id: "textured", name: "Textured PEI Plate"),
    Plate(id: "hot", name: "Smooth PEI Plate / High Temp Plate"),
    Plate(id: "eng", name: "Engineering Plate"),
    Plate(id: "cool", name: "Cool Plate"),
    Plate(id: "effect", name: "3D Effect Plate"),
  ]
}

struct Pair: Equatable {
  let first: Int
  let rest: Int
  init(_ a: Int, _ b: Int) {
    first = a
    rest = b
  }
  var valid: Bool { (1...120).contains(first) && (1...120).contains(rest) }
  var label: String { "\(first) / \(rest) °C" }
}

struct Profile: Identifiable {
  let id: String
  let path: String
  let parent: String?
  let raw: JSON
  let effective: JSON
  let models: Set<String>
  let machines: [String]
  let material: String
  var title: String { id.components(separatedBy: " @").first ?? id }
  var custom: Bool { path.hasPrefix("user/") }
  var selectable: Bool { !models.isEmpty && (custom || (raw["instantiation"] as? String) == "true") }
  var nozzles: String {
    let values = machines.compactMap { preset in
      preset.split(separator: " ").first { Double($0) != nil }.map(String.init)
    }
    return Set(values).sorted().joined(separator: ", ") + " mm"
  }
  var protected: Bool {
    if (effective["filament_is_support"] as? [String])?.first == "1" && custom { return true }
    let name = (title + " " + material + " ").lowercased()
    return ["support", "-cf", "-rcf", "-gf", "carbon fiber", "glass fiber", " cf ", " gf "].contains
    { name.contains($0) }
  }
  func temperatures(_ plate: Plate) -> Pair? {
    if custom && plate.id == "effect" && plate.keys.allSatisfy({effective[$0] == nil}) {
      return Pair(0,0) // Display only. Saving always requires two valid values.
    }
    let nums = plate.keys.compactMap { key -> Int? in
      guard let strings = effective[key] as? [String], strings.count == 1 else { return nil }
      return Int(strings[0])
    }
    guard nums.count == 2 else { return nil }
    let pair = Pair(nums[0], nums[1])
    return pair.valid ? pair : nil
  }
}

func checkedPath(_ root: URL, _ relative: String) throws -> URL {
  let parts = relative.components(separatedBy: "/")
  guard !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }),
    relative.hasSuffix(".json")
  else { throw Problem("Invalid profile path: " + relative) }
  let user = parts.first == "user"
  if user {
    guard root.lastPathComponent == "system", (parts.count == 4 || (parts.count == 5 && parts[3] == "base")),
      parts[2] == "filament", parts[1] == "default" || parts[1].allSatisfy({$0.isNumber})
    else { throw Problem("Invalid custom preset path") }
  }
  let base = (user ? root.deletingLastPathComponent() : root).standardizedFileURL.resolvingSymlinksInPath()
  var result = base
  for part in parts {
    result.appendPathComponent(part)
    if try result.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true {
      throw Problem("Refusing symlink: " + relative)
    }
  }
  return result
}

struct Catalog {
  let root: URL
  let version: String
  let models: [String]
  let machinePaths: [String: String]
  let plateDescriptions: [String: [String: String]]
  private(set) var plateAliases: [String: [String: String]]
  private(set) var blocked: [String: Set<String>]
  let profiles: [String: Profile]
  let files: [String: Data]
  let visible: [Profile]
  static let standard = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/BambuStudio/system", isDirectory: true)
  let readOnly: Bool
  init(_ source: URL, readOnly: Bool = false) throws {
    self.readOnly = readOnly
    let root = source.standardizedFileURL.resolvingSymlinksInPath()
    guard readOnly || !root.path.contains(".app/"),
      FileManager.default.fileExists(atPath: root.appendingPathComponent("BBL.json").path)
    else {
      throw Problem(
        "Open Bambu Studio once and finish printer setup. Then reload or choose the system folder containing BBL.json. App bundles cannot be edited."
      )
    }
    var files = [String: Data]()
    func read(_ path: String) throws -> JSON {
      let data = try Data(contentsOf: checkedPath(root, path))
      guard let obj = try JSONSerialization.jsonObject(with: data) as? JSON else {
        throw Problem("Invalid JSON in " + path)
      }
      files[path] = data
      return obj
    }
    let index = try read("BBL.json")
    guard let printers = index["machine_model_list"] as? [JSON],
      let entries = index["filament_list"] as? [JSON],
      !printers.isEmpty, !entries.isEmpty
    else { throw Problem("Unrecognized BBL.json catalog.") }
    var paths = [String: String]()
    var descriptions = [String: [String: String]]()
    var aliases = [String: [String: String]]()
    var exclusions = [String: Set<String>]()
    for item in printers {
      guard let path = item["sub_path"] as? String, path.hasPrefix("machine/") else {
        throw Problem("Invalid machine entry.")
      }
      let obj = try read("BBL/" + path)
      guard let name = obj["name"] as? String else { throw Problem("Missing model name.") }
      paths[name] = "BBL/" + path
      if let value = obj["platetemps_descriptions"] {
        guard let notes = value as? [String: String] else { throw Problem("Invalid plate descriptions in " + path) }
        descriptions[name] = notes
      }
      if let value = obj["platetemps_aliases"] {
        guard let names = value as? [String: String] else { throw Problem("Invalid aliases in " + path) }
        aliases[name] = names
      }
      exclusions[name] = Set(
        (obj["not_support_bed_type"] as? String ?? "").components(separatedBy: ";"))
    }
    let modelNames = exclusions.keys.sorted { $0.count > $1.count }
    var raw = [String: (String, JSON)]()
    for item in entries {
      guard let path = item["sub_path"] as? String, path.hasPrefix("filament/") else {
        throw Problem("Invalid filament entry.")
      }
      let file = "BBL/" + path
      let obj = try read(file)
      guard let name = obj["name"] as? String, raw[name] == nil else {
        throw Problem("Missing or duplicate name in " + path)
      }
      raw[name] = (file, obj)
    }
    var result = [String: Profile]()
    func resolve(_ name: String, _ chain: Set<String>) throws -> Profile {
      if let cached = result[name] { return cached }
      guard let (path, obj) = raw[name], !chain.contains(name), chain.count < 64 else {
        throw Problem("Missing or circular parent: " + name)
      }
      var parent = obj["inherits"] as? String
      if path.hasPrefix("user/"), let source = parent, !source.isEmpty, raw["Custom · " + source] != nil {
        parent = "Custom · " + source
      }
      var effective = JSON()
      if let parent, !parent.isEmpty {
        effective = try resolve(parent, chain.union([name])).effective
      }
      effective.merge(obj) { _, value in value }
      let machines = effective["compatible_printers"] as? [String] ?? []
      var models = Set<String>()
      for machine in machines {
        guard
          let model = modelNames.first(where: {
            machine.hasPrefix($0 + " ") && machine.dropFirst($0.count + 1).first?.isNumber == true
          })
        else { throw Problem("Unknown machine preset: " + machine) }
        models.insert(model)
      }
      let material = (effective["filament_type"] as? [String])?.first ?? ""
      let record = Profile(
        id: name, path: path, parent: parent, raw: obj, effective: effective, models: models,
        machines: machines, material: material)
      result[name] = record
      return record
    }
    for name in raw.keys { _ = try resolve(name, []) }
    // Only the active Studio account, never the factory bundle or an unrelated user directory.
    let studio = root.deletingLastPathComponent()
    if !readOnly, root.lastPathComponent == "system",
       let data = try? Data(contentsOf:studio.appendingPathComponent("BambuStudio.conf")),
       let config = try? JSONSerialization.jsonObject(with:data) as? JSON,
       let app = config["app"] as? JSON, let account = app["preset_folder"] as? String,
       !account.isEmpty, account == "default" || account.allSatisfy({$0.isNumber}) {
      var candidates = [String:[(String,JSON,Data)]]()
      for suffix in ["filament","filament/base"] {
        let folder = "user/" + account + "/" + suffix
        let dir = studio.appendingPathComponent(folder)
        guard dir.resolvingSymlinksInPath().path == dir.path,
              let names = try? FileManager.default.contentsOfDirectory(atPath:dir.path) else {continue}
        for file in names where file.hasSuffix(".json") && !file.hasPrefix(".") {
          let path = folder + "/" + file
          guard let url = try? checkedPath(root,path),
                (try? url.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true,
                let bytes = try? Data(contentsOf:url),
                let obj = try? JSONSerialization.jsonObject(with:bytes) as? JSON,
                obj["from"] as? String == "User", let name = obj["name"] as? String, !name.isEmpty else {continue}
          candidates["Custom · " + name,default:[]].append((path,obj,bytes))
        }
      }
      for (id,values) in candidates where values.count == 1 && raw[id] == nil {
        let (path,obj,bytes) = values[0]
        files[path] = bytes
        raw[id] = (path,obj)
      }
      for id in candidates.keys { _ = try? resolve(id,[]) }
      let loaded = Set(result.values.map(\.path))
      files = files.filter { !$0.key.hasPrefix("user/") || loaded.contains($0.key) }
    }
    self.root = root
    self.files = files
    self.profiles = result
    self.version = index["version"] as? String ?? "Unknown"
    self.models = modelNames.sorted()
    self.machinePaths = paths
    self.plateDescriptions = descriptions
    self.plateAliases = aliases
    self.blocked = exclusions
    self.visible = result.values.filter(\.selectable).sorted { $0.id < $1.id }
  }
  func supports(_ model: String, _ plate: Plate) -> Bool {
    let disabled = blocked[model] ?? []
    return !disabled.contains(plate.name)
      && !(plate.id == "supertack" && disabled.contains("Supertack Plate"))
  }
  func eligible(_ selected: Set<String>, _ plate: Plate) -> [Profile] {
    let allowed = selected.filter { supports($0, plate) }
    return visible.filter {
      !$0.protected && !$0.material.isEmpty && !$0.models.isDisjoint(with: allowed)
        && $0.temperatures(plate) != nil
    }
  }
}

struct Factory {
  let catalog: Catalog
  init(_ location: URL) throws { catalog = try Catalog(location, readOnly: true) }
  func value(_ p:Profile, _ plate:Plate) -> Pair? {
    guard !p.custom, let match = catalog.profiles[p.id], match.selectable,
          match.material == p.material, !Set(match.machines).isDisjoint(with:p.machines),
          !match.models.isDisjoint(with:p.models) else {return nil}
    return match.temperatures(plate)
  }
}

struct Effect: Identifiable {
  let plate:Plate
  let profile: Profile
  let old: Pair
  let new: Pair
  let direct: Bool
  var id: String { plate.id + "/" + profile.id }
}

extension Catalog {
  // Both newly enabled and pending-disable slots remain editable until Apply.
  func previewing(_ slots: [VirtualSlot]?, for models: Set<String>) -> Catalog {
    guard let slots, models.count == 1, let model = models.first else { return self }
    var preview = self
    for slot in slots {
      if slot.enabled {
        preview.blocked[model]?.remove(slot.plate.name)
        if slot.id == "supertack" { preview.blocked[model]?.remove("Supertack Plate") }
      }
      let label = slot.alias.trimmingCharacters(in:.whitespacesAndNewlines)
      preview.plateAliases[model,default:[:]][slot.plate.name] = label.isEmpty || label == slot.plate.name ? nil : label
    }
    return preview
  }
}

struct SlotChange {
  let before: VirtualSlot
  let after: VirtualSlot
}

struct Plan {
  let slotChanges: [SlotChange]
  let factoryReference: (url:URL,bytes:Data)?
  let plates: [Plate]
  var summary:String {
    ((slotChanges.isEmpty ? [] : ["Virtual plates"]) + plates.map(\.name)).joined(separator:", ")
  }
  let selected: Set<String>
  let effects: [Effect]
  let edits: [String: Data]
  var extra: [String] { Set(effects.flatMap { $0.profile.models }).subtracting(selected).sorted() }
  init(_ catalog: Catalog, plate: Plate, models: Set<String>, choices: [String: Pair]) throws {
    try self.init(catalog,models:models,batch:[plate:choices])
  }
  init(_ original:Catalog,models:Set<String>,batch:[Plate:[String:Pair]],slots:[VirtualSlot]? = nil,factory:Factory? = nil) throws {
    var machineEdits = [String:Data]()
    if let slots {
      guard models.count == 1, let model = models.first, let factory else { throw Problem("Choose one printer with matching Studio defaults.") }
      let edit = try original.slotEdit(slots,model:model,factory:factory)
      let before = original.slots(model,factory:factory)
      slotChanges = zip(before,slots).compactMap { $0 == $1 ? nil : SlotChange(before:$0,after:$1) }
      factoryReference = edit.reference
      if !slotChanges.isEmpty { machineEdits[edit.path] = edit.bytes }
    } else {
      slotChanges = []
      factoryReference = nil
    }
    let catalog = original.previewing(slots,for:models)
    guard !catalog.readOnly, Set(batch.keys).isSubset(of:Plate.choices) else { throw Problem("Invalid editing target.") }
    var objects = [String:JSON]()
    var effects = [Effect]()
    let plates = Plate.choices.filter { !(batch[$0] ?? [:]).isEmpty }
    for plate in plates {
    let choices = batch[plate]!
    let allowed = Set(catalog.eligible(models, plate).map(\.id))
    guard !choices.isEmpty, Set(choices.keys).isSubset(of: allowed),
      choices.values.allSatisfy(\.valid)
    else {
      throw Problem("Select compatible presets and enter whole temperatures from 1 to 120 °C.")
    }
    var direct = Set<String>()
    for (name, temp) in choices {
      guard let p = catalog.profiles[name], p.temperatures(plate) != temp else { continue }
      var obj = objects[p.path] ?? p.raw
      obj[plate.keys[0]] = [String(temp.first)]
      obj[plate.keys[1]] = [String(temp.rest)]
      objects[p.path] = obj
      direct.insert(p.path)
    }
    for p in catalog.visible {
      var pair = [Int]()
      var affected = false
      for (index, key) in plate.keys.enumerated() {
        var cursor: Profile? = p
        while let node = cursor {
          if direct.contains(node.path), let temp = choices[node.id] {
            pair.append(index == 0 ? temp.first : temp.rest)
            affected = true
            break
          }
          if let values = node.raw[key] as? [String], let value = values.first, let num = Int(value)
          {
            pair.append(num)
            break
          }
          cursor = node.parent.flatMap { catalog.profiles[$0] }
        }
      }
      if !affected { continue }
      guard let old = p.temperatures(plate), pair.count == 2 else {
        throw Problem("An unsupported preset would inherit this edit: " + p.id)
      }
      let new = Pair(pair[0], pair[1])
      if new == old { continue }
      guard !p.protected else {
        throw Problem("A protected filament would inherit changes: " + p.id)
      }
      effects.append(Effect(plate:plate,profile:p,old:old,new:new,direct:direct.contains(p.path)))
    }
    }
    guard !objects.isEmpty || !machineEdits.isEmpty else { throw Problem("The selected temperatures already match.") }
    self.plates = plates
    self.selected = models
    self.effects = effects
    let temperatureEdits = try objects.mapValues {
      try JSONSerialization.data(withJSONObject:$0,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
    }
    self.edits = try temperatureEdits.merging(machineEdits) { _,_ in throw Problem("Overlapping printer and filament paths") }
  }
}

enum TemperatureMark: String, CaseIterable {
  case neutral = "Unchanged or default unavailable"
  case installed = "Current differs from default"
  case standard = "Matches Bambu default"
  case custom = "Differs from both current and default"
  case invalid = "Enter 1–120 °C"

  static func current(_ value:Int, stock:Int?) -> Self {
    guard let stock else {return .neutral}
    return value == stock ? .neutral : .installed
  }

  static func proposed(_ value:Int?, current:Int, stock:Int?) -> Self {
    guard let value, (1...120).contains(value) else {return .invalid}
    guard let stock else {return .neutral}
    if value == stock {return .standard}
    return value == current ? .neutral : .custom
  }
}

// Independent of the editor's printer, plate, search and checkbox selection.
struct DefaultRestore:Identifiable {
  let id=UUID()
  let plan:Plan
  let unmatched:Int
  let version:String

  init(_ catalog:Catalog, factory:Factory) throws {
    let models=Set(catalog.models)
    var batch=[Plate:[String:Pair]]()
    var missing=0
    var matched=0
    for plate in Plate.choices {
      for row in catalog.eligible(models,plate) where !row.custom {
        guard let stock=factory.value(row,plate) else {missing+=1; continue}
        matched+=1
        if stock != row.temperatures(plate) {batch[plate,default:[:]][row.id]=stock}
      }
    }
    guard matched>0 else {throw Problem("No eligible presets match the installed Bambu Studio defaults.")}
    guard !batch.isEmpty else {
      throw Problem("All \(matched) matched preset and plate combinations already use Bambu defaults. Unmatched combinations skipped: \(missing).")
    }
    let result=try Plan(catalog,models:models,batch:batch)
    for effect in result.effects {
      if effect.profile.custom && !effect.direct {continue}
      guard batch[effect.plate]?[effect.profile.id] == effect.new else {
        throw Problem("Restore stopped. A preset outside the matching defaults would inherit a change: "+effect.profile.id)
      }
    }
    plan=result
    unmatched=missing
    version=factory.catalog.version
  }
}

extension Plan {
  func verifySaved(in fresh:Catalog) throws {
    for (path,bytes) in edits where fresh.files[path] != bytes {
      throw Problem("The file changed after writing. Check Backups and reload before retrying. File: "+path)
    }
    for effect in effects where fresh.profiles[effect.profile.id]?.temperatures(effect.plate) != effect.new {
      throw Problem("The reloaded temperature differs from the requested value for "+effect.profile.id+" on "+effect.plate.name+". Check Backups before retrying.")
    }
  }
}

extension Catalog {
  func hiddenNames(_ model: String) -> Set<String> {
    Set((blocked[model] ?? []).filter { !$0.isEmpty }.map {
      $0 == "Supertack Plate" ? Plate.choices[0].name : $0
    })
  }
}

enum PlateVisibility: Equatable {
  case enabled, disabled, pending, mixed(Int,Int)

  init(saved:Bool, proposed:Bool) {
    self = saved != proposed ? .pending : (saved ? .enabled : .disabled)
  }

  var title:String {
    switch self {
    case .enabled: return "Enabled"
    case .disabled: return "Disabled"
    case .pending: return "Pending"
    case let .mixed(count,total): return "Enabled on \(count)/\(total)"
    }
  }

  // Native popup menus can strip SwiftUI foreground styles. Keep the text too.
  var marker:String {
    switch self {
    case .enabled: return "🟢"
    case .disabled: return "⚪"
    case .pending: return "🟠"
    case .mixed: return "🔵"
    }
  }
}

extension Catalog {
  func visibility(_ plate:Plate, for models:Set<String>, draft:[VirtualSlot]?) -> PlateVisibility? {
    guard !models.isEmpty else { return nil }
    let count = models.filter { supports($0,plate) }.count
    if models.count == 1, let slot = draft?.first(where: { $0.plate == plate }) {
      return PlateVisibility(saved:count == 1, proposed:slot.enabled)
    }
    if count == 0 { return .disabled }
    return count == models.count ? .enabled : .mixed(count,models.count)
  }

  func pickerLabel(_ plate:Plate, for models:Set<String>, draft:[VirtualSlot]?) -> String {
    let name = previewing(draft,for:models).plateLabel(plate,for:models)
    guard let status = visibility(plate,for:models,draft:draft) else { return name }
    return status.marker + " " + name + " (" + status.title + ")"
  }

  func plateLabel(_ p: Plate, for models: Set<String>) -> String {
    guard models.count == 1, let m = models.first, let name = plateAliases[m]?[p.name] else { return p.name }
    return name + " (" + p.name + ")"
  }
}

struct VirtualSlot: Equatable, Identifiable {
  let plate: Plate
  var enabled: Bool
  var alias: String
  var description: String = ""
  var id: String { plate.id }
}

extension Catalog {
  // Installed exclusions shrink as slots are enabled. The bundle retains the original capacity.
  func slots(_ model: String, factory: Factory) -> [VirtualSlot] {
    guard machinePaths[model] != nil, factory.catalog.machinePaths[model] != nil else { return [] }
    let hidden = factory.catalog.hiddenNames(model)
    return Plate.choices.filter { hidden.contains($0.name) }.map { plate in
      VirtualSlot(plate: plate, enabled: supports(model, plate),
                  alias: plateAliases[model]?[plate.name] ?? "",
                  description: plateDescriptions[model]?[plate.name] ?? "")
    }
  }
}

struct FilamentOrder {
  private static let priority = ["PLA", "PETG", "TPU"]
  private(set) var counts: [String:Int]

  init(counts: [String:Int] = [:]) { self.counts = counts }

  mutating func record(_ materials: [String]) {
    // A batch counts once per type, regardless of nozzle count or plate count.
    for type in Set(materials) where !type.isEmpty { counts[type, default:0] += 1 }
  }

  func precedes(_ a: String, _ b: String) -> Bool {
    if a == "BVOH" || b == "BVOH" { return a != "BVOH" }
    let left = Self.priority.firstIndex(of:a) ?? Self.priority.count
    let right = Self.priority.firstIndex(of:b) ?? Self.priority.count
    if left != right { return left < right }
    let x = counts[a, default:0], y = counts[b, default:0]
    return x == y ? a < b : x > y
  }
}
