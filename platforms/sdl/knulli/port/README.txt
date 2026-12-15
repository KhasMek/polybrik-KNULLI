PolyBrik for KNULLI (TrimUI Brick)

The Polyend Tracker Community Edition firmware, built as the Tracker Mini, running as a KNULLI port.
A community project: not affiliated with, endorsed by or supported by Polyend, TrimUI or KNULLI.
Free to use and share. It may not be sold. See LICENSE and the licenses folder.

Install
  1. Copy PolyBrik.sh and the folder polybrik into roms/ports on the SD card.
  2. On the device: Main Menu, Game Settings, Update Gamelists. Start PolyBrik from Ports.
  3. Optional, for more audio headroom: hold the port's entry, open its game options and set
     POWER MODE to High Performance.

Name and picture in the Ports list (optional)
  Without this step the port is listed as plain "PolyBrik" with no picture.
  Over SSH, run once:  bash /userdata/roms/ports/polybrik/menu-entry.sh
  It adds one entry to roms/ports/gamelist.xml and keeps the old file as a backup.
  Without SSH, copy the <game> block from polybrik/gamelist-entry.xml into that file by hand.

Your files
  Projects, samples, patches and settings are kept in saves/polybrik on the SD card
  (/userdata/saves/polybrik on the device), never in the polybrik folder. Put your own samples into
  saves/polybrik/Samples and synth patches into saves/polybrik/System/Synths/Patches/<ENGINE>/.
  Patches you saved with an earlier version under saves/polybrik/Patches are copied there on the
  first start; the old folder is left as it is.
  The synth engines are the .psyn files in saves/polybrik/System/Synths. Those, and the fonts and
  texts in System, belong to the app and are replaced by updates.
  The folder Samples/PolyBrik Factory belongs to the app and is replaced by updates.

Update
  Replace PolyBrik.sh and the polybrik folder. saves/polybrik is not touched.

Quit
  Hold Menu + Start for about two seconds. The firmware saves and returns to KNULLI.

Buttons
  The legend strip at the bottom of the screen names what every button does right now.
  The full manual is README.md in the source repository.

Trouble
  Each run writes a log to saves/polybrik/Logs/run-NNNNNN.log.

Source code, build scripts and licences: see SOURCE.txt.
