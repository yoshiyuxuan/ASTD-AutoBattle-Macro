# ASTD Auto Battle

A Windows AutoHotkey v2 macro for the built-in Auto Battle controls in Roblox All Star Tower Defense. It votes for Regular or Extreme, confirms AutoPlay when prompted, and starts the match. It can also set 3× speed and choose Play Next or Replay on the results screen.

## Setup

1. Install [AutoHotkey v2](https://www.autohotkey.com/download/).
2. Download or clone this repository. If you downloaded a ZIP, extract it so that `images/` is next to `ASTDautobattle.ahk`.
3. Open the desktop Roblox player on your primary display. The bundled image templates and fixed click positions are calibrated for a 1920 × 1080 layout. Use fullscreen at that resolution as a starting point.
4. Run `ASTDautobattle.ahk`. Choose a difficulty, a results action, and whether to set 3× speed. When the match setup controls are visible, click **Start** in the macro window to bring Roblox forward and begin. You can also press **F1** from Roblox.

RECOMMENDED LOADOUT: MAY (AST), MUSE. 

| Control | Action |
| --- | --- |
| **Start** | Brings Roblox forward and starts the macro or requests a fresh Auto Battle check. |
| **F1** | Starts the macro or requests a fresh Auto Battle check from Roblox. |
| **F2** or **Stop** | Stops automation. Click **Start** or press **F1** from Roblox to resume. |
| **F3** | Copies the mouse's screen coordinates and pixel color to the clipboard. |
| Close the control window | Exits the macro. |

Regular, Play Next, and automatic 3× speed are selected by default. The macro waits while Roblox is in the background. Once Auto Battle is on, the macro waits two seconds and clicks the in-game Start position at (962, 279). It presses Start once per match and re-arms on the results screen.

## Troubleshooting

- **Waiting for Roblox** means the desktop Roblox player needs focus. The game window is identified by `RobloxPlayerBeta.exe`.
- **Buttons are missed or clicks land in the wrong place.** Check the resolution and game layout. The macro reads the primary display, and changes to display scaling or the game UI can affect matching. Press **F2** before moving the window or adjusting calibration.
- **Auto Battle is UNKNOWN mid-match.** Make the Auto Battle label visible. The macro requires that label mid-match because a unit's Sell button can appear at the same position.
- **Customize calibration.** Edit the coordinates and timings in `settings` near the top of the script. Use **F3** to measure a position. If the game UI has changed size, update the relevant PNG and its matching offsets together. Restart the script after editing.
