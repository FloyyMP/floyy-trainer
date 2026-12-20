# Floyy Trainer

[Download v0.1.0-beta.1 for Windows](https://github.com/FloyyMP/floyy-trainer/releases/download/v0.1.0-beta.1/Floyy-Trainer-v0.1.0-beta.1.zip) · [Release notes](https://github.com/FloyyMP/floyy-trainer/releases/tag/v0.1.0-beta.1)

Floyy Trainer adds a single-player menu to **GTA VI build 1.0.2.1** on Windows. You'll need VODKA with VISE. Press **F5** to open the menu.

| Menu | What you can do |
| --- | --- |
| Player | Restore full health, set 0 to 5 stars or keep your wanted level at zero with Never Wanted. |
| Teleport | Jump to your waypoint or save a spot and return to it. Your vehicle comes with you. |
| Locations | Pick one of 67 destinations, including Downtown, Grayson and Abismo Key. |

We've got a lot more planned for Floyy Trainer. We're taking our time so we can test each addition in-game before you try it.

## Install or update

Make a separate manual save first. The game can autosave while you use the trainer.

1. Close the game and extract the ZIP.
2. In the folder with this README, right-click an empty space and choose **Open in Terminal**.
3. Run this command in PowerShell. It runs the installer once without changing your PowerShell settings.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

The installer replaces matching files in `%LOCALAPPDATA%\VODKA\scripts`. It installs `floyy_trainer.luau`. If Windows has Bahnschrift, the installer also copies the font as `floyy_bahnschrift.ttf`.

If you installed VODKA elsewhere, replace `D:\VODKA` with your folder.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1 -Vodka 'D:\VODKA'
```

If PowerShell blocks the installer, copy `src\floyy_trainer.luau` into VODKA's `scripts` folder. The menu can use VISE's built-in font.

Start the game with `vodka-launcher.exe` and load a single-player save.

## Controls

| Action | Keyboard | Xbox controller |
| --- | --- | --- |
| Open or close | F5 | LB + D-pad Right |
| Move through the menu | Up / Down | D-pad Up / Down |
| Select or toggle | Enter | A |
| Change wanted level | Left / Right | D-pad Left / Right |
| Go back or close the main menu | Backspace | B |

We tested the keyboard in-game and simulated controller input. We haven't tested a physical controller yet.

## Tips and troubleshooting

### The menu won't open

Check your VODKA folder for `plugins\vise-luau.asi`. You also need `ui_kit.luau`, `vise_helpers.luau` and `world_nav.luau` in `scripts\lib`.

Open `vise.log` in the VODKA folder. Look for `floyy_trainer loaded` in the latest session and check nearby lines for errors. If Backspace opens another overlay, change that overlay's shortcut or use B.

### My wanted level stays at zero

Turn off Never Wanted before changing stars. Switching it off won't bring back your previous heat or crime record.

### Teleport doesn't move me

Mark a road with room for your vehicle, then select **To Waypoint**. The trainer waits for distant terrain to load. If it can't find the ground, it cancels the trip. Try another spot nearby.

Use **Save Position** before **Go to Saved**. Saving again replaces the previous spot. Restarting the game or reloading the trainer clears it.

## Uninstall

Close the game and run this command from the extracted folder. If you used `-Vodka` to install, add the same path here.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1 -Remove
```

To uninstall by hand, delete `floyy_trainer.luau` from VODKA's `scripts` folder. If you see `floyy_bahnschrift.ttf` there, delete that file too.

## License

[MIT License](LICENSE). We have no affiliation with Rockstar Games, Take-Two or VODKA. The ZIP contains no game files, VODKA components or fonts.
