## PlateTemps 0.8.3 for macOS

[Download PlateTemps for Mac](https://github.com/halfdome/PlateTemps/releases/download/v0.8.3/PlateTemps-0.8.3-macOS.zip) · [How to use it](https://github.com/halfdome/PlateTemps/blob/v0.8.3/README.md)

Change build plate temperatures across Bambu Studio filament presets without creating duplicate presets. Runs locally on macOS 13 or later, on Apple silicon and Intel Macs. Free and open source under the MIT license.

### What's new since 0.5.5

- **Virtual plates** let you enable hidden plate types on supported printer profiles. Add a name and description in PlateTemps, then use the original plate name in Bambu Studio.
- **One review and one backup** cover plate visibility, names and temperatures. Edit while Studio is open, then quit Studio before applying.
- **Temperature settings** show plate status, Bambu defaults and current values. Edit a whole material, individual nozzle presets or several selections together.
- **3D Effect Plate** temperatures are editable here. Bambu Studio 02.09.02.62 hides them in Filament settings but uses them when slicing.

### Before you start

Unzip the macOS download and open PlateTemps. This preview is ad-hoc signed and has no Apple notarization. macOS may block it. Source and build instructions are available in the repository.

This unofficial utility changes local Bambu Studio system profiles. Review shared presets and affected printers before applying. Studio updates may overwrite edits. Virtual plates are experimental. Verify physical compatibility and sliced temperatures before printing.

**Recovery:** Open Backups to undo a batch. Restoring all Bambu defaults may be blocked if installed and bundled catalogs differ and an unmatched preset would inherit a change. This safeguard was observed with Generic PLA High Speed on X2D 0.2 mm.
