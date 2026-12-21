# PlateTemps

A native macOS utility for changing build plate temperatures across Bambu Studio filament presets. Pick printers, compare current temperatures with Bambu defaults, and stage edits to multiple materials and plates in one table. No duplicate filament names. No account, cloud service or printer connection needed.

**[Download PlateTemps 0.8.4 for Mac](https://github.com/halfdome/PlateTemps/releases/download/v0.8.4/PlateTemps-0.8.4-macOS.zip)** · [Visual quick start](#your-first-temperature-change) · [Release notes](https://github.com/halfdome/PlateTemps/releases/tag/v0.8.4)

Preview release · macOS 13 or later · Apple silicon and Intel

> **Before you edit**
> This unofficial utility changes system and custom filament and printer model files shared by Bambu Studio projects. PlateTemps backs up each batch before applying it. Review inherited changes and check the sliced temperatures before printing. Studio profile updates can replace your changes.

## Install

Download the ZIP ending in `-macOS.zip` from [GitHub Releases](https://github.com/halfdome/PlateTemps/releases). Extract it and open PlateTemps. The prebuilt preview is ad-hoc signed and has no Apple notarization. macOS may block downloaded builds. If you prefer, build from reviewed source using the instructions below.

## Your first temperature change

Open Bambu Studio once to finish printer setup. You can keep it open while you prepare changes in PlateTemps. The temperatures shown below are examples. Check the recommendations for your plate and filament.

### 1. Choose your printer and plate

Select your printer on the left. If the plate already appears in Bambu Studio, go straight to **Temperature settings** and select it under **Build plate**.

For a hidden plate, open **Virtual plates**, enable a compatible slot, give it a name you recognize and click **Set temps →**. In this X1 Carbon example, PlateTemps calls the **3D Effect Plate** slot **BIQU Cool Print Plate**.

![X1 Carbon virtual plate with a custom name and the Set temps button](docs/images/05-X1C-Virtual-Plate.png)

### 2. Pick the right presets

| What you want to change | Where to go |
| --- | --- |
| One custom filament | Choose **Group by → Presets**, search for its name, such as **SUNLU HTPLA**, and check the nozzle size. |
| A whole material | Choose **Group by → Filament types**. Expand the arrow beside PLA or PETG to inspect the presets in the tree. Eligible custom presets are included. |
| Several rows at once | Select the rows, open **Bulk edit**, enter temperatures and click **Fill selected**. |

**Initial** sets the first layer. **Other** sets later layers. Use the link button to keep both equal. **Use Current** discards a draft edit. **Use Default** needs a matching Bambu factory preset.

![Bulk edit showing separate first and later layer fields and selected PLA and PETG rows](docs/images/04-X1C-Bulk-Edit.png)

### 3. Review, apply and verify

Click **Review changes…**. Check **Also affects** for other printers that share a preset. If the list looks wrong, choose **Back to editing**.

![Review showing additional affected printers, old and new temperatures, and the backup confirmation](docs/images/06-X1C-Review-and-Backup.png)

Quit Bambu Studio with **⌘Q**, check the confirmation box and click **Back up and apply**. Wait for **Saved and verified**. Reopen Studio, select the original plate name and check the sliced bed temperatures before printing. To undo the batch, quit Studio and choose **Backups → Restore…**.

<details>
<summary>Why does the plate name look different in Bambu Studio?</summary>

Custom names appear only in PlateTemps. In this separate H3C example, choose **Cool Plate** for **BIQU Plate** and **3D Effect Plate** for **3D Star Glare Plate**. Orange means the visibility change is still pending.

| PlateTemps | Bambu Studio after applying |
| --- | --- |
| ![H3C plate aliases with original slot names in parentheses](docs/images/01-H3C-Custom-Plate-Names.png) | ![Bambu Studio H3C plate menu with original names](docs/images/02-H3C-Bambu-Studio.png) |

Some Studio versions omit the 3D Effect Plate row from **Filament settings**. Check the sliced temperatures even when the row is hidden.

![H3C PLA Basic filament settings with Cool Plate visible and no 3D Effect Plate row](docs/images/03-H3C-PLA-Basic.png)

</details>

## Custom filaments

Select **Group by → Presets** and search **Custom** or a name such as **SUNLU HTPLA**. The filament type view includes eligible custom rows in bulk edits. Review the affected presets before saving. To apply temperatures you set before this update, enter them again for the desired presets.

PlateTemps reads the active preset folder from BambuStudio.conf next to the system directory. It loads user JSON files in `user/<account>/filament` and its base subfolder. Unresolved presets, symlinks and unknown printers are skipped. For a missing 3D Effect Plate pair, enter both temperatures. An empty Bambu default means no bundled match. Changes are local and Studio sync can overwrite them. Use the pre-edit backup to recover custom values.

## Profile folders and plate status

The left sidebar shows the Bambu Studio app version, the app path used for defaults and the active system profile directory. Click the app path to reveal Bambu Studio in Finder or the system path to open the profiles folder. Right-click either path to copy it. Click the info button beside Bambu Studio for installed and bundled catalog versions. Launch Bambu Studio at least once and complete printer setup. PlateTemps reads the local BBL system catalog. The catalog includes printers you may not own.

In the **Plate** menu and the **Visibility** column, ⚪ **Disabled** means the plate is hidden in Studio. 🟢 **Enabled** means it is visible. 🟠 **Pending** appears only when the switch differs from the saved state. Switching back clears Pending. Changing a name or description alone keeps the saved visibility and still appears in review. The hint below the menu explains whether applying will show or hide the plate. For multiple printers, 🔵 **Enabled on 1/3** means only one of the three selected printers has this plate enabled.

**Disabling a plate** leaves it editable until you apply. Stored temperatures stay in the profile. If you undo a new activation while temperatures are pending, re-enable it or discard those temperature edits before saving. **Reset to current** in Virtual plates discards plate changes only. **Discard temperatures** clears temperature edits across all plates. Finish the draft before switching printers or profile folders.

## Filament order

Temperature settings puts PLA, PETG and TPU first whenever available. BVOH always appears last. The remaining types are ordered by how often you save temperature edits in PlateTemps, with alphabetical ties. Each verified save counts once per directly edited type, even across multiple plates and nozzles. Counts start in 0.6.4 and stay local to each profile folder. Restores, automatic inherited changes and canceled drafts do not count.

## Edit several temperatures at once

Choose **Group by** to switch between filament types and individual presets. Use the **Select** menu for selection commands. Open **Bulk edit** to show the layer fields, **Fill selected** and reset controls.

1. Select printers in the sidebar and choose a plate. **Filament types** lists one row per eligible material. Edit Initial and Other directly for several types. Each cell changes only its layer across included presets of that type. Editing either layer automatically checks the changed presets. Returning both layers to the installed values clears their checkmarks. Automatic deselection keeps the preset editable. Other manual selections stay unchanged.
2. Click a type name to open its preset table. All presets start checked. Uncheck exceptions, edit cells or use **Fill selected**, then choose **Keep edits** to stage edits and remember the subset for this plate. **Cancel** restores the prior edits and selection. Unchecking a preset preserves edits made before opening this table. Search leaves hidden selections checked. **Clear selection** then **Select shown** targets only search results.
   - **Mixed** Bambu defaults expand into indented subtype rows. A subtype with multiple defaults has separate rows for each initial/other temperature pair. Use the chevron to collapse or expand. Click a subtype name or its chevron to expand printer and nozzle presets inline. Click again to collapse. Multiple branches can stay open. Expanding or collapsing preserves edits and bulk selections. Click a top-level type to manage which presets are included.
   - An orange diamond marks an installed value that differs from the bundled Bambu default on either layer. On a group it means at least one mismatch. An unavailable default has a dash and no marker. Each layer is compared independently. Orange highlights installed values that differ from the default. Editable values matching the default are green. Yellow means the proposed value differs from both the installed value and the default. Unchanged custom values and values without a known default stay neutral. Split backgrounds show a mix of states across presets. Invalid entries are red. Review uses the same colors.
   - Type edits respect exclusions until you reselect presets, reload or change printers. Use the **Presets** view for explicit individual overrides. Review blocks inherited changes to excluded presets.
3. Check multiple types or presets to fill them with the same temperature using **Fill selected**. The minus icon indicates partial selection. Click the header checkbox to select all eligible presets in this table, including filtered and collapsed rows. A dash means partial selection. Click a checked header to clear the selection. This preserves pending edits. **Select all presets** uses the same scope. In the type view, it respects the included subset. **Select shown** adds visible results. Unlink the layer fields for different values. Clearing the selection keeps pending edits.
4. Switch plates to stage more edits. Switching plates clears manual selections and filters. Pending edits remain checked when you return. The plate menu shows counts. Choose printers before editing. Discard or apply pending edits to change printers.
5. **Use Current** discards the pending changes to both layers on this plate and restores each preset’s installed values. **Use Default** stages each preset’s own Bambu temperatures, skipping missing defaults. Row buttons act on that preset or the included presets of that type or subtype. The buttons in the bulk bar act on checked presets, including hidden selections. **Discard temperatures** cancels all pending temperature edits across plates.
6. Click **Review changes…** (⌘S), check all affected printers and plates, quit Studio and choose **Back up and apply**. This includes pending virtual plate changes and edits to filtered rows.
7. Wait for **Saved and verified**. The app reloads the catalog and checks every affected temperature. Editing, checking rows, **Keep edits** and **Back up now** alone do not write changes. Reopen Studio and verify the intended filament, printer, nozzle, and plate under **Filament → Print temperature**. Check the sliced temperature before printing and test a small part first.

For a first test, copy the system folder and select the copy using the folder button. Change a single preset, save, then use **Backups** to undo the edit.

## Bambu defaults

The read-only source is the BBL catalog bundled inside Bambu Studio on this Mac. The app resolves inherited settings independently in both catalogs and displays their versions. The bundled version may differ from a later profile update. A missing or incompatible reference displays a dash and cannot be reset. Reset writes the matched temperature pair for that plate only. It does not reconstruct the full factory file or remove overrides. Use **Backups** for byte-exact restoration.

## Scope and limits

- The app edits the existing BBL filament and machine model JSON files in `~/Library/Application Support/BambuStudio/system`. The folder button can point to a copy of that system folder for testing. It does not edit the app bundle, project files, machine G-code or firmware.
- Supports SuperTack, Textured PEI, Smooth PEI / High Temp, Engineering, Cool Plate and 3D Effect Plate where allowed by the printer catalog. It cannot add new plate identities. A zero or missing temperature is treated as unavailable.
- All nozzle sizes are included. One preset can cover several nozzles or printers. Editing that preset changes all of them. Review also lists additional system presets inheriting those values. If another model must stay unchanged, cancel and use **Use Current** on the shared rows. Clearing a checkbox in the main editor leaves pending edits intact.
- Support and common CF/GF filament names are filtered out. Filament naming varies. Always review the list. Project overrides remain outside the preview.
- Entries are whole numbers from 1 to 120 °C. This is a format check. Confirm the safe operating range for your specific plate, filament and printer. PlateTemps cannot validate physical compatibility or guarantee adhesion.
- Bambu Studio may replace system presets on update. Reload the catalog and review changes again after updates. Direct system preset editing is unofficial.

## Backups and recovery

**… → Back up now** takes a verified snapshot of the entire installed BBL system filament catalog, including loaded custom presets, inherited base files and printer model JSON. No selection or pending edit is required. The snapshot excludes pending drafts, project files and device settings. Manual restore replaces later virtual plate and temperature changes for the entire catalog. It stops if catalog membership, version, base profiles or unrelated settings conflict. The current state is saved before restoring.

**Backups** lists local snapshots for the selected folder. Choose **Restore** to restore a batch. Each restore first saves a fresh snapshot. Automatic batch restores stop on conflicting changes or catalog version mismatches. If several batches touch the same files, restore the most recent batch first.

### Restore all Bambu defaults

Open **Backups → Restore default temperatures…** even if no snapshot exists. Review all differences, quit Studio, check the confirmation box and choose **Back up and restore defaults**. This compares both plate temperatures for every eligible system preset across all printers and plates to the catalog bundled with Studio. Printer selections, search and row exclusions do not limit this operation. CF, GF, support, unsupported combinations and missing matches are skipped. The preview stops if an excluded or unmatched preset would inherit a change. Custom files are skipped, but their inherited values can change. Review inherited effects before applying. Use **Backups → Before restoring Bambu defaults → Restore…** to undo the operation.

You can browse **Backups** while editing. Close preset details and apply or discard pending edits before restoring. Snapshots live in `~/Library/Application Support/PlateTemps/Backups`. Each JSON .backup contains base64-encoded original and replacement bytes. Keep these private. Each file replacement is atomic. If a batch fails the app attempts to roll back its own changes. An interruption such as a power loss can leave a partially applied batch. Reopen PlateTemps and restore that batch before starting Studio. Keep a separate copy of important profiles.

## Virtual plates

When you turn on **3D Effect Plate**, click **OK** to dismiss the notice without saving your draft. Check **Don’t show this again** to skip it on future activations across printers. You can turn it back on in **Guide**. Bambu Studio 02.09.02.62 hides this row in Filament settings but uses its temperatures for slicing. After applying, select **3D Effect Plate** in Prepare.

The printer sidebar shows **enabled / total**. Open the **Virtual plates** tab and pick a printer to see how many more plates can be enabled. Capacity comes from the hidden plates in the bundled model. Counts start with installed settings and update immediately as you toggle plates in the draft. Differences between catalog versions can affect the count.

1. Enable a slot. Use **Customized Name** and **Description** for an optional name and notes specific to that printer and plate. **Customized Name appears only in PlateTemps.** If you name Cool Plate “My Cold Plate” on H3C, select **Cool Plate** in Bambu Studio.
2. Click **Set temps →** to edit the draft plate immediately. Check shared presets before applying changes.
3. Use **Review changes…** and **Back up and apply** once. PlateTemps updates the printer model’s visibility list, `platetemps_aliases` and `platetemps_descriptions` alongside the edited filament profiles. Studio still displays the original plate name.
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
