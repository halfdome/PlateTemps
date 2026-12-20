# PlateTemps

A native macOS utility for changing build plate temperatures across Bambu Studio filament presets. Pick printers, compare current temperatures with Bambu defaults, and stage edits to multiple materials and plates in one table. No duplicate filament names. No account, cloud service or printer connection needed.

**Preview release · macOS 13 or later · Apple silicon and Intel**

> **Before you edit**
> This unofficial utility changes system filament and printer model files shared by Bambu Studio projects. Make a backup, review inherited changes, and check the sliced temperatures before printing. Studio profile updates can replace your changes.

## Install

Download the ZIP ending in `-macOS.zip` from [GitHub Releases](https://github.com/halfdome/PlateTemps/releases). Extract it and open PlateTemps. The prebuilt preview is ad-hoc signed and has no Apple notarization. macOS may block downloaded builds. If you prefer, build from reviewed source using the instructions below.

The left sidebar shows the Bambu Studio app version, the app path used for defaults and the active system profile directory. Click the app path to reveal Bambu Studio in Finder or the system path to open the profiles folder. Right-click either path to copy it. Catalog versions are separate. Launch Bambu Studio at least once and complete printer setup. PlateTemps reads the local BBL system catalog. The catalog includes printers you may not own.

## Getting started

**Already using an official plate?** Start at step 2. For a saved virtual plate, click **Set temps →** on its row to go directly to that plate.

### 1. Enable and save a virtual plate

- Open **Virtual plates** and choose one printer in the sidebar.
- Turn on **Enabled** beside the Bambu plate you want to reuse. Naming a plate alone leaves it disabled. **Customized Name** and **Description** are optional. Studio will still use the Bambu name.
- Quit Bambu Studio with **⌘Q**. Click **Back up and apply** at the bottom right. This saves the plate settings and opens **Temperature settings**. If you enabled several plates, check which one is selected.

**To disable a virtual plate**, switch it off. **Pending disable** means it is still enabled in Studio. The counters reflect saved settings. Quit Studio and click **Back up and apply** to disable it, or **Reset to current** to cancel. Disabling alone keeps names, descriptions and temperatures.

**Why is Set temps disabled?** If the row says **Enable plate first**, turn its switch on. If it says **Apply changes first**, the printer has unsaved changes. This includes edits to a name or description on any row. Choose **Back up and apply** to keep the edits or **Reset to current** to discard them. The toolbar’s **Back up now** only copies saved files.

### 2. Edit and save temperatures

- Check the printer and plate in **Temperature settings**. Enter first-layer temperatures under **Initial** and subsequent layers under **Other**.
- With Studio closed, click **Review and save…**. Review all affected printers, check the confirmation box and click **Back up and save**.
- Wait for **Saved and verified**, then reopen Studio. Check the original Bambu plate name and the sliced temperatures before printing.

Switching tabs preserves drafts. Use **Guide** to reopen the instructions.

## Filament order

Temperature settings puts PLA, PETG and TPU first whenever available. BVOH always appears last. The remaining types are ordered by how often you save temperature edits in PlateTemps, with alphabetical ties. Each verified save counts once per directly edited type, even across multiple plates and nozzles. Counts start in 0.6.4 and stay local to each profile folder. Restores, automatic inherited changes and canceled drafts do not count.

## Edit several temperatures at once

1. Select printers in the sidebar and choose a plate. **Filament types** lists one row per eligible material. Edit Initial and Other directly for several types. Each cell changes only its layer across included presets of that type. Editing either layer automatically checks the changed presets. Returning both layers to the installed values clears their checkmarks. Automatic deselection keeps the preset editable. Other manual selections stay unchanged.
2. Click a type name to open its preset table. All presets start checked. Uncheck exceptions, edit cells or use **Fill selected**, then choose **Keep edits** to stage edits and remember the subset for this plate. **Cancel** restores the prior edits and selection. Unchecking a preset preserves edits made before opening this table. Search leaves hidden selections checked. **Clear selection** then **Select shown** targets only search results.
   - **Mixed** Bambu defaults expand into indented subtype rows. A subtype with multiple defaults has separate rows for each initial/other temperature pair. Use the chevron to collapse or expand. Click a subtype name or its chevron to expand printer and nozzle presets inline. Click again to collapse. Multiple branches can stay open. Expanding or collapsing preserves edits and bulk selections. Click a top-level type to manage which presets are included.
   - An orange diamond marks an installed value that differs from the bundled Bambu default on either layer. On a group it means at least one mismatch. An unavailable default has a dash and no marker. Each layer is compared independently. Orange highlights installed values that differ from the default. Editable values matching the default are green. Yellow means the proposed value differs from both the installed value and the default. Unchanged custom values and values without a known default stay neutral. Split backgrounds show a mix of states across presets. Invalid entries are red. Review uses the same colors.
   - Type edits respect exclusions until you reselect presets, reload or change printers. Use the **Presets** view for explicit individual overrides. Review blocks inherited changes to excluded presets.
3. Check multiple types or presets to fill them with the same temperature using **Fill selected**. The minus icon indicates partial selection. Click the header checkbox to select all eligible presets in this table, including filtered and collapsed rows. A dash means partial selection. Click a checked header to clear the selection. This preserves pending edits. **Select all presets** uses the same scope. In the type view, it respects the included subset. **Select shown** adds visible results. Unlink the layer fields for different values. Clearing the selection keeps pending edits.
4. Switch plates to stage more edits. Switching plates clears manual selections and filters. Pending edits remain checked when you return. The plate menu shows counts. Choose printers before editing. Discard or apply pending edits to change printers.
5. **Use Current** discards the pending changes to both layers on this plate and restores each preset’s installed values. **Use Default** stages each preset’s own Bambu temperatures, skipping missing defaults. Row buttons act on that preset or the included presets of that type or subtype. The buttons in the bulk bar act on checked presets, including hidden selections. **Discard edits** cancels all pending edits across plates.
6. Quit Bambu Studio with ⌘Q. While Studio is running, **Review and save…**, ⌘S and the final save action are disabled. Pending edits remain available. Click **Review and save…** (⌘S), check all affected printers, and choose **Back up and save**. Review covers all edits, including filtered rows, other plates and inherited effects.
7. Wait for **Saved and verified**. The app reloads the catalog and checks every affected temperature. Editing, checking rows, **Keep edits** and **Back up now** alone do not write changes. Reopen Studio and verify the intended filament, printer, nozzle, and plate under **Filament → Print temperature**. Check the sliced temperature before printing and test a small part first.

For a first test, copy the system folder and select the copy using the folder button. Change a single preset, save, then use **Backups** to undo the edit.

## Bambu defaults

The read-only source is the BBL catalog bundled inside Bambu Studio on this Mac. The app resolves inherited settings independently in both catalogs and displays their versions. The bundled version may differ from a later profile update. A missing or incompatible reference displays a dash and cannot be reset. Reset writes the matched temperature pair for that plate only. It does not reconstruct the full factory file or remove overrides. Use **Backups** for byte-exact restoration.

## Scope and limits

- The app edits the existing BBL filament and machine model JSON files in `~/Library/Application Support/BambuStudio/system`. The folder button can point to a copy of that system folder for testing. It does not edit the app bundle, project files, machine G-code or firmware.
- Supports SuperTack, Textured PEI, Smooth PEI / High Temp, Engineering, Cool Plate and 3D Effect Plate where allowed by the printer catalog. It cannot add new plate identities. A zero or missing temperature is treated as unavailable.
- All nozzle sizes are included. One preset can cover several nozzles or printers. Editing that preset changes all of them. Review also lists additional system presets inheriting those values. If another model must stay unchanged, cancel and use **Use Current** on the shared rows. Clearing a checkbox in the main editor leaves pending edits intact.
- Support and common CF/GF filament names are filtered out. Filament naming varies. Always review the list. User presets and 3MF projects can inherit or override system values. They are outside the system preview.
- Entries are whole numbers from 1 to 120 °C. This is a format check. Confirm the safe operating range for your specific plate, filament and printer. PlateTemps cannot validate physical compatibility or guarantee adhesion.
- Bambu Studio may replace system presets on update. Reload the catalog and review changes again after updates. Direct system preset editing is unofficial.

## Backups and recovery

**Back up now** takes a verified snapshot of the entire installed BBL system filament catalog, including inherited base files and printer model JSON. No selection or pending edit is required. The snapshot excludes pending drafts, personal presets, project files and device settings. Manual restore replaces later virtual plate and temperature changes for the entire catalog. It stops if catalog membership, version, base profiles or unrelated settings conflict. The current state is saved before restoring.

**Backups** lists local snapshots for the selected folder. Choose **Restore** to restore a batch. Each restore first saves a fresh snapshot. Automatic batch restores stop on conflicting changes or catalog version mismatches. If several batches touch the same files, restore the most recent batch first.

### Restore all Bambu defaults

Open **Backups → Restore All Bambu Defaults…** even if no snapshot exists. Review all differences, quit Studio, check the confirmation box and choose **Back up and restore defaults**. This compares both plate temperatures for every eligible system preset across all printers and plates to the catalog bundled with Studio. Printer selections, search and row exclusions do not limit this operation. CF, GF, support, unsupported combinations and missing matches are skipped. The preview stops if an excluded or unmatched preset would inherit a change. User presets, projects and unrelated settings stay unchanged. Use **Backups → Before restoring Bambu defaults → Restore…** to undo the operation.

You can browse **Backups** while editing. Close preset details and apply or discard pending edits before restoring. Snapshots live in `~/Library/Application Support/PlateTemps/Backups`. Each JSON .backup contains base64-encoded original and replacement bytes. Keep these private. Each file replacement is atomic. If a batch fails the app attempts to roll back its own changes. An interruption such as a power loss can leave a partially applied batch. Reopen PlateTemps and restore that batch before starting Studio. Keep a separate copy of important profiles.

## Virtual plates

The printer sidebar shows **enabled / total**. Open the **Virtual plates** tab and pick a printer to see how many more plates can be enabled. Capacity comes from the hidden plates in the bundled model. The installed profile determines which are already enabled. Differences between catalog versions can affect the count.

1. Enable a slot. Use **Customized Name** and **Description** for an optional name and notes specific to that printer and plate. For example, H3C can use Cool Plate as “My Cold Plate”.
2. Quit Studio and click **Back up and apply**. The app writes only that model’s visibility list, `platetemps_aliases` and `platetemps_descriptions`. Studio continues to display the original plate name.
3. Select the plate in the temperature editor. Bundled temperature values are reference values even for factory-hidden plates. Check shared presets before applying edits.
4. **Reset to current** drops staged changes. **Reset to factory** stages disabling all virtual plates on this model and clearing their names and descriptions. Apply to save. Existing temperature edits stay in place. Use **Backups** to restore a prior model file.

Experimental feature. Visibility in Studio does not establish physical compatibility, plate detection, firmware support or correct start G-code. A profile update may overwrite names, descriptions or visibility.

## Build and test

Use a Mac with Xcode 16 or later or compatible Command Line Tools. No third-party packages are required.

```sh
bash build.sh test
bash build.sh
open build/PlateTemps.app
```

Optional integration test for a Mac with the BBL catalog installed:

```sh
bash build.sh test --installed
```

This copies catalog data to a temporary folder and exercises apply and restore there. It never writes to the installed presets. The standard test uses synthetic data. The universal archive is generated at `build/PlateTemps-macOS.zip`.

## Maintainers

The macOS workflow tests pull requests and builds the universal ZIP. Pushing a v-prefixed tag creates a **draft** prerelease with the macOS and source ZIPs, release notes and SHA-256 checksums. Check the build and test on a separate Mac before publishing. The default workflow uses ad-hoc signing. For a public Developer ID build, set SIGN_IDENTITY locally, build using your own certificate, then notarize and staple the app and repackage it before distribution. Replace the draft archive, checksum and signing notes together.

No installed profiles or personal backups belong in this repository. PlateTemps is an independent utility and is not affiliated with Bambu Lab.

## License

[MIT](LICENSE) © 2026 halfdome and PlateTemps contributors.
