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
      plate.keys[1]: ["45"], "cool_plate_temp": ["30"], "cool_plate_temp_initial_layer":["30"], "textured_plate_temp":["55"], "textured_plate_temp_initial_layer":["55"],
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
precondition(manualCount==items.count + models.count)
let manual=try vault.snapshots(for:c.root)[0].1
precondition(manual.manual)
var slots=c.slots(models[0],factory:factory)
precondition(slots.count == 1 && !slots[0].enabled)
slots[0].enabled=true
slots[0].alias="Frost"
slots[0].description="PLA · 25°C\nSmooth side"
do {
  let cool = slots[0].plate
  precondition(c.pickerLabel(cool,for:[],draft:nil) == cool.name)
  precondition(c.pickerLabel(cool,for:selected,draft:nil) == "⚪ Cool Plate (Disabled)")
  precondition(c.pickerLabel(cool,for:selected,draft:slots) == "🟠 Frost (Cool Plate) (Pending)")
  var named = slots
  named[0].enabled = false
  precondition(c.pickerLabel(cool,for:selected,draft:named) == "⚪ Frost (Cool Plate) (Disabled)")
  named[0].description = "Updated notes"
  precondition(c.visibility(cool,for:selected,draft:named) == .disabled)
  named[0].enabled = true
  precondition(c.visibility(cool,for:selected,draft:named) == .pending)
  named[0].enabled = false
  precondition(c.visibility(cool,for:selected,draft:named) == .disabled)
  let simulated = c.previewing(slots,for:selected)
  precondition(!c.supports(models[0],cool) && simulated.supports(models[0],cool))
  precondition(simulated.plateLabel(cool,for:selected) == "Frost (Cool Plate)")
  precondition(simulated.eligible(selected,cool).contains { $0.id == "Matte" })
  let mixed = try Plan(c, models:selected, batch:[cool:["Matte":Pair(25,24)],plate:["Matte":Pair(33,32)]],slots:slots,factory:factory)
  precondition(mixed.slotChanges.count == 1 && mixed.edits.count == 2 && mixed.effects.count == 2)
  let untouched = try Catalog(base)
  precondition(untouched.files == c.files)
  rejects { try vault.apply(mixed,to:c,idle:{false}) }
  var checks = 0
  rejects { try vault.apply(mixed,to:c,idle:{ checks += 1; return checks < 3 }) }
  let rolledBack = try Catalog(base)
  precondition(rolledBack.files == c.files)
  let previousCount = try vault.snapshots(for:c.root).count
  try vault.apply(mixed,to:c,idle:{true})
  let saved = try Catalog(base)
  try mixed.verifySaved(in:saved)
  precondition(saved.slots(models[0],factory:factory) == slots)
  precondition(saved.profiles["Matte"]?.temperatures(cool) == Pair(25,24))
  let records = try vault.snapshots(for:c.root)
  precondition(records.count == previousCount + 1 && records[0].1.originals.count == 2)
  var renamed = slots
  renamed[0].alias = "Frost II"
  precondition(saved.pickerLabel(cool,for:selected,draft:renamed) == "🟢 Frost II (Cool Plate) (Enabled)")
  var off = slots
  off[0].enabled = false
  precondition(saved.pickerLabel(cool,for:Set(models),draft:nil) == "🔵 Cool Plate (Enabled on 1/3)")
  precondition(saved.pickerLabel(cool,for:selected,draft:nil) == "🟢 Frost (Cool Plate) (Enabled)")
  precondition(saved.pickerLabel(cool,for:selected,draft:off) == "🟠 Frost (Cool Plate) (Pending)")
  precondition(saved.previewing(off,for:selected).supports(models[0],cool))
  let disable = try Plan(saved,models:selected,batch:[cool:["Matte":Pair(21,20)]],slots:off,factory:factory)
  try vault.apply(disable,to:saved,idle:{true})
  let hidden = try Catalog(base)
  try disable.verifySaved(in:hidden)
  precondition(hidden.pickerLabel(cool,for:selected,draft:nil) == "⚪ Frost (Cool Plate) (Disabled)")
  precondition(!hidden.supports(models[0],cool) && hidden.profiles["Matte"]?.temperatures(cool) == Pair(21,20))
  try vault.undo(vault.snapshots(for:c.root)[0].1,in:hidden,idle:{true})
  let visible = try Catalog(base)
  precondition(visible.files == saved.files)
  try vault.undo(records[0].1,in:visible,idle:{true})
  let restored = try Catalog(base)
  precondition(restored.files == c.files)
  print("PASS • combined enable/disable, preview alias, merged temperatures, one backup, rollback and undo")
}
rejects {try vault.saveSlots(slots,model:models[0],in:c,factory:factory,idle:{false})}
rejects {try vault.saveSlots(slots+[VirtualSlot(plate:plate,enabled:true,alias:"")],model:models[0],in:c,factory:factory,idle:{true})}
try vault.saveSlots(slots,model:models[0],in:c,factory:factory,idle:{true})
let live=try Catalog(base)
precondition(live.slots(models[0],factory:factory)==slots)
precondition(live.slots(models[1],factory:factory).first?.enabled==false)
rejects {try vault.saveSlots(slots,model:models[0],in:c,factory:factory,idle:{true})}
var pendingOff = slots
pendingOff[0].enabled = false
let beforeApply = try Catalog(base)
precondition(beforeApply.slots(models[0],factory:factory) == slots)
rejects { try vault.saveSlots(pendingOff,model:models[0],in:live,factory:factory,idle:{false}) }
let blockedOff = try Catalog(base)
precondition(blockedOff.files == live.files)
try vault.saveSlots(pendingOff,model:models[0],in:live,factory:factory,idle:{true})
let appliedOff = try Catalog(base)
precondition(appliedOff.slots(models[0],factory:factory) == pendingOff)
precondition(!appliedOff.supports(models[0],slots[0].plate))
let offBackup = try vault.snapshots(for:live.root)[0].1
try vault.undo(offBackup,in:appliedOff,idle:{true})
let undoOff = try Catalog(base)
precondition(undoOff.files == live.files)
print("PASS • stage disable, block while running, apply and restore")
var noNotes = slots
noNotes[0].description = ""
try vault.saveSlots(noNotes,model:models[0],in:live,factory:factory,idle:{true})
let clearedNotes = try Catalog(base)
precondition(clearedNotes.slots(models[0],factory:factory)==noNotes)
precondition(clearedNotes.plateDescriptions[models[0]] == nil)
let noteBackup = try vault.snapshots(for:live.root)[0].1
try vault.undo(noteBackup,in:clearedNotes,idle:{true})
let restoredNotes = try Catalog(base)
precondition(restoredNotes.files == live.files)
print("PASS • multiline description, clear without renaming, exact undo")
try vault.undo(manual,in:restoredNotes,idle:{true})
let afterManual=try Catalog(base)
precondition(afterManual.files==c.files)
print("PASS • printer isolation, unsupported slot rejection, stale and running guards, manual undo")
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
      for profile in restored.eligible(Set(restored.models),surface) where !profile.custom {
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
  let folder = temp.appendingPathComponent("mirror")
  let copy = folder.appendingPathComponent("system")
  try fm.createDirectory(at:copy,withIntermediateDirectories:true)
  let accounts = Set(installed.files.keys.filter{$0.hasPrefix("user/")}.map{String($0.split(separator:"/")[1])})
  if let account = accounts.first {
    try JSONSerialization.data(withJSONObject:["app":["preset_folder":account]]).write(to:folder.appendingPathComponent("BambuStudio.conf"))
  }
  for (path, data) in installed.files {
    let file = (path.hasPrefix("user/") ? folder : copy).appendingPathComponent(path)
    try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: file)
  }
  let mirror = try Catalog(copy)

  precondition(mirror.files == installed.files)
  let custom = mirror.visible.filter{$0.custom}
  print("Custom presets",custom.count)
  let surface = Plate.choices.last!
  let sunlu = mirror.eligible(Set(mirror.models),surface).filter{$0.custom && $0.title.contains("SUNLU HTPLA")}
  if !sunlu.isEmpty {
    let plan = try Plan(mirror,plate:surface,models:Set(mirror.models),choices:Dictionary(uniqueKeysWithValues:sunlu.map{($0.id,Pair(47,48))}))
    precondition(plan.edits.keys.allSatisfy{$0.hasPrefix("user/")})
    try vault.apply(plan,to:mirror,idle:{true})
    let saved = try Catalog(copy)
    try plan.verifySaved(in:saved)
    try vault.undo(vault.snapshots(for:copy)[0].1,in:saved,idle:{true})
    let undone = try Catalog(copy)
    precondition(undone.files == mirror.files)
    print("PASS SUNLU HTPLA effect edit and exact undo",sunlu.count)
  }
  let hasOverrides = Plate.choices.contains { surface in
    mirror.eligible(Set(mirror.models),surface).contains { profile in
      guard let stock=bundled.value(profile,surface) else {return false}
      return profile.temperatures(surface) != stock
    }
  }
  if hasOverrides {
    do {
    let input=mirror
    let source=bundled
    let preview=try DefaultRestore(input,factory:source)
    let action=preview.plan
    rejects {try vault.apply(action,to:input,idle:{false})}
    try vault.apply(action,to:input,idle:{true})
    let restored=try Catalog(input.root)
    for surface in Plate.choices {
      for profile in restored.eligible(Set(restored.models),surface) where !profile.custom {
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
    } catch let error as Problem where error.localizedDescription.hasPrefix("Restore stopped. A preset outside") {
      let unchanged = try Catalog(copy)
      precondition(unchanged.files == mirror.files)
      print("Blocked unsafe global restore:", error.localizedDescription)
    }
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


if CommandLine.arguments.contains("--installed") {
  let source = try Factory(URL(fileURLWithPath:"/Applications/BambuStudio.app/Contents/Resources/profiles"))
  let folder = temp.appendingPathComponent("slot-tests")
  try fm.copyItem(at: Catalog.standard, to: folder)
  let initial = try Catalog(folder)
  for m in initial.models {
    let original = initial.slots(m,factory:source)
    print(m, original.filter(\.enabled).count, "enabled of", original.count)
    guard !original.isEmpty else { continue }
    let slots = original.map { VirtualSlot(plate:$0.plate,enabled:true,alias:"Test " + $0.id,description:m + " · " + $0.id) }
    try vault.saveSlots(slots,model:m,in:initial,factory:source,idle:{true})
    let check = try Catalog(folder)
    precondition(check.slots(m,factory:source) == slots)
    precondition(check.files.keys.filter{check.files[$0] != initial.files[$0]} == [initial.machinePaths[m]!])
    for slot in slots {
      let profiles = check.eligible([m],slot.plate)
      if let row = profiles.first(where:{$0.title=="Bambu PLA Basic"}) {
        precondition(source.value(row,slot.plate) != nil)
        let plan = try Plan(check,plate:slot.plate,models:[m],choices:[row.id:Pair(32,31)])
        precondition(plan.effects.contains{$0.new == Pair(32,31)})
      }
    }
    let snap = try vault.snapshots(for:check.root)[0].1
    try vault.undo(snap,in:check,idle:{true})
    let restored = try Catalog(folder)
    precondition(restored.files == initial.files)
  }
  print("PASS • installed model copies, alias persistence, temperature plans and exact restore")
}

do {
  var usage = FilamentOrder()
  let types = ["ASA", "TPU-AMS", "PETG", "PC", "ABS", "TPU", "PLA"]
  precondition(types.sorted(by:usage.precedes) == ["PLA","PETG","TPU","ABS","ASA","PC","TPU-AMS"])
  usage.record(["PC","PC","PC","ABS"])
  usage.record(["PC","ASA"])
  precondition(usage.counts["PC"] == 2)
  let frequentSupport = FilamentOrder(counts: ["BVOH": 99, "PC": 1])
  precondition(["BVOH","TPU","PVA","PC","PLA","PETG"].sorted(by:frequentSupport.precedes)
    == ["PLA","PETG","TPU","PC","PVA","BVOH"])
  precondition(!frequentSupport.precedes("BVOH","BVOH"))
  precondition(["BVOH","PVA"].sorted(by:usage.precedes) == ["PVA","BVOH"])
  let suite = "PlateTempsTests-" + UUID().uuidString
  let settings = UserDefaults(suiteName:suite)!
  defer { settings.removePersistentDomain(forName:suite) }
  settings.set(usage.counts,forKey:"usage")
  let restored = FilamentOrder(counts: settings.dictionary(forKey:"usage") as! [String:Int])
  precondition(types.sorted(by:restored.precedes) == ["PLA","PETG","TPU","PC","ABS","ASA","TPU-AMS"])
  precondition(["PC","PETG","ABS"].sorted(by:restored.precedes) == ["PETG","PC","ABS"])
  print("PASS • priority types, frequency, batch deduplication, persistence, ties and filtered lists")
}
