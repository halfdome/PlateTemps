import AppKit
import SwiftUI
import Combine

private let mint = Color(nsColor:NSColor(name:nil) { appearance in
  appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua
    ? NSColor(srgbRed:0.29,green:0.86,blue:0.73,alpha:1)
    : NSColor(srgbRed:0,green:0.40,blue:0.33,alpha:1)
})
private let actionColor = Color(red:0,green:0.42,blue:0.35)
private let warning = Color(nsColor:NSColor(name:nil) { appearance in
  appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? .systemOrange
    : NSColor(srgbRed:0.61,green:0.29,blue:0,alpha:1)
})
private func short(_ s: String) -> String { s.replacingOccurrences(of: "Bambu Lab ", with: "") }
private func studioClosed() -> Bool {
  NSRunningApplication.runningApplications(withBundleIdentifier: "com.bambulab.bambu-studio")
    .isEmpty
}

@main struct PlateTempsApp: App {
  var body: some Scene {
    Window("PlateTemps", id: "editor") { Editor().frame(minWidth: 1110, minHeight: 680) }
      .defaultSize(width: 1210, height: 800)
      .commands { CommandGroup(replacing: .newItem) {} }
  }
}

extension Pair { var numbers:String {valid ? "\(first) / \(rest)" : "Unset"} }
struct Cell:Hashable {let plate:Plate;let name:String}
struct Input {
  var a:String
  var b:String
  init(_ p:Pair){a=p.valid ? String(p.first):"";b=p.valid ? String(p.rest):""}
  var value:Pair? {
    let pair=Pair(Int(a) ?? 0,Int(b) ?? 0)
    return pair.valid ? pair:nil
  }
}
struct Line:Identifiable {
  let profile:Profile
  let plate:Plate
  let current:Pair
  let stock:Pair?
  var key:Cell{Cell(plate:plate,name:profile.id)}
  var id:String{profile.id}
  var changed:Bool {stock != nil && stock != current}
  var subtype:String {profile.title + "  ·  " + (stock?.numbers ?? "—")}
  var keywords:String{profile.material+" "+profile.id+" "+profile.machines.joined(separator:" ")}
}

extension TemperatureMark {
  var color:Color {
    switch self {
    case .installed: return .orange
    case .standard: return .green
    case .custom: return .yellow
    case .neutral: return .clear
    case .invalid: return .red
    }
  }
}

private struct TemperatureBadge:View {
  let text:String
  let mark:TemperatureMark
  var body:some View {
    Text(text).fontWeight(mark == .neutral ? .regular:.semibold)
      .padding(.horizontal,3).padding(.vertical,2)
      .background(mark.color.opacity(0.27),in:RoundedRectangle(cornerRadius:4))
      .help(mark.rawValue)
  }
}

private struct PairDisplay:View {
  let value:Pair
  let stock:Pair?
  var previous:Pair? = nil

  func mark(_ first:Bool)->TemperatureMark {
    let number=first ? value.first : value.rest
    let base=first ? stock?.first : stock?.rest
    if let previous {
      return .proposed(number,current:first ? previous.first : previous.rest,stock:base)
    }
    return .current(number,stock:base)
  }
  var body:some View {
    HStack(spacing:1) {
      TemperatureBadge(text:value.valid ? String(value.first) : "–",mark:mark(true))
      Text("/").foregroundStyle(.secondary)
      TemperatureBadge(text:value.valid ? String(value.rest) : "–",mark:mark(false))
    }.monospacedDigit().fixedSize()
  }
}

struct Editor: View {
  @State private var studioPath=""
  @State private var studioVersion=""
  @State private var factory:Factory?
  @State private var rows=[Line]()
  @State private var filamentOrder = FilamentOrder()
  @State private var drafts=[Cell:Input]()
  @State private var root = Catalog.standard
  @State private var catalog: Catalog?
  @State private var selected = Set<String>()

  @State private var temperatures = false
  @AppStorage("hideEffectPlateNotice") private var hideEffectNotice = false
  @State private var guide = false
  @State private var showBulk = false
  @State private var profileInfo = false
  @State private var confirmDiscard = false
  @State private var backupNotice = ""
  @State private var stagedSlots: [VirtualSlot]?
  private var editingTemps: Bool { !drafts.isEmpty || !detail.isEmpty }
  private var editing: Bool { editingTemps || stagedSlots != nil }
  @State private var plate = Plate.choices[0]
  @State private var detail=[Line]()
  @State private var detailTitle=""
  @State private var before=[Cell:Input]()
  @State private var returnedToCurrent=Set<String>()
  @State private var previousMarks=Set<String>()
  @State private var previousSearch=""
  @State private var excluded=Set<Cell>()
  @State private var expandedSubtypes=Set<String>()
  @State private var folded=Set<String>()
  @State private var byType = true
  @State private var search = ""
  @State private var first = ""
  @State private var rest = ""
  @State private var linked = true
  @State private var marked = Set<String>()
  @State private var pending: Plan?
  private struct BackupList:Identifiable {
    let id=UUID()
    let records:[(URL,Snapshot)]
  }
  @State private var history:BackupList?
  @State private var studioRunning = !studioClosed()
  @State private var receipt=""
  @State private var busy = false
  @State private var message = ""
  @State private var failure = ""
  private let vault = Vault.standard

  var body: some View {
    HStack(spacing: 0) {
      sidebar.frame(width: 220).background(.regularMaterial)
      Divider()
      VStack(spacing: 0) {
        navigation.frame(maxWidth:1160)
        Divider()
        if selected.isEmpty && catalog != nil {
          workflow.padding(.horizontal,26).padding(.top,22).frame(maxWidth:1160)
        }
        if let c = catalog {
          Group {
            if temperatures {
              if detail.isEmpty {panel(c.previewing(stagedSlots,for:selected))} else {detailPanel}
            } else {
              platePage(c)
            }
          }.frame(maxWidth:1160,maxHeight:.infinity)
          if detail.isEmpty { Divider(); draftBar(c) }
        } else {
          Spacer()
          Image(systemName: "square.stack.3d.up").font(.system(size: 46)).foregroundStyle(mint)
          Text(busy ? "Reading Bambu Studio profiles…" : "Find Bambu Studio profiles").font(
            .title2.bold())
          if !busy {
            Text("Open Bambu Studio and finish printer setup. Then choose the system folder containing BBL.json.").foregroundStyle(.secondary)
            Button("Choose folder…") { choose() }.padding()
          }
          Spacer()
        }
      }.frame(maxWidth:.infinity).background(Color(nsColor: .windowBackgroundColor))
    }
    .tint(mint)
    .disabled(busy)
    .onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()) { _ in
      studioRunning = !studioClosed()
    }
    .interactiveDismissDisabled(busy || editing)
    .alert("Saved and verified",isPresented:Binding(get:{!receipt.isEmpty},set:{if !$0 {receipt=""}})){
      Button("OK"){receipt=""}
    } message:{Text(receipt)}
    .alert("Backup verified",isPresented:Binding(get:{!backupNotice.isEmpty},set:{if !$0 {backupNotice=""}})){
      Button("OK"){backupNotice=""}
    } message:{Text(backupNotice)}
    .overlay {
      if busy {
        ProgressView().padding(18).background(
          .regularMaterial, in: RoundedRectangle(cornerRadius: 12))
      }
    }
    .onAppear {
      if catalog == nil { reload() }

    }
    .onChange(of: temperatures) { isTemp in
      if isTemp && detail.isEmpty { rebuild() }
    }
    .onChange(of: selected) { _ in excluded=[]; rebuild() }
    .onChange(of: plate) { _ in rebuild() }

    .sheet(isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
      if let p = pending {
        Review(
          plan: p, factory:factory, cancel: { pending = nil },
          apply: {
            pending = nil
            save(plan: p)
          })
      }
    }
    .sheet(item: $history) { list in historyView(list.records) }
    .alert(
      "PlateTemps",
      isPresented: Binding(get: { !failure.isEmpty }, set: { if !$0 { failure = "" } })
    ) {
      Button("OK") { failure = "" }
    } message: {
      Text(failure)
    }
  }
  private var workflow:some View {
    QuickStart(temperatures:temperatures, selection:selected.count, details:!detail.isEmpty,
               editing:editing, available:!rows.isEmpty)
  }

  private func tab(_ name:String,_ icon:String,_ value:Bool) -> some View {
    let active = temperatures == value
    return Button { temperatures = value } label: {
      Label(name, systemImage:icon)
        .font(.system(size:14,weight:active ? .semibold : .medium))
        .foregroundStyle(active ? Color.primary : Color.secondary)
        .padding(.horizontal,4).frame(height:56).contentShape(Rectangle())
        .overlay(alignment:.bottom) {
          if active { Capsule().fill(mint).frame(height:3) }
        }
    }.buttonStyle(.plain).disabled(!detail.isEmpty)
      .accessibilityAddTraits(active ? .isSelected : [])
      .help(detail.isEmpty ? name : "Choose Keep edits or Cancel to leave preset details.")
  }

  private var navigation:some View {
    HStack(spacing:22) {
      tab("Virtual plates","square.3.layers.3d",false)
      tab("Temperature settings","thermometer.medium",true)
      Spacer(minLength:6)
      Button { guide.toggle() } label: { Label("Guide",systemImage:"questionmark.circle") }
        .popover(isPresented:$guide,arrowEdge:.bottom) {
          VStack(alignment:.leading,spacing:16) {
            Text("Using PlateTemps").font(.title2.bold())
            workflow
            Divider()
            Text("Initial is the first layer. Other covers all remaining layers. Select rows and open Bulk edit to fill several at once.")
            Text("Includes system and active-account custom presets. Search Custom to filter. A dash means no saved value. Support, CF, GF and unsupported combinations are excluded.").foregroundStyle(.secondary)
            Divider()
            Toggle("Show notice when enabling 3D Effect Plate", isOn:Binding(
              get:{ !hideEffectNotice }, set:{ hideEffectNotice = !$0 }
            )).toggleStyle(.checkbox)
          }.fixedSize(horizontal:false,vertical:true).padding(20).frame(width:405)
        }
      Divider().frame(height:18)
      Button { showHistory() } label: { Label("Backups",systemImage:"clock.arrow.circlepath") }
        .disabled(catalog == nil)
      Menu {
        Button("Back up now") { backUpNow() }.disabled(catalog == nil)
        Divider()
        Button("Reload profiles") { reload() }.disabled(editing)
        Button("Choose profiles folder…") { choose() }.disabled(editing)
      } label: { Image(systemName:"ellipsis.circle").font(.title3) }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .accessibilityLabel("More actions").help("Back up now, reload or choose profiles")
    }.buttonStyle(.plain).foregroundStyle(.secondary).padding(.horizontal,26)
  }

  func reset() {
    marked.removeAll()
    first = ""
    rest = ""
    search = ""
    message = ""
  }
  func choose() {
    let picker = NSOpenPanel()
    picker.canChooseDirectories = true
    picker.canChooseFiles = false
    picker.allowsMultipleSelection = false
    picker.prompt = "Use system folder"
    picker.message = "Select BambuStudio/system containing BBL.json and the BBL folder."
    if picker.runModal() == .OK, let folder = picker.url {
      root = folder
      selected = []
      reload()
    }
  }
  func reload(_ note: String = "", verifying plan:Plan? = nil, countUsage: Bool = false) {
    excluded=[]
    busy = true
    reset(); drafts=[:]; stagedSlots=nil
    let location = root
    let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.bambulab.bambu-studio")
    let paths=[app,URL(fileURLWithPath:"/Applications/BambuStudio.app"),FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/BambuStudio.app")].compactMap{$0?.appendingPathComponent("Contents/Resources/profiles")}
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try Catalog(location) }
      let source=paths.lazy.compactMap{ path in
        (try? Factory(path)).map{(path,$0)}
      }.first
      let defaults=source?.1
      let actual=source?.0.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() ?? app
      let version=actual.flatMap{Bundle(url:$0)?.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String}
      DispatchQueue.main.async {
        busy = false
        studioPath=actual?.path ?? ""
        studioVersion=version ?? "(version unavailable)"
        switch result {
        case .success(let c):
          factory=defaults;catalog = c
          selected = selected.intersection(c.models)
          let key = "filamentOrder.v1." + c.root.path
          var order = FilamentOrder(counts: UserDefaults.standard.dictionary(forKey:key) as? [String:Int] ?? [:])
          if let plan {
            do {
              try plan.verifySaved(in:c)
              if countUsage {
                order.record(plan.effects.filter { $0.direct }.map { $0.profile.material })
                UserDefaults.standard.set(order.counts,forKey:key)
              }
              receipt="Verified \(plan.slotChanges.count) virtual plate changes and \(plan.effects.count) temperature changes in \(plan.edits.count) files.\n\n\(c.root.path)\n\nReopen Bambu Studio and select the original plate name. Check the sliced temperatures before printing. To undo, open Backups."
            } catch {
              failure="Could not confirm saved temperatures. " + error.localizedDescription
            }
          }
          filamentOrder = order
          rebuild();message = failure.isEmpty ? note : ""
        case .failure(let e):
          catalog = nil
          failure = e.localizedDescription
        }
      }
    }
  }
  func save(plan: Plan? = nil, restore: Snapshot? = nil, defaults:Factory? = nil) {
    guard let c = catalog else { return }
    busy = true
    let vault = self.vault
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let check = { DispatchQueue.main.sync { studioClosed() } }
        if let defaults {
          let fresh=try Factory(defaults.catalog.root)
          guard fresh.catalog.files == defaults.catalog.files else {
            throw Problem("Studio defaults changed. Reload the catalog and review again.")
          }
        }
        if let plan {
          try vault.apply(plan,to:c,purpose:defaults == nil ? nil : "Before restoring Bambu defaults",idle:check)
        }
        if let restore { try vault.undo(restore, in: c, idle: check) }
        DispatchQueue.main.async {
          reload(
            plan != nil
              ? "Verified \(plan!.edits.count) files. Reopen Bambu Studio."
              : "Restore verified. Reopen Bambu Studio.",verifying:plan,countUsage:defaults == nil && restore == nil)
        }
      } catch {
        DispatchQueue.main.async {
          busy = false
          failure = error.localizedDescription
        }
      }
    }
  }
  func backUpNow() {
    guard let c=catalog else{return}
    busy=true
    let store=vault
    DispatchQueue.global(qos:.userInitiated).async {
      do {
        let count=try store.backup(c)
        DispatchQueue.main.async {
          busy=false
          backupNotice="Saved "+String(count)+" installed files. Your draft is unchanged. Open Backups to restore this snapshot."
        }
      } catch {DispatchQueue.main.async {busy=false; failure=error.localizedDescription}}
    }
  }
  func showHistory() {
    guard let c = catalog else { return }
    do {
      history = BackupList(records:try vault.snapshots(for:c.root))
    } catch { failure = error.localizedDescription }
  }
  func sidebarPath(_ title:String,_ path:String,reveal:Bool = false) -> some View {
    let action = reveal ? "Show Bambu Studio in Finder" : "Open system profiles in Finder"
    return Button {
      let url=URL(fileURLWithPath:path)
      var directory:ObjCBool=false
      guard FileManager.default.fileExists(atPath:path,isDirectory:&directory),directory.boolValue else {
        failure="Location unavailable: "+path
        return
      }
      if reveal {
        NSWorkspace.shared.activateFileViewerSelecting([url])
      } else if !NSWorkspace.shared.open(url) {
        failure="Could not open "+path+" in Finder."
      }
    } label: {
      VStack(alignment:.leading,spacing:2) {
        Label(title,systemImage:"folder").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
        Text(verbatim:path).font(.callout).foregroundStyle(.primary)
          .lineLimit(1).truncationMode(.middle)
      }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
    }.buttonStyle(.plain).padding(.top,3).accessibilityLabel(action).help(action+" — "+path)
      .contextMenu {
        Button("Copy Path") {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(path,forType:.string)
        }
      }
  }

  var sidebar: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        Image(systemName: "square.3.layers.3d").font(.title2).foregroundStyle(.white)
          .frame(width: 36, height: 36).background(actionColor, in: RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading) {
          Text("PlateTemps").font(.headline)
          Text("v0.8.4 · Preview").font(.caption).foregroundStyle(.secondary)
        }
      }.padding(.horizontal, 10).padding(.top, 18).padding(.bottom, 8)
      HStack {
        Text("Printers").font(.headline).foregroundStyle(.secondary)
        Spacer()
        if !selected.isEmpty { Button("Clear") { selected = [] }.disabled(editing).buttonStyle(.plain).foregroundStyle(.secondary).font(.callout) }
      }.padding(.horizontal, 10)
      Text(factory == nil ? "Slot counts unavailable" : "Virtual plates · enabled / total")
        .font(.caption).foregroundStyle(.secondary).padding(.horizontal,10)
      ScrollView {
        VStack(spacing: 2) {
          ForEach(catalog?.models ?? [], id: \.self) { m in
            let picked = selected.contains(m)
            Button {
              if !temperatures { selected = [m] }
              else if picked { selected.remove(m) } else { selected.insert(m) }
            } label: {
              HStack {
                Image(systemName: temperatures ? (picked ? "checkmark.square.fill" : "square") : (picked ? "largecircle.fill.circle" : "circle"))
                  .foregroundStyle(picked ? mint : Color.secondary)
                Text(short(m)).fontWeight(picked ? .semibold : .regular)
                Spacer()
                if let c = catalog, let f = factory {
                  SlotBadge(slots:picked ? (stagedSlots ?? c.slots(m,factory:f)) : c.slots(m,factory:f))
                }
              }.padding(.horizontal, 10).frame(height: 30)
                .background(
                  picked ? mint.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 6)
                )
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
          }
        }
      }.disabled(editing)
      Divider()
      VStack(alignment:.leading,spacing:5) {
        HStack {
          Text("Bambu Studio").font(.headline)
          Spacer()
          Button { profileInfo.toggle() } label: { Image(systemName:"info.circle") }
            .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Profile versions")
            .popover(isPresented:$profileInfo) {
              VStack(alignment:.leading,spacing:10) {
                Text("Profile catalogs").font(.headline)
                Text("Installed   " + (catalog?.version ?? "Unavailable"))
                Text("Bambu defaults   " + (factory?.catalog.version ?? "Unavailable"))
                Text(root.path).textSelection(.enabled).foregroundStyle(.secondary)
              }.padding(16).frame(width:300)
            }
        }
        Text(studioPath.isEmpty ? "App unavailable" : studioVersion)
          .font(.callout.monospacedDigit()).textSelection(.enabled)
        if !studioPath.isEmpty {sidebarPath("App path",studioPath,reveal:true)}
        sidebarPath("System profiles",root.path)
      }.frame(maxWidth:.infinity,alignment:.leading)
      if editing {
        Label(detail.isEmpty ? "Finish edits to switch printers." : "Close preset details to switch printers.", systemImage:"lock")
          .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
      }
    }.padding(.horizontal, 12).padding(.bottom, 16)
  }

  func returnNotice(_ text:String,toTemps:Bool) -> some View {
    HStack {
      Text(text)
      Spacer()
      Button(toTemps ? "Return to temperatures" : "Return to virtual plates") { temperatures = toTemps }
    }.padding(12).background(Color.orange.opacity(0.12))
  }

  @ViewBuilder func platePage(_ c:Catalog) -> some View {
    if !detail.isEmpty { returnNotice("Choose Keep edits or Cancel in the preset table first.",toTemps:true) }
    if let f = factory, let model = selected.first, selected.count == 1 {
      let original = c.slots(model,factory:f)
      VirtualPlates(model:model, original:original,
        slots:Binding(get:{ stagedSlots ?? original },set:{ updated in
          let previous = stagedSlots ?? original
          if let changed = updated.first(where: { !previous.contains($0) && ($0.enabled || c.supports(model,$0.plate)) }) {
            plate = changed.plate
          }
          stagedSlots = updated == original ? nil : updated
          message = ""
        }),
        next:{ chosen in
          if let chosen { plate = chosen }
          temperatures = true
        }).id(model).disabled(!detail.isEmpty)
    } else {
      Spacer()
      VStack(spacing:14) {
        Image(systemName:"square.3.layers.3d").font(.system(size:46)).foregroundStyle(mint)
        Text(factory == nil ? "Bambu defaults unavailable" : "Select one printer on the left").font(.title2.bold())
        Text(factory == nil ? "Locate Bambu Studio to identify its hidden plates." : "Each count shows enabled plates out of all hidden slots. Choose a model to see its plates.")
          .foregroundStyle(.secondary)
        Button("Edit an existing plate →") { temperatures = true }.controlSize(.large)
      }.frame(maxWidth:.infinity)
      Spacer()
    }
  }

  func rebuild() {
    expandedSubtypes.removeAll()
    marked=Set(drafts.keys.filter{$0.plate==plate && !excluded.contains($0)}.map(\.name))
    first=""; rest=""; search=""; message=""
    guard let c=catalog else {rows=[];return}
    rows=c.previewing(stagedSlots,for:selected).eligible(selected,plate).compactMap { profile in
      guard let current=profile.temperatures(plate) else {return nil}
      return Line(profile:profile,plate:plate,current:current,stock:factory?.value(profile,plate))
    }.sorted { lhs, rhs in
      if lhs.profile.material == rhs.profile.material { return lhs.id < rhs.id }
      return filamentOrder.precedes(lhs.profile.material,rhs.profile.material)
    }
  }

  func editRows(_ targets:[Line], value:(Line)->Input?) {
    var copy=drafts
    var selection=marked
    var returned=returnedToCurrent
    var ignored=excluded
    for row in targets {
      guard let input=value(row) else {continue}
      if input.value == row.current || (!row.current.valid && input.a.isEmpty && input.b.isEmpty) {
        guard copy.removeValue(forKey:row.key) != nil else {continue}
        selection.remove(row.id)
        if !detail.isEmpty {returned.insert(row.id)}
      } else {
        copy[row.key]=input
        selection.insert(row.id)
        returned.remove(row.id)
        if detail.isEmpty {ignored.remove(row.key)}
      }
    }
    drafts=copy
    marked=selection
    returnedToCurrent=returned
    excluded=ignored
    message=""
  }

  func update(_ row:Line,_ value:Input) {
    editRows([row]){_ in value}
  }

  func setTemperatures(_ targets:[Line], value:(Line)->Pair?) {
    editRows(targets){row in value(row).map{Input($0)}}
  }

  func discardEdits() {
    marked.subtract(drafts.keys.filter{$0.plate==plate}.map(\.name))
    drafts=[:]
    message=""
  }

  func resetButtons(_ targets:[Line],_ name:String) -> some View {
    HStack(spacing:6) {
      Button("Use Current") {setTemperatures(targets){$0.current}}
        .disabled(!targets.contains{drafts[$0.key] != nil})
        .accessibilityLabel("Use Current for "+name)
        .help("Discard pending edits for both layers and keep each installed temperature.")
      Divider().frame(height:13)
      Button("Use Default") {setTemperatures(targets){$0.stock}}
        .disabled(!targets.contains{$0.stock != nil})
        .accessibilityLabel("Use Default for "+name)
        .help("Stage each preset’s Bambu temperatures for both layers. Skip unavailable defaults.")
    }.buttonStyle(.plain).font(.callout.weight(.medium)).fixedSize().frame(width:192)
  }

  func stage(_ c:Catalog) {
    guard detail.isEmpty else {return}
    var choices=[Cell:Pair]()
    for (key,draft) in drafts {
      guard let temp=draft.value else {failure="Fix the temperature for "+key.name;return}
      choices[key]=temp
    }
    do {
      var batch=[Plate:[String:Pair]]()
      for (key,pair) in choices {batch[key.plate,default:[:]][key.name]=pair}
      let preview = c.previewing(stagedSlots,for:selected)
      for surface in batch.keys where !selected.contains(where:{ preview.supports($0,surface) }) {
        throw Problem("You have temperature edits for " + surface.name + ". Enable that plate again or discard its temperature edits before applying.")
      }
      let plan=try Plan(c,models:selected,batch:batch,slots:stagedSlots,factory:factory)
      if let effect=plan.effects.first(where:{!$0.direct && excluded.contains(Cell(plate:$0.plate,name:$0.profile.id))}) {
        throw Problem("An unchecked preset would inherit a change on "+effect.plate.name+": "+effect.profile.id+". Include it in the preset table or discard the parent edit.")
      }
      pending=plan
    } catch {failure=error.localizedDescription}
  }

  func binding(_ r:Line,_ initial:Bool) -> Binding<String> {
    Binding(get:{
      let input=drafts[r.key] ?? Input(r.current)
      return initial ? input.a : input.b
    },set:{ text in
      var input=drafts[r.key] ?? Input(r.current)
      if initial {input.a=text} else {input.b=text}
      update(r,input)
    })
  }

  func filters(_ c: Catalog, _ types:[String]) -> some View {
    VStack(alignment:.leading,spacing:9) {
      HStack(spacing:12) {
        VStack(alignment:.leading,spacing:7) {
          Text("Build plate").font(.headline)
          Picker("Plate",selection:$plate) {
            ForEach(Plate.choices) { p in
              let n=drafts.keys.filter{$0.plate==p}.count
              Text((catalog ?? c).pickerLabel(p,for:selected,draft:stagedSlots) + (n>0 ? "  (\(n))":"")).tag(p)
            }
          }.labelsHidden().controlSize(.large).frame(maxWidth:460,alignment:.leading)
        }
        Spacer()
        if !types.isEmpty {
          VStack(alignment:.leading,spacing:7) {
            Text("Group by").font(.headline)
            Picker("Group by",selection:$byType) {
              Text("Filament types").tag(true)
              Text("Presets").tag(false)
            }.labelsHidden().controlSize(.large).frame(width:164,alignment:.leading)
              .onChange(of:byType){_ in search=""; if byType {marked.subtract(excluded.filter{$0.plate==plate}.map(\.name))}}
          }
        }
      }
      if let model = selected.first, let installed = catalog,
         let slot = stagedSlots?.first(where:{ $0.plate == plate }),
         slot.enabled != installed.supports(model,plate) {
        Label(slot.enabled ? "Pending enable. You can edit temperatures now. Apply to show this plate in Studio." :
              "Pending disable. You can still edit temperatures. Apply to hide this plate in Studio.",
              systemImage:slot.enabled ? "eye" : "eye.slash")
          .font(.body.weight(.medium)).foregroundStyle(warning)
      }
      let skipped=selected.filter{!c.supports($0,plate)}
      if !skipped.isEmpty && skipped.count < selected.count {
        Label("Disabled on "+skipped.sorted().map(short).joined(separator:", ")+". These printers are skipped.",systemImage:"eye.slash").foregroundStyle(warning)
      }
      if factory == nil {
        Text("Bambu Studio app not found or unreadable. Defaults and reset are unavailable.").font(.callout).foregroundStyle(warning)
      }
    }
  }

  var scope:[Line] {detail.isEmpty ? rows : detail}

  func openPresets(_ title:String,_ group:[Line]) {
    returnedToCurrent=[]
    before=drafts
    previousMarks=marked
    previousSearch=search
    detailTitle=title
    detail=group
    marked=Set(group.filter{!excluded.contains($0.key)}.map(\.id))
    first="";rest="";search="";message=""
  }

  func finishDetail(_ commit:Bool) {
    var restored=previousMarks
    if commit {
      var ignored=excluded
      var copy=drafts
      for r in detail {
        if returnedToCurrent.contains(r.id) {
          ignored.remove(r.key)
          restored.remove(r.id)
        } else if marked.contains(r.id) {
          ignored.remove(r.key)
          if copy[r.key] != nil {restored.insert(r.id)}
        }
        else {
          ignored.insert(r.key)
          restored.remove(r.id)
          copy[r.key]=before[r.key]
        }
      }
      drafts=copy
      excluded=ignored
    } else {drafts=before}
    marked=restored
    search=previousSearch
    first="";rest="";detail=[];before=[:];returnedToCurrent=[]
  }

  var detailPanel:some View {
    let shown=detail.filter{search.isEmpty || $0.keywords.localizedCaseInsensitiveContains(search)}
    let invalid=detail.contains{marked.contains($0.id) && drafts[$0.key] != nil && drafts[$0.key]?.value == nil}
    return VStack(alignment:.leading,spacing:12) {
      HStack {
        Button("Cancel"){finishDetail(false)}.keyboardShortcut(.cancelAction)
        Text(detailTitle).font(.title2.bold()).lineLimit(1)
        Spacer()
        TextField("Name or nozzle",text:$search).frame(width:205).textFieldStyle(.roundedBorder)
        Button("Keep edits"){finishDetail(true)}.buttonStyle(.borderedProminent).tint(actionColor).disabled(invalid)
      }
      Text((catalog?.pickerLabel(plate,for:selected,draft:stagedSlots) ?? plate.name)+"  ·  \(detail.count) presets  ·  Initial / other layers in °C").foregroundStyle(.secondary)
      if !message.isEmpty {Text(message).font(.caption)}
      Divider()
      selectionBar(shown)
      if showBulk { bulkBar() }
      grid(shown,grouped:false)
      legend
      Text(invalid ? "Enter whole temperatures from 1–120 °C." : "Keep edits returns checked changes to your draft. Unchecked presets keep their earlier values. Cancel undoes this visit.")
        .font(.callout).foregroundStyle(invalid ? Color.red : Color.secondary)
    }.padding(.horizontal,26).padding(.vertical,20)
  }

  var legend:some View {
    HStack(spacing:18) {
      Label("Current differs from default",systemImage:"diamond.fill").foregroundStyle(warning)
      TemperatureBadge(text:"New matches default",mark:.standard)
      TemperatureBadge(text:"New differs from current and default",mark:.custom)
    }.font(.callout)
  }

  func temperatureField(_ group:[Line],_ first:Bool,_ text:Binding<String>,_ title:String,_ grouped:Bool) -> some View {
    let states=Set(group.map { r -> TemperatureMark in
      let input=drafts[r.key] ?? Input(r.current)
      return .proposed(Int(first ? input.a : input.b),current:first ? r.current.first : r.current.rest,
                       stock:first ? r.stock?.first : r.stock?.rest)
    })
    let marks=TemperatureMark.allCases.filter{states.contains($0)}
    let note=marks.map{$0.rawValue}.joined(separator:" • ")
    let color=marks.count == 1 ? marks[0].color : Color.clear
    let placeholder=group.isEmpty ? "—" : grouped && group.count>1 ? "Mixed" : ""
    return TextField(placeholder,text:text)
      .textFieldStyle(.plain).multilineTextAlignment(.center)
      .frame(width:grouped ? 68:57,height:24)
      .background {
        HStack(spacing:0) {
          ForEach(marks,id:\.self){mark in mark.color.opacity(0.22)}
        }.background(Color(nsColor:.textBackgroundColor)).allowsHitTesting(false)
      }
      .clipShape(RoundedRectangle(cornerRadius:5))
      .overlay(RoundedRectangle(cornerRadius:5).stroke(marks.count==1 && color != .clear ? color.opacity(0.8) : Color.secondary.opacity(0.35)).allowsHitTesting(false))
      .accessibilityLabel(title+(first ? " initial":" other")).help(note)
  }

  func currentDisplay(_ group:[Line])->some View {
    let changed=group.contains{$0.changed}
    let uniform=Set(group.map{$0.current.numbers}).count == 1
    let firstDiff=group.contains{$0.stock != nil && $0.current.first != $0.stock?.first}
    let restDiff=group.contains{$0.stock != nil && $0.current.rest != $0.stock?.rest}
    return HStack(spacing:2) {
      if changed {
        Image(systemName:"diamond.fill").font(.caption2).foregroundStyle(warning)
          .accessibilityLabel("Non-default temperature").help("Installed temperature differs from Bambu default")
      }
      if uniform, let r=group.first {
        TemperatureBadge(text:r.current.valid ? String(r.current.first) : "–",mark:firstDiff ? .installed:.neutral)
        Text("/").foregroundStyle(.secondary)
        TemperatureBadge(text:r.current.valid ? String(r.current.rest) : "–",mark:restDiff ? .installed:.neutral)
      } else {
        summary(group.map{$0.current}).padding(3)
          .background(changed ? Color.orange.opacity(0.24):Color.clear,in:RoundedRectangle(cornerRadius:4))
      }
    }.frame(width:98)
  }

  func canMark(_ row:Line)->Bool {
    !detail.isEmpty || !byType || !excluded.contains(row.key)
  }

  var selectableIDs:Set<String> { Set(scope.filter{canMark($0)}.map(\.id)) }

  var selectAllHeader:some View {
    let ids=selectableIDs
    let count=marked.intersection(ids).count
    let full=count>0 && count==ids.count
    let action=full ? "Deselect all presets" : "Select all presets"
    let icon=full ? "checkmark.square.fill" : count>0 ? "minus.square.fill" : "square"
    return Button {
      returnedToCurrent.subtract(ids)
      if full {marked.subtract(ids)} else {marked.formUnion(ids)}
    } label:{
      Image(systemName:icon).font(.title3).foregroundStyle(count>0 ? mint : Color.secondary)
        .frame(width:20,height:28).contentShape(Rectangle())
    }.buttonStyle(.plain).disabled(ids.isEmpty)
      .accessibilityLabel(action).accessibilityValue("\(count) of \(ids.count) selected")
      .help(action+" in this table, including hidden rows. Pending edits are preserved.")
  }

  func selectionBar(_ shown:[Line]) -> some View {
    let visible=Set(shown.filter{canMark($0)}.map(\.id))
    let all=selectableIDs
    let hidden=marked.subtracting(visible).count
    return HStack(spacing:16) {
      Menu {
        Button("Select all presets (\(all.count))"){returnedToCurrent=[];marked=all}.disabled(all.isEmpty)
        Button("Select shown (\(visible.count))"){returnedToCurrent.subtract(visible);marked.formUnion(visible)}.disabled(visible.isEmpty)
        Button("Clear selection"){returnedToCurrent=[];marked=[]}.disabled(marked.isEmpty)
      } label: {
        Label(marked.isEmpty ? "Select" : "\(marked.count) selected",systemImage:"checklist")
      }.menuStyle(.borderlessButton).fixedSize().help("Select presets across this table")
      if hidden > 0 {Text("\(hidden) hidden").foregroundStyle(warning)}
      Divider().frame(height:15)
      Button { showBulk.toggle() } label: {
        Label("Bulk edit",systemImage:showBulk ? "chevron.down" : "chevron.right")
          .foregroundStyle(showBulk ? mint : Color.primary)
      }.buttonStyle(.plain).help("Fill or reset selected presets")
      Spacer()
      if detail.isEmpty {
        HStack(spacing:6) {
          Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
          TextField(byType ? "Find a type" : "Type, name or nozzle",text:$search).textFieldStyle(.plain)
          if !search.isEmpty {
            Button { search="" } label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("Clear search")
          }
        }.padding(.horizontal,9).frame(width:206,height:27)
          .background(Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:7))
      }
    }.frame(minHeight:28)
  }

  func bulkBar() -> some View {
    let pair=Pair(Int(first) ?? 0,Int(linked ? first:rest) ?? 0)
    let targets=scope.filter{marked.contains($0.id) && canMark($0)}
    return HStack(spacing:9){
      Text("Layers").font(.headline)
      TextField("Initial",text:$first).frame(width:64).accessibilityLabel("Bulk initial")
      Button {linked.toggle(); if !linked {rest=first}} label:{
        Image(systemName:linked ? "link":"arrow.left.and.right").frame(width:19)
      }.help(linked ? "Unlink layer temperatures":"Set both layers to the initial temperature")
      TextField("Other",text:linked ? $first:$rest).frame(width:64).disabled(linked).accessibilityLabel("Bulk other")
      Text("°C").foregroundStyle(.secondary)
      Button("Fill selected"){setTemperatures(targets){_ in pair}}.disabled(!pair.valid || targets.isEmpty)
        .help("Stage these values for every selected row, including hidden rows.")
      Spacer()
      Text("Reset selected").foregroundStyle(.secondary)
      resetButtons(targets,"selected presets")
    }.textFieldStyle(.roundedBorder).padding(12).background(mint.opacity(0.09),in:RoundedRectangle(cornerRadius:10))
  }

  func presetTitle(_ row:Line) -> String {
    let parts=row.id.components(separatedBy:" @")
    guard parts.count>1 else {return row.id}
    return parts.dropFirst().joined(separator:" @").replacingOccurrences(of:"BBL ",with:"")
  }

  func tableRow(_ r:Line, leaf:Bool = false) -> some View {
    let omitted=leaf && excluded.contains(r.key)
    let locked=omitted || (!detail.isEmpty && !marked.contains(r.id) && !returnedToCurrent.contains(r.id))
    let picked=marked.contains(r.id)
    let draft=drafts[r.key]
    let background:Color
    if let draft {background = draft.value == nil ? Color.red.opacity(0.13) : mint.opacity(0.13)}
    else if picked {background = mint.opacity(0.065)}
    else {background = leaf ? Color.primary.opacity(0.035) : Color.clear}
    let check=Binding<Bool>(get:{picked},set:{ value in
      returnedToCurrent.remove(r.id)
      if value {marked.insert(r.id)} else {marked.remove(r.id)}
    })
    return HStack(spacing:8) {
      Toggle("",isOn:check)
        .labelsHidden().toggleStyle(.checkbox).frame(width:20).accessibilityLabel(r.id).disabled(omitted)
      presetName(r,leaf:leaf,omitted:omitted)
      Text(r.stock?.numbers ?? "—").foregroundStyle(.secondary).frame(width:102)
      currentDisplay([r])
      temperatureField([r],true,binding(r,true),r.id,leaf).disabled(locked)
      temperatureField([r],false,binding(r,false),r.id,leaf).disabled(locked)
      resetButtons([r],r.id).disabled(locked)
    }.monospacedDigit().multilineTextAlignment(.center).textFieldStyle(.roundedBorder)
    .padding(.horizontal,10).frame(height:46)
    .background(background)
  }

  @ViewBuilder func presetName(_ r:Line,leaf:Bool,omitted:Bool) -> some View {
      let shared=r.profile.models.subtracting(selected).count
      let printers=r.profile.models.intersection(selected).sorted().map(short).joined(separator:", ")
      let suffix=shared>0 ? "  ·  +\(shared) shared":""
      let description=printers+"  ·  "+r.profile.nozzles+suffix
      if leaf {
        Image(systemName:"arrow.turn.down.right").foregroundStyle(.secondary)
          .frame(width:62,alignment:.trailing)
      }
      VStack(alignment:.leading,spacing:2) {
        Text(leaf ? presetTitle(r) : r.profile.title).fontWeight(.medium).lineLimit(1)
        Text(description)
          .font(.caption).foregroundStyle(shared>0 ? Color.orange:Color.secondary).lineLimit(1)
      }.frame(maxWidth:.infinity,alignment:.leading).help(r.id+"\n"+r.profile.machines.joined(separator:"\n"))
      if !leaf {Text(r.profile.material).font(.callout).frame(width:65)}
      if omitted {
        Button("Include"){excluded.remove(r.key)}.controlSize(.small)
          .help("Include this preset in type edits again")
      }
  }

  func typeBinding(_ group:[Line],_ initial:Bool) -> Binding<String> {
    Binding(get:{
      let values = group.map { row -> String in
        let input = drafts[row.key] ?? Input(row.current)
        return initial ? input.a : input.b
      }
      return Set(values).count == 1 ? values[0] : ""
    },set:{ text in
      editRows(group) {row in
        var input=drafts[row.key] ?? Input(row.current)
        if initial {input.a=text} else {input.b=text}
        return input
      }
    })
  }

  func summary(_ pairs:[Pair?]) -> some View {
    let values=Set(pairs.map{$0?.numbers ?? "—"}).sorted()
    let label=values.count == 1 ? values[0] : "Mixed"
    return Text(label).help(values.joined(separator:"\n"))
  }

  @ViewBuilder func typeBranch(_ name:String,_ group:[Line]) -> some View {
    let mixed=Set(group.map{$0.stock?.numbers ?? "—"}).count>1
    typeRow(name,group,mixed,false)
    Divider()
    if mixed && !folded.contains(name) {
      let children=Dictionary(grouping:group,by:{$0.subtype})
      ForEach(children.keys.sorted(),id:\.self) { key in
        if let child=children[key], let row=child.first {
          let branch=name+"|"+key
          typeRow(row.profile.title,child,false,true,branch:branch)
          Divider()
          if expandedSubtypes.contains(branch) {
            ForEach(child) { preset in
              tableRow(preset,leaf:true)
              Divider()
            }
          }
        }
      }
    }
  }

  func typeRow(_ type:String,_ group:[Line],_ mixed:Bool,_ child:Bool,branch:String = "") -> some View {
    let expanded=child && expandedSubtypes.contains(branch)
    let verb=child ? (expanded ? "Collapse " : "Expand ") : "Open "
    let included=group.filter{!excluded.contains($0.key)}
    let label=included.count==group.count ? (group.count == 1 ? "1 preset" : "\(group.count) presets") : "\(included.count) of \(group.count) included"
    let ids=Set(included.map(\.id))
    let count=ids.intersection(marked).count
    let edits=group.compactMap{drafts[$0.key]}
    let invalid=edits.contains{$0.value == nil}
    let full=count > 0 && count == ids.count
    return HStack(spacing:8) {
      Button {
        if full {marked.subtract(ids)} else {marked.formUnion(ids)}
      } label:{
        Image(systemName:full ? "checkmark.square.fill" : count>0 ? "minus.square.fill":"square")
          .foregroundStyle(count>0 ? mint : Color.secondary).font(.title3)
      }.buttonStyle(.plain).disabled(ids.isEmpty).frame(width:20).accessibilityLabel((full ? "Deselect ":"Select ")+type)
      HStack(spacing:5) {
        if child {
          Image(systemName:"arrow.turn.down.right").foregroundStyle(.secondary).frame(width:36)
        } else if mixed {
          Button {
            if folded.contains(type) {folded.remove(type)} else {folded.insert(type)}
          } label:{Image(systemName:folded.contains(type) ? "chevron.right":"chevron.down").frame(width:17)}
            .buttonStyle(.plain).accessibilityLabel((folded.contains(type) ? "Expand ":"Collapse ")+type)
        } else {Color.clear.frame(width:17,height:1)}
        Button {
          if !child {openPresets(type,group)}
          else if expanded {expandedSubtypes.remove(branch)}
          else {expandedSubtypes.insert(branch)}
        } label:{
          VStack(alignment:.leading,spacing:2){
            HStack(spacing:5) {
              Text(type).fontWeight(child ? .regular:.semibold).lineLimit(1)
              Image(systemName:expanded ? "chevron.down" : "chevron.right").font(.caption2).foregroundStyle(.secondary)
            }
            Text(label + (edits.isEmpty ? "" : "  ·  \(edits.count) edited")).font(.caption).foregroundStyle(.secondary)
          }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(verb+type+" presets").help(verb+type+" presets")
      }.frame(maxWidth:.infinity,alignment:.leading)
      summary(group.map{$0.stock}).foregroundStyle(.secondary).frame(width:102)
      currentDisplay(group)
      temperatureField(included,true,typeBinding(included,true),type,true).disabled(included.isEmpty)
      temperatureField(included,false,typeBinding(included,false),type,true).disabled(included.isEmpty)
      resetButtons(included,type)
    }.monospacedDigit().multilineTextAlignment(.center).textFieldStyle(.roundedBorder)
      .padding(.horizontal,10).frame(height:56)
      .background(invalid ? Color.red.opacity(0.13) : !edits.isEmpty ? mint.opacity(0.13) : count>0 ? mint.opacity(0.065) : Color.clear)
  }

  func grid(_ shown:[Line],grouped:Bool) -> some View {
    VStack(spacing:0) {
      HStack(spacing:8) {
        selectAllHeader
        Text(grouped ? "Filament type" : "Filament preset").frame(maxWidth:.infinity,alignment:.leading)
          .help("PLA, PETG and TPU first, then most frequently saved types. Ties are alphabetical. BVOH is always last.")
        if !grouped {Text("Type").frame(width:65)}
        Text("Bambu default").frame(width:102)
        Text("Current").frame(width:98)
        Text("Initial °C").help("New initial layer temperature").frame(width:grouped ? 68:57)
        Text("Other °C").help("New other layers temperature").frame(width:grouped ? 68:57)
        Text("Reset both layers").frame(width:192)
      }.font(.callout.weight(.semibold)).padding(.horizontal,10).frame(height:39).background(Color.primary.opacity(0.045))
      Divider()
      if shown.isEmpty {
        Spacer()
        Label("No matches for “" + search + "”",systemImage:"magnifyingglass").lineLimit(1)
        Button("Clear search") { search = "" }
        Spacer()
      } else {
        ScrollView {
          if grouped {
            let groups=Dictionary(grouping:shown,by:{$0.profile.material})
            LazyVStack(spacing:0) {
              ForEach(groups.keys.sorted(by:filamentOrder.precedes),id:\.self) { type in
                if let group=groups[type] {typeBranch(type,group)}
              }
            }
          } else {
            LazyVStack(spacing:0) {ForEach(shown) { r in tableRow(r); Divider() }}
          }
        }.id(plate)
      }
    }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(nsColor:.controlBackgroundColor))
      .clipShape(RoundedRectangle(cornerRadius:9)).overlay(RoundedRectangle(cornerRadius:9).stroke(Color.secondary.opacity(0.2)))
  }
  func panel(_ c:Catalog) -> some View {
    let types=Set(rows.map{$0.profile.material}).sorted(by:filamentOrder.precedes)
    let shown=rows.filter{search.isEmpty || (byType ? $0.profile.material : $0.keywords).localizedCaseInsensitiveContains(search)}
    return VStack(spacing:12) {
      if !selected.isEmpty { filters(c,types); Divider().padding(.top,6) }
      if rows.isEmpty {
        Spacer()
        if selected.isEmpty {
          Image(systemName:"arrow.left.circle").font(.system(size:38)).foregroundStyle(mint)
          Text("Select one or more printers on the left").font(.title2.bold())
          Text("Then choose a plate above to see its filament temperatures.")
        } else if c.visibility(plate,for:selected,draft:nil) == .disabled {
          Image(systemName:"eye.slash").font(.system(size:38)).foregroundStyle(mint)
          Text("This plate is disabled").font(.title2.bold())
          Text("No presets are available. Enable this plate in Virtual plates first.")
          if selected.count > 1 {
            Text(editing ? "Finish your current edits, then select one printer at a time." : "Select one printer at a time to enable this plate.")
              .foregroundStyle(.secondary)
          }
          if selected.count == 1 || !editing {
            Button("Open Virtual plates") { temperatures = false }.controlSize(.large)
              .buttonStyle(.borderedProminent).tint(actionColor)
          }
        } else {
          Image(systemName:"square.stack.3d.up").font(.system(size:38)).foregroundStyle(mint)
          Text("No eligible presets for this plate").font(.title2.bold())
          Text("Try another plate or printer to see available filament presets.")
        }
        Spacer()
      } else {
        selectionBar(shown)
        if showBulk { bulkBar() }
        grid(shown,grouped:byType)
        legend
      }
    }.padding(.horizontal,26).padding(.top,22).padding(.bottom,16)
  }

  func draftBar(_ c:Catalog) -> some View {
    let invalid = drafts.values.filter { $0.value == nil }.count
    let plateCount = changedSlots(c)
    let elsewhere = drafts.keys.filter { $0.plate != plate }.count
    return HStack(spacing:12) {
      VStack(alignment:.leading,spacing:4) {
        if editing {
          Text("Unsaved   ·   Plates changed  \(plateCount)   ·   Temperature edits  \(drafts.count)" + (temperatures && elsewhere > 0 ? " · \(elsewhere) on other plates" : "")).fontWeight(.semibold)
          if invalid > 0 { Text("Fix \(invalid) invalid entries in Temperature settings. Use 1–120 °C.").foregroundStyle(.red) }
          else { Text(studioRunning ? "Studio is open. You can review now. Quit Studio to apply." : "Review both tabs together. Nothing is saved until you apply.").font(.callout) }
        } else if !message.isEmpty { Text(message).fontWeight(.medium) }
        else { Label("No pending changes",systemImage:"checkmark.circle").foregroundStyle(.secondary) }
      }
      Spacer()
      if !drafts.isEmpty {
        Button("Discard temperatures…") { confirmDiscard = true }
          .alert("Discard temperature edits across all plates?",isPresented:$confirmDiscard) {
            Button("Cancel",role:.cancel) {}
            Button("Discard temperatures",role:.destructive) { discardEdits() }
          } message: { Text("This clears all unsaved temperatures. Virtual plate edits and saved profiles stay unchanged.") }
      }
      Button("Review changes…") { stage(c) }.keyboardShortcut("s",modifiers:.command)
        .buttonStyle(.borderedProminent).tint(actionColor).controlSize(.large).disabled(!editing || invalid > 0)
    }.padding(.horizontal,26).padding(.vertical,14).frame(maxWidth:1160).frame(maxWidth:.infinity).background(.regularMaterial)
  }

  func changedSlots(_ c:Catalog) -> Int {
    guard let slots = stagedSlots, let f = factory, let model = selected.first else { return 0 }
    let original = c.slots(model,factory:f)
    return slots.filter { !original.contains($0) }.count
  }

  func historyView(_ backups:[(URL,Snapshot)]) -> some View {
    let locked = editing
    return VStack(alignment: .leading, spacing: 14) {
      Text("Backup history").font(.title2.bold())
      Text(
        "Restore replaces the files in a snapshot. PlateTemps backs up their current versions first."
      ).foregroundStyle(.secondary)
      if studioRunning {
        Label("Quit Bambu Studio with ⌘Q to restore a snapshot.",systemImage:"exclamationmark.triangle.fill").foregroundStyle(warning)
      }
      if locked {
        Label(detail.isEmpty ? "Apply or discard pending edits to enable Restore." : "Close preset details and resolve any pending edits to enable Restore.",systemImage:"info.circle")
          .font(.callout).foregroundStyle(warning)
      }
      if let c=catalog, let source=factory {
        DefaultsControl(catalog:c,factory:source,locked:locked) { plan in
          history=nil
          save(plan:plan,defaults:source)
        }
      } else {
        Text("Bambu Studio defaults unavailable. Reload after locating the app.").foregroundStyle(.secondary)
      }
      Divider()
      if backups.isEmpty {
        Spacer()
        Text("No snapshots yet. Apply a change or choose Back up now to create one.")
        Spacer()
      } else {
        List(backups, id: \.0) { url, snap in
          HStack {
            VStack(alignment: .leading) {
              Text(snap.purpose).fontWeight(.medium)
              Text("\(snap.date.formatted()) • \(snap.originals.count) files").foregroundStyle(
                .secondary)
            }
            Spacer()
            Button("Restore…") {
              let alert = NSAlert()
              alert.messageText = snap.manual ? "Restore the manual backup?" : "Restore \(snap.originals.count) files?"
              alert.informativeText =
                snap.manual ? "Replace temperatures and any included virtual plate settings across printers with the values from \(snap.date.formatted()). A recovery backup will be made." : "Return the affected profiles to their state before \(snap.date.formatted())."
              alert.addButton(withTitle: "Restore")
              alert.addButton(withTitle: "Cancel")
              if alert.runModal() == .alertFirstButtonReturn {
                history = nil
                save(restore: snap)
              }
            }.disabled(locked || studioRunning)
          }.padding(.vertical, 4)
        }
      }
      HStack {
        Button("Show in Finder") { NSWorkspace.shared.open(vault.directory) }.disabled(
          backups.isEmpty)
        Spacer()
        Button("Done") { history = nil }.keyboardShortcut(.cancelAction)
      }
    }.padding(22).frame(width: 625, height: 505)
  }
}
private struct DefaultsControl:View {
  let catalog:Catalog
  let factory:Factory
  let locked:Bool
  let apply:(Plan)->Void
  @State private var preview:DefaultRestore?
  @State private var notice=""
  var body:some View {
    VStack(alignment:.leading,spacing:6) {
      HStack {
        Text("Bambu defaults").font(.headline)
        Spacer()
        Button("Restore default temperatures…") {
          do {preview=try DefaultRestore(catalog,factory:factory)}
          catch {notice=error.localizedDescription}
        }.disabled(locked)
      }
      Text("Reset both layer temperatures across all printers and plates, regardless of filters. Skips CF, GF, support, unsupported and unmatched presets. Custom files are skipped. Inherited values may change.")
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }.padding(12).background(mint.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
    .sheet(item:$preview){ item in
      Review(plan:item.plan,factory:factory,cancel:{preview=nil},apply:{
        preview=nil
        apply(item.plan)
      },resetInfo:item)
    }
    .alert("Bambu defaults",isPresented:Binding(get:{!notice.isEmpty},set:{if !$0 {notice=""}})){
      Button("OK"){notice=""}
    } message:{Text(notice)}
  }
}

struct Review: View {
  let plan: Plan
  let factory:Factory?
  let cancel: () -> Void
  let apply: () -> Void
  var resetInfo:DefaultRestore? = nil
  @State private var accepted = false
  @State private var running = !studioClosed()
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let resetInfo {
        Text("Restore Bambu defaults in \(plan.edits.count) files?").font(.title2.bold())
        Text("All printers and plates  ·  Bundled catalog \(resetInfo.version)  ·  \(resetInfo.unmatched) unmatched combinations skipped")
        Text("Only plate temperatures change. Undo from Backups → Before restoring Bambu defaults.").font(.callout)
      } else {
        Text("Review changes in \(plan.edits.count) " + (plan.edits.count == 1 ? "file" : "files")).font(.title2.bold())
        Text(plan.summary + " • " + plan.selected.sorted().map(short).joined(separator: ", "))
          .fontWeight(.medium)
      }
      Text(
        "Initial layer / other layers • \(plan.effects.count) plate/preset changes, including \(plan.effects.filter{!$0.direct}.count) inherited"
      ).foregroundStyle(.secondary)
      if !plan.extra.isEmpty {
        Label(
          "Also affects " + plan.extra.map(short).joined(separator: ", "),
          systemImage: "exclamationmark.triangle.fill"
        ).foregroundStyle(warning)
      }
      List {
        ForEach(plan.slotChanges,id:\.after.id) { change in
          PlateReviewRow(change:change)
        }
        ForEach(plan.effects) { item in
        HStack {
          VStack(alignment: .leading) {
            Text(item.profile.id).lineLimit(1).truncationMode(.middle)
            Text(
              item.plate.name + " • " + (item.direct ? "Direct" : "Inherited") + " • "
                + item.profile.models.sorted().map(short).joined(separator: ", ")
            ).font(.caption).foregroundStyle(.secondary)
          }
          Spacer()
          VStack(alignment:.trailing) {
            let stock=factory?.value(item.profile,item.plate)
            HStack(spacing:5) {
              PairDisplay(value:item.old,stock:stock)
              Text("→")
              PairDisplay(value:item.new,stock:stock,previous:item.old)
              Text("°C")
            }
            Text("Bambu default  "+(factory?.value(item.profile,item.plate)?.label ?? "—")).font(.caption).foregroundStyle(.secondary)
          }
        }.padding(.vertical, 3)
        }
      }
      Text(
        "Check plate and material limits. Projects and Studio sync may override these settings. Studio updates may reset them."
      ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if running {
        Label("Quit Bambu Studio with ⌘Q to apply. This window will update automatically.",systemImage:"exclamationmark.triangle.fill")
          .foregroundStyle(warning).fontWeight(.semibold)
      }
      Toggle("I reviewed all changes and affected printers.", isOn: $accepted)
      Text("One backup covers this entire change. To undo it later, open Backups.").font(.callout)
      HStack {
        Spacer()
        Button(resetInfo == nil ? "Back to editing" : "Cancel", action: cancel).keyboardShortcut(.cancelAction)
        Button(resetInfo == nil ? "Back up and apply" : "Back up and restore defaults", action: apply).buttonStyle(.borderedProminent).tint(actionColor)
          .disabled(!accepted || running)
      }.controlSize(.large)
    }.padding(22).frame(width: 775, height: 585)
      .onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()) { _ in
        running = !studioClosed()
      }
  }
}

private struct SlotBadge: View {
  let slots: [VirtualSlot]
  var body: some View {
    let count = slots.filter(\.enabled).count
    Text("\(count)/\(slots.count)").font(.caption.monospacedDigit().bold())
      .foregroundStyle(count > 0 ? mint : Color.secondary)
      .padding(.horizontal,7).padding(.vertical,2)
      .background((count > 0 ? mint : Color.secondary).opacity(0.12),in:Capsule())
      .help("\(count) enabled · \(slots.count - count) available to enable")
  }
}

private struct QuickStart: View {
  let temperatures: Bool
  let selection: Int
  let details: Bool
  let editing: Bool
  let available: Bool
  @AppStorage("workflowIntroSeen") private var seen = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var point = false

  private var hint: String {
    if details { return "Uncheck exceptions, then choose Keep edits to return to your draft." }
    if selection == 0 { return temperatures ? "Select printers on the left, then choose a plate above the table." : "Select a printer on the left. For a plate already in Studio, open Temperature settings." }
    if !temperatures {
      if selection > 1 { return editing ? "Return to Temperature settings to finish this batch before choosing a different printer." : "Select just one printer to manage its virtual plates." }
      return editing ? "Use Set temps → to edit a plate now, or review your changes below. Both tabs share this draft." : "Turn on a hidden plate and click Set temps →. You can add a name or description at any time."
    }
    if !available { return "Choose an enabled plate to see its available filament presets." }
    return editing ? "Keep editing across plates, or choose Review changes… below. Quit Studio only when ready to apply." : "Edit Initial and Other directly, or select rows and open Bulk edit."
  }

  func step(_ index:Int,_ title:String,_ active:Bool) -> some View {
    HStack(spacing:7) {
      Text(String(index)).font(.body.bold()).foregroundStyle(active ? Color.white : Color.primary)
        .frame(width:23,height:23).background(active ? actionColor : Color.secondary.opacity(0.15),in:Circle())
      Text(title).font(.headline).foregroundStyle(active ? mint : Color.primary)
    }.accessibilityElement(children:.combine)
  }

  var body:some View {
    VStack(alignment:.leading,spacing:8) {
      ViewThatFits(in:.horizontal) {
        HStack(spacing:16) {
          step(1,"Choose a printer",selection == 0)
          Image(systemName:"chevron.right").foregroundStyle(.secondary)
          step(2,"Edit plates or temperatures",selection > 0)
          Image(systemName:"chevron.right").foregroundStyle(.secondary)
          step(3,"Review and apply once",editing && !details)
        }.fixedSize()
        VStack(alignment:.leading,spacing:10) {
          step(1,"Choose a printer",selection == 0)
          step(2,"Edit plates or temperatures",selection > 0)
          step(3,"Review and apply once",editing && !details)
        }
      }
      HStack(spacing:10) {
        Image(systemName:selection == 0 ? "arrow.left" : "lightbulb.fill")
          .foregroundStyle(mint).font(.headline).frame(width:23)
          .offset(x:point && selection == 0 && !reduceMotion ? -8 : 0).accessibilityHidden(true)
        Text(hint).font(.body).fixedSize(horizontal:false,vertical:true)
      }
    }.frame(maxWidth:.infinity,alignment:.leading)
      .padding(.vertical,6)
      .task {
        guard !seen else { return }
        seen = true
        guard !reduceMotion && selection == 0 else { return }
        for _ in 0..<2 {
          guard !Task.isCancelled else { return }
          withAnimation(.easeInOut(duration:0.32)) { point = true }
          try? await Task.sleep(nanoseconds:320_000_000)
          withAnimation(.easeInOut(duration:0.32)) { point = false }
          try? await Task.sleep(nanoseconds:320_000_000)
        }
      }
  }
}

private struct VirtualPlates: View {
  @AppStorage("hideEffectPlateNotice") private var hideEffectNotice = false

  private func showEffectNotice() {
    guard !hideEffectNotice else { return }
    let alert = NSAlert()
    alert.messageText = "3D Effect Plate temperatures"
    alert.informativeText = "Bambu Studio doesn’t show 3D Effect Plate temperatures in Filament settings. Its slicer still correctly applies the bed temperatures you set in PlateTemps for the first layer and all remaining layers.\n\nApply your changes in PlateTemps, then select 3D Effect Plate in Bambu Studio’s Prepare tab before slicing."
    alert.addButton(withTitle:"OK")
    alert.showsSuppressionButton = true
    alert.suppressionButton?.title = "Don’t show this again"
    alert.runModal()
    hideEffectNotice = alert.suppressionButton?.state == .on
  }

  let model: String
  let original: [VirtualSlot]
  @Binding var slots: [VirtualSlot]
  let next: (Plate?) -> Void
  private var enabled: Int { slots.filter(\.enabled).count }
  private func visibility(_ slot:VirtualSlot) -> PlateVisibility {
    let saved = original.first { $0.id == slot.id }?.enabled ?? slot.enabled
    return PlateVisibility(saved:saved, proposed:slot.enabled)
  }

  var body: some View {
    VStack(spacing:0) {
      ScrollView {
        VStack(alignment:.leading,spacing:18) {
          HStack(spacing:14) {
            VStack(alignment:.leading,spacing:4) {
              Text(short(model)).font(.title.bold())
              Text("\(enabled) enabled · \(slots.count) total" + (slots == original ? "" : " · Unsaved changes"))
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(slots.count - enabled) available to enable").font(.headline).foregroundStyle(mint)
              .padding(.horizontal,14).padding(.vertical,8).background(mint.opacity(0.12),in:Capsule())
          }
          if slots.isEmpty {
            Text("This printer has no hidden slots. Choose Continue to temperatures to edit an existing plate.").foregroundStyle(.secondary)
          } else {
            Label {
              Text("**Customized Name** appears only in PlateTemps. Use the original plate name in Bambu Studio.")
                .fixedSize(horizontal:false,vertical:true)
            } icon: { Image(systemName:"info.circle.fill").foregroundStyle(mint) }
              .font(.body).foregroundStyle(.secondary)
            VStack(spacing:0) {
              HStack {
                Text("Visibility").frame(width:92,alignment:.leading)
                Text("Bambu Studio plate").frame(maxWidth:.infinity,alignment:.leading)
                Text("Customized Name").frame(maxWidth:.infinity,alignment:.leading)
                Text("Description").frame(maxWidth:.infinity,alignment:.leading)
                Text("Temperatures").frame(width:116)
              }.font(.callout.bold()).foregroundStyle(.secondary).padding(14)
                .background(Color.secondary.opacity(0.08))
              ForEach($slots) { $slot in
                Divider()
                HStack {
                  let status = visibility(slot)
                  VStack(alignment:.leading,spacing:4) {
                    Toggle(slot.plate.name,isOn:Binding(
                      get: { slot.enabled },
                      set: { enabled in
                        let surface = slot.plate
                        let explain = enabled && !slot.enabled && surface.id == "effect"
                        $slot.enabled.wrappedValue = enabled
                        if explain { DispatchQueue.main.async { showEffectNotice() } }
                      }
                    )).labelsHidden().toggleStyle(.switch)
                      .tint(mint).accessibilityLabel(slot.plate.name + ", " + status.title)
                    HStack(spacing:5) {
                      Circle().fill(status == .pending ? warning : status == .enabled ? mint : Color.secondary).frame(width:7,height:7)
                      Text(status.title).font(.callout.weight(.medium))
                    }
                  }.frame(width:92,alignment:.leading)
                  Text(slot.plate.name).fontWeight(.medium).frame(maxWidth:.infinity,alignment:.leading)
                  TextField("PlateTemps only",text:$slot.alias).textFieldStyle(.roundedBorder)
                    .help("Only PlateTemps shows this name. In Bambu Studio, choose " + slot.plate.name + ".")
                    .accessibilityHint("Visible only in PlateTemps. Bambu Studio uses " + slot.plate.name)
                    .accessibilityLabel("Customized Name for " + slot.plate.name).frame(maxWidth:.infinity)
                  TextField("Optional description", text:$slot.description, axis:.vertical)
                    .lineLimit(1...3).textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Description for " + slot.plate.name).frame(maxWidth:.infinity)
                  VStack(spacing:4) {
                    Button("Set temps →") { next(slot.plate) }
                      .disabled(status == .disabled)
                    if status == .pending {
                      Text(slot.enabled ? "Will enable" : "Will disable").font(.caption.bold()).foregroundStyle(warning)
                    } else if status == .disabled {
                      Text("Enable plate first").font(.caption).foregroundStyle(.secondary)
                    }
                  }.frame(width:116)
                }.padding(.horizontal,14).padding(.vertical,18)
              }
            }.background(Color(nsColor:.controlBackgroundColor),in:RoundedRectangle(cornerRadius:10))
              .clipShape(RoundedRectangle(cornerRadius:10))
              .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.secondary.opacity(0.18)))
          }
          Text("Disabling keeps temperatures. Factory reset disables all virtual plates for this printer and clears their names and descriptions.")
            .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
          Label("Check plate compatibility and sliced temperatures before printing.",systemImage:"exclamationmark.triangle")
            .foregroundStyle(warning)
          Divider()
          HStack {
            Button("Reset to current") { slots = original }.disabled(slots == original)
              .help("Discard only virtual plate edits. Temperature drafts stay in place.")
            Button("Reset to factory") {
              slots = original.map { VirtualSlot(plate:$0.plate,enabled:false,alias:"") }
            }.disabled(slots.isEmpty)
            Spacer()
            Button("Continue to temperatures →") {
              next(slots.first(where: { $0.enabled && !original.contains($0) })?.plate)
            }
          }
        }.padding(26)
      }
    }
  }
}

private struct PlateReviewRow: View {
  let change: SlotChange
  var body: some View {
    let old = change.before
    let new = change.after
    return VStack(alignment:.leading,spacing:5) {
      HStack {
        Text(new.plate.name).fontWeight(.semibold)
        Spacer()
        if old.enabled != new.enabled {
          Text(new.enabled ? "Enable" : "Disable").foregroundStyle(new.enabled ? mint : Color.orange)
        } else { Text(new.enabled ? "Enabled" : "Disabled").foregroundStyle(.secondary) }
      }
      if old.alias != new.alias { Text("Name  " + display(old.alias) + " → " + display(new.alias)) }
      if old.description != new.description { Text("Description  " + display(old.description) + " → " + display(new.description)) }
    }.padding(.vertical,5)
  }
  func display(_ text:String) -> String { text.isEmpty ? "—" : text }
}
