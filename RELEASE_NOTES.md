## PlateTemps 0.8.4 for macOS

[Download PlateTemps for Mac](https://github.com/halfdome/PlateTemps/releases/download/v0.8.4/PlateTemps-0.8.4-macOS.zip) · [How to use it](https://github.com/halfdome/PlateTemps/blob/v0.8.4/README.md)

Change build plate temperatures across Bambu Studio filament presets without creating duplicate presets. Runs locally on macOS 13 or later, on Apple silicon and Intel Macs. Free and open source under the MIT license.

### Custom filament support

- Edit standalone and inherited custom presets from the active Bambu Studio account. Choose **Temperature settings → Group by → Presets** and search for **Custom** or a filament name.
- Bulk edits by filament type now include eligible custom presets. Review the affected printers and nozzle sizes before applying.
- Set both layer temperatures for custom presets missing 3D Effect Plate values. Backup and undo cover custom files.

Previous edits are not reapplied automatically. Custom presets have no bundled factory default. Use Backups to recover their original values. Duplicate custom names are skipped.

### Before you start

Unzip the macOS download and open PlateTemps. This preview is ad-hoc signed and has no Apple notarization. macOS may block it. Source and build instructions are available in the repository.

This unofficial utility changes local Bambu Studio system and custom profiles. Review shared presets and affected printers before applying. Studio updates or account sync may overwrite edits. Virtual plates are experimental. Verify physical compatibility and sliced temperatures before printing.

**Recovery:** Open Backups to undo a batch. Restoring all Bambu defaults may be blocked if installed and bundled catalogs differ and an unmatched preset would inherit a change. This safeguard was observed with Generic PLA High Speed on X2D 0.2 mm.
