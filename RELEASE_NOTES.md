# PlateTemps 0.8.3 · macOS preview

The 3D Effect Plate notice now has one **OK** button and a **Don’t show this again** checkbox. Open **Guide** to bring the notice back.

# PlateTemps 0.8.2 · macOS preview

The 3D Effect Plate notice now explicitly confirms that the slicer applies both layer temperatures even though Filament settings hides them.

# PlateTemps 0.8.1 · macOS preview

Turning on **3D Effect Plate** explains why its temperatures are missing in Bambu Studio’s Filament settings. Choose **Set temps** to edit the plate directly or **Stay here** to continue without saving.

# PlateTemps 0.8.0 · macOS preview

The active tab has a subtle underline. Choose a printer to move from the welcome guide to the editor. Open **Guide** at any time for the next step.

The plate picker sits above the table. **Group by** switches between types and presets. **Select** and **Bulk edit** keep batch commands together. Disabled plates show only the picker and instructions for enabling the plate.

Use **…** for manual backup and profile actions. Catalog versions are available from the info button beside Bambu Studio.

# PlateTemps 0.7.4 · macOS preview

Temperature settings now explains why a disabled plate has no presets and offers **Open Virtual plates**. Enabled plates without eligible presets have a separate message.

# PlateTemps 0.7.3 · macOS preview

The virtual plate table and temperature picker now use the same color markers and labels for visibility. Only a switch that differs from its saved position shows **Pending**. Editing a name or description leaves visibility unchanged, and those edits still appear in review.

# PlateTemps 0.7.2 · macOS preview

The temperature menu now shows **(Pending)**, **(Enabled)** or **(Disabled)** after each plate name. A message under the picker explains when visibility changes take effect. For mixed selections, the menu shows how many selected printers have the plate enabled.

# PlateTemps 0.7.1 · macOS preview

## A guide that follows your draft

Select a printer, edit either tab, then review and apply once. The guide stays available across tabs and remembers when you hide it. A first-run arrow points to the printer list and respects Reduce Motion.

**Customized Name** appears only in PlateTemps. A note above the table and a hint on each name field identify which original plate to choose in Bambu Studio. Counts reflect unsaved toggles immediately.

Temperature editing now includes clearer layer labels, prompts for missing printers and empty results, and a confirmation before discarding temperature edits across plates. Review and backup history explain what gets saved and how to undo it.

# PlateTemps 0.7.0 · macOS preview

## One draft for both tabs

Enable a virtual plate and click **Set temps →** immediately. Adjust names, descriptions, visibility and temperatures in either order. Review changes from either tab, including edits to other plates for the selected printer.

Bambu Studio can stay open during editing and review. Quit it before the final **Back up and apply**. The batch gets one recovery backup for the printer and filament files together. Canceling review keeps your edits.

## Filament order

PLA, PETG and TPU appear first. BVOH stays last. Other types follow by frequency of saved edits, then alphabetically.

## Guided setup

The guide walks through choosing a plate, setting temperatures and applying the combined draft.

The app starts on **Virtual plates** with an inline two-step guide. Use **Temperature settings** directly for official plates or follow **Set temps →** on an enabled virtual plate. Switching tabs preserves pending edits.

## Virtual plates

The sidebar shows enabled and total slots for each printer. Use the **Virtual plates** tab to see the remaining count, enable a hidden plate, or assign a local name. The original name remains visible in Studio. Virtual plate edits are backed up automatically and can be restored from **Backups**. Manual backups now include printer model profiles. The editor also recognizes 3D Effect Plate temperatures.

This feature is experimental. Check plate detection, start G-code and temperature compatibility before use. Visibility alone does not establish printer support.

## Getting started

1. Download the macOS ZIP and extract PlateTemps.app. This preview is ad-hoc signed and has no Apple notarization. macOS may block it. Build from source if you prefer.
2. Launch PlateTemps and check the system folder in the sidebar. Use **Back up now** if you want an extra snapshot.
3. Select a printer and plate. Expand a filament subtype to inspect its nozzle presets. Verify all affected printers in the review.
4. Quit Bambu Studio with ⌘Q to enable saving. Wait for **Saved and verified** before reopening Studio.

## Limits and recovery

The app edits system filament temperatures and printer model visibility, aliases and descriptions. It cannot add new plate types. It skips unsupported combinations, support materials and common CF/GF names. System presets can be shared across printers. Studio updates can overwrite edits. Check the sliced values before printing.

Use **Backups** to undo a batch. **Restore All Bambu Defaults** uses the defaults bundled with the installed Studio app. These can differ from a newer downloaded profile catalog.

PlateTemps is independent of Bambu Lab. No Bambu Studio profiles, user settings or printer data are distributed with this release.
