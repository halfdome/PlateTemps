import Foundation

let fm = FileManager.default
let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try fm.createDirectory(at: temp, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: temp) }
let vault = Vault(directory: temp.appendingPathComponent("backups"))
let base = temp.appendingPathComponent("system")
let plate = Plate.choices[0]
func rejects(_ action: () throws -> Void) {
  do {
    try action()
    fatalError("Expected an error")
  } catch {}
}
func put(_ path: String, _ data: JSON) throws {
  let file = base.appendingPathComponent(path)
  try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
  try JSONSerialization.data(withJSONObject: data).write(to: file)
}
let models = ["Bambu Lab A", "Bambu Lab A Pro", "Bambu Lab C"]
for m in models {
  try put("BBL/machine/" + m + ".json", ["name": m, "not_support_bed_type": "Cool Plate"])
}
let items = ["base", "Basic", "Matte", "PLA-CF", "Support", "Disabled", "Inherited", "PETG"]
try put(
  "BBL.json",
  [
    "version": "1", "machine_model_list": models.map { ["sub_path": "machine/" + $0 + ".json"] },
    "filament_list": items.map { ["sub_path": "filament/vendor/" + $0 + ".json"] },
  ])
for item in items {
  var obj: JSON = [
    "name": item, "instantiation": "true", "inherits": "base",
    "compatible_printers": [models[0] + " 0.4 nozzle"],
  ]
  switch item {
  case "base":
    obj = [
      "name": item, "instantiation": "false", "filament_type": ["PLA"], plate.keys[0]: ["45"],
      plate.keys[1]: ["45"], "cool_plate_temp": ["30"], "textured_plate_temp":["55"], "textured_plate_temp_initial_layer":["55"],
    ]
  case "Basic": obj["compatible_printers"] = [models[0] + " 0.4 nozzle", models[1] + " 0.6 nozzle"]
  case "Disabled": obj[plate.keys[0]] = ["0"]
  case "PETG": obj["filament_type"] = ["PETG"]
  case "Inherited":
    obj["inherits"] = "Basic"
    obj["compatible_printers"] = [models[2] + " 0.2 nozzle"]
    obj[plate.keys[1]] = ["42"]
  default: break
  }
  try put("BBL/filament/vendor/" + item + ".json", obj)
}
let c = try Catalog(base)
let selected: Set<String> = [models[0]]
precondition(c.eligible(selected, plate).count == 3)
precondition(c.eligible(selected, Plate.choices[4]).isEmpty)
for name in ["Disabled", "Support", "PLA-CF"] {
  rejects { _ = try Plan(c, plate: plate, models: selected, choices: [name: Pair(30, 30)]) }
}
for n in [0, 121] {
  rejects { _ = try Plan(c, plate: plate, models: selected, choices: ["Basic": Pair(n, n)]) }
}
let plan = try Plan(
  c, plate: plate, models: selected, choices: ["Basic": Pair(40, 39), "Matte": Pair(24, 25)])
precondition(
  plan.edits.count == 2 && plan.effects.count == 3 && plan.extra == Array(models.dropFirst()))
precondition(plan.effects.first { $0.profile.id == "Inherited" }?.new == Pair(40, 42))
rejects { try vault.apply(plan, to: c, idle: { false }) }
var calls = 0
rejects {
  try vault.apply(
    plan, to: c,
    idle: {
      calls += 1
      return calls < 3
    })
}
let rolled = try Catalog(base)
precondition(rolled.files == c.files)
try vault.apply(plan, to: c, idle: { true })
let updated = try Catalog(base)
try plan.verifySaved(in:updated)
rejects {try plan.verifySaved(in:c)}
precondition(updated.profiles["Matte"]?.temperatures(plate) == Pair(24, 25))
rejects { try vault.apply(plan, to: c, idle: { true }) }
let snap = try vault.snapshots(for: c.root)[0].1
try vault.undo(snap, in: updated, idle: { true })
let restored = try Catalog(base)
precondition(restored.files == c.files)
rejects { _ = try checkedPath(base, "../outside.json") }
print(
  "PASS • filters, shared printers, inheritance, validation, stale files, interruption and byte-exact restore"
)
let stock=temp.appendingPathComponent("Studio.app/Contents/Resources/profiles")
try fm.createDirectory(at:stock.deletingLastPathComponent(),withIntermediateDirectories:true)
try fm.copyItem(at:base,to:stock)
let factory=try Factory(stock)
rejects { _=try Catalog(stock) }
rejects { _=try Plan(factory.catalog,plate:plate,models:selected,choices:["Basic":Pair(33,34)]) }
let textured=Plate.choices[1]
let manualCount=try vault.backup(c)
precondition(manualCount==items.count)
let manual=try vault.snapshots(for:c.root)[0].1
precondition(manual.manual)
let multi=try Plan(c,models:selected,batch:[plate:["Basic":Pair(28,27),"PETG":Pair(67,66)],textured:["Basic":Pair(49,48)]])
precondition(multi.edits.count==2 && multi.effects.count==5)
try vault.apply(multi,to:c,idle:{true})
let edited=try Catalog(base)

  do {
    let input=edited
    let source=factory
    let preview=try DefaultRestore(input,factory:source)
    let action=preview.plan
    rejects {try vault.apply(action,to:input,idle:{false})}
    try vault.apply(action,to:input,idle:{true})
    let restored=try Catalog(input.root)
    for surface in Plate.choices {
      for profile in restored.eligible(Set(restored.models),surface) {
        let expected=source.value(profile,surface) ?? input.profiles[profile.id]!.temperatures(surface)
        precondition(profile.temperatures(surface)==expected)
      }
    }
    rejects {_=try DefaultRestore(restored,factory:source)}
    let recovery=try vault.snapshots(for:input.root)[0].1
    try vault.undo(recovery,in:restored,idle:{true})
    let undone=try Catalog(input.root)
    precondition(undone.files==input.files)
    print("PASS • global defaults and byte-exact undo",action.edits.count,"files",action.effects.count,"changes",preview.unmatched,"unmatched")
  }
let basic=edited.profiles["Basic"]!
precondition(basic.temperatures(plate)==Pair(28,27) && basic.temperatures(textured)==Pair(49,48))
let defaultPair=factory.value(basic,plate)!
precondition(defaultPair==Pair(45,45))
let reset=try Plan(edited,plate:plate,models:selected,choices:["Basic":defaultPair])
try vault.apply(reset,to:edited,idle:{true})
let reverted=try Catalog(base)
precondition(reverted.profiles["Basic"]!.temperatures(plate)==Pair(45,45))
precondition(reverted.profiles["Basic"]!.temperatures(textured)==Pair(49,48))
precondition(reverted.profiles["PETG"]!.temperatures(plate)==Pair(67,66))
rejects { _=try vault.backup(c) }
try vault.undo(manual,in:reverted,idle:{true})
let manualRestored=try Catalog(base)
precondition(manualRestored.files==c.files)
print("PASS • manual backup and restore, stale catalog rejection")
print("PASS • multiple materials and plates, merged file edits, factory reset, read-only guard")
if CommandLine.arguments.contains("--installed") {
  let bundled=try Factory(URL(fileURLWithPath:"/Applications/BambuStudio.app/Contents/Resources/profiles"))

  let installed = try Catalog(Catalog.standard)
  let copy = temp.appendingPathComponent("mirror")
  for (path, data) in installed.files {
    let file = copy.appendingPathComponent(path)
    try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: file)
  }
  let mirror = try Catalog(copy)

  let hasOverrides = Plate.choices.contains { surface in
    mirror.eligible(Set(mirror.models),surface).contains { profile in
      guard let stock=bundled.value(profile,surface) else {return false}
      return profile.temperatures(surface) != stock
    }
  }
  if hasOverrides {
    let input=mirror
    let source=bundled
    let preview=try DefaultRestore(input,factory:source)
    let action=preview.plan
    rejects {try vault.apply(action,to:input,idle:{false})}
    try vault.apply(action,to:input,idle:{true})
    let restored=try Catalog(input.root)
    for surface in Plate.choices {
      for profile in restored.eligible(Set(restored.models),surface) {
        let expected=source.value(profile,surface) ?? input.profiles[profile.id]!.temperatures(surface)
        precondition(profile.temperatures(surface)==expected)
      }
    }
    rejects {_=try DefaultRestore(restored,factory:source)}
    let recovery=try vault.snapshots(for:input.root)[0].1
    try vault.undo(recovery,in:restored,idle:{true})
    let undone=try Catalog(input.root)
    precondition(undone.files==input.files)
    print("PASS • global defaults and byte-exact undo",action.edits.count,"files",action.effects.count,"changes",preview.unmatched,"unmatched")
  }
  let count=try vault.backup(mirror)
  print("Manual snapshot verified",count)
  let snapshot=try vault.snapshots(for:mirror.root)[0].1
  for model in ["Bambu Lab H3C", "Bambu Lab X1 Carbon"] where mirror.models.contains(model) {
    let a = mirror.eligible([model], plate).filter { ["PLA", "PETG"].contains($0.material) }
    print(model,a.count,"default matches",a.filter{bundled.value($0,plate) != nil}.count)
    guard !a.isEmpty else {continue}
    let p = try Plan(
      mirror, plate: plate, models: [model],
      choices: Dictionary(uniqueKeysWithValues: a.map { ($0.id, $0.material == "PLA" ? Pair(38, 39) : Pair(63, 64)) }))
    try vault.apply(p, to: mirror, idle: { true })
    let after = try Catalog(copy)
    try p.verifySaved(in:after)
    for profile in a {
      let expected = profile.material == "PLA" ? Pair(38,39) : Pair(63,64)
      precondition(after.profiles[profile.id]?.temperatures(plate) == expected)
    }
    for effect in p.effects {
      precondition(after.profiles[effect.profile.id]?.temperatures(plate) == effect.new)
    }
    let record = try vault.snapshots(for: mirror.root)[0].1
    try vault.undo(model.contains("H3C") ? record : snapshot, in: after, idle: { true })
    let back = try Catalog(copy)
    precondition(back.files == installed.files)
    print("PASS • copy of", model, p.edits.count, "files,", p.effects.count, "affected presets")
  }
}

do {
  precondition(TemperatureMark.current(40,stock:45) == .installed)
  precondition(TemperatureMark.current(45,stock:45) == .neutral)
  precondition(TemperatureMark.current(40,stock:nil) == .neutral)
  precondition(TemperatureMark.proposed(45,current:40,stock:45) == .standard)
  precondition(TemperatureMark.proposed(45,current:45,stock:45) == .standard)
  precondition(TemperatureMark.proposed(40,current:40,stock:45) == .neutral)
  precondition(TemperatureMark.proposed(39,current:40,stock:45) == .custom)
  precondition(TemperatureMark.proposed(39,current:45,stock:45) == .custom)
  precondition(TemperatureMark.proposed(39,current:40,stock:nil) == .neutral)
  precondition(TemperatureMark.proposed(nil,current:40,stock:45) == .invalid)
  precondition(TemperatureMark.proposed(121,current:40,stock:45) == .invalid)
  print("PASS • per-layer color rules, unavailable defaults and invalid values")
}

do {
  let url = temp.appendingPathComponent("settings/PlateNames.json")
  let initial = try PlateNames.read(url)
  let cool = Plate(id: "cool", name: "Cool Plate")
  let first = try initial.saving([cool.name: " Cold plate "], for: models[0], to: url)
  let loaded = try PlateNames.read(url)
  precondition(loaded == first)
  precondition(loaded.label(cool, [models[0]]) == "Cold plate (Cool Plate)")
  precondition(loaded.label(cool, [models[1]]) == cool.name)
  precondition(loaded.label(cool, Set(models)) == cool.name)
  rejects { _ = try initial.saving([:], for: models[0], to: url) }
  let next = try loaded.saving([cool.name: "Another"], for: models[1], to: url)
  let cleared = try next.saving([cool.name: " "], for: models[0], to: url)
  precondition(cleared.plateAliases == [models[1]: [cool.name: "Another"]])
  try Data("broken".utf8).write(to: url)
  rejects { _ = try cleared.saving([:], for: models[1], to: url) }
  print("Plate name tests passed")
}
