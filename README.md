# Floyy Trainer

**[Download Floyy Trainer v0.1.0-beta.1 for Windows](https://github.com/FloyyMP/floyy-trainer/releases/download/v0.1.0-beta.1/Floyy-Trainer-v0.1.0-beta.1.zip)** · [Release notes](https://github.com/FloyyMP/floyy-trainer/releases/tag/v0.1.0-beta.1)

A single-player menu for **GTA VI build 1.0.2.1** on Windows. Press **F5** or **LB + D-pad Right** in-game to open it.

**There’s a lot more coming to Floyy Trainer!** We don’t want to rush it, so we’re taking the time to test each new feature in-game and get it right before we put it in your hands.

| Menu | What you can do |
| --- | --- |
| Player | Heal, set your wanted level from 0 to 5 stars, or turn on Never Wanted to keep it at zero. |
| Teleport | Jump to your map waypoint or save one position and return to it. Your vehicle comes with you. |
| Locations | Jump directly to one of 67 destinations, from Abismo Key to the Zephyr Islands. |

## Install or update

You need VODKA with VISE installed. Check that your VODKA folder contains `plugins\vise-luau.asi` and the `ui_kit`, `vise_helpers` and `world_nav` Luau files in `scripts\lib`.

1. Close the game and extract the ZIP.
2. Open the folder containing this README. Right-click an empty space and choose **Open in Terminal**.
3. In PowerShell, run the command below.

```powershell
.\scripts\install.ps1
```

The installer replaces matching files in `%LOCALAPPDATA%\VODKA\scripts`. It copies the trainer and, when available, your Windows Bahnschrift font as `floyy_bahnschrift.ttf`. For a custom VODKA folder, use `.\scripts\install.ps1 -Vodka 'D:\VODKA'` with your own path.

**Manual install** — If PowerShell blocks the script, copy `src\floyy_trainer.luau` into VODKA's `scripts` folder. The menu works with the built-in font.

Launch the game through `vodka-launcher.exe` and open the menu in single-player.

Make a separate manual save before trying the trainer. The game can autosave during play.

## Controls

| Action | Keyboard | Xbox controller |
| --- | --- | --- |
| Open or close | F5 | LB + D-pad Right |
| Move | Up / Down | D-pad Up / Down |
| Select or toggle | Enter | A |
| Adjust wanted level | Left / Right | D-pad Left / Right |
| Go back or close at the main menu | Backspace | B |

## Tips and troubleshooting

- **Wanted level stays at zero** — Turn off Never Wanted before setting stars manually. Turning it off won't restore your previous heat or crime record.
- **To Waypoint** — Mark open ground with space for your vehicle. Distant trips may pause briefly while the terrain loads. If the trainer cannot find ground, it cancels the trip. Try a nearby road.
- **Go to Saved** — Use Save Position first. Saving again replaces the spot. Reloading the script or restarting the game clears it.
- **Menu won't open** — Check `vise.log` in your VODKA folder for `floyy_trainer loaded` from the latest launch. Search for `floyy_trainer` and check nearby errors if it failed to load.
- **Backspace opens an overlay** — Change the overlay's shortcut or use B on a controller.

## Uninstall

Close the game. From the extracted folder, run the following command with the same `-Vodka` path if you used one.

```powershell
.\scripts\install.ps1 -Remove
```

For manual removal, delete only `floyy_trainer.luau` and `floyy_bahnschrift.ttf` (if present) from VODKA's `scripts` folder.

## License

Floyy Trainer is available under the [MIT License](LICENSE). This independent project is unaffiliated with Rockstar Games, Take-Two or VODKA. The download includes no game files, VODKA components or fonts.
