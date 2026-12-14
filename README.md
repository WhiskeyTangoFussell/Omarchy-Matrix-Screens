# Matrix Screens for Omarchy

Matrix digital rain as your desktop background, screensaver and lock screen, in your theme's colors or one of 22 color themes. A bar icon switches each one on or off.

![Matrix Screens on Tokyo Night: the rain as the desktop background, with the bar panel open](preview.png)

## Features

- **Background, screensaver and lock screen**, each switched on or off on its own. All three draw the same rain with the same font, size, speed and colors.
- **Every theme works.** With the *Omarchy Theme* color theme the rain takes the active theme's own colors, and follows you when you switch themes.
- **22 color themes** from the Windows and macOS versions of the Matrix screen saver: Tokyo Night (Neon), two Rainbow Spectrums, Thinkpad, Midnight, Blackout, an animated Rainbow and fifteen single colors.
- **The Windows and macOS screen savers' rain:** the same engine, settings and defaults: font, size, characters (Classic, Hexadecimal, Binary, Unicode and four Katakana sets), speed, speed variance, density, trail length, length variance, glyph changes, frame rate, and gliding motion, bright white heads, fading trails, glow and color blending.
- **Customize from the bar:** every text and display setting and the color theme, with a live preview.
- **Bundled font:** Caskaydia Cove Nerd Font Mono, so the rain looks the same whatever fonts you have installed.
- **Light on power:** the background rain stops behind fullscreen windows, under the lock and the screensaver, and while another wallpaper is selected.

## Screenshots

| Tokyo Night | Spectrum | Retro-82 |
|---|---|---|
| ![Rain on Tokyo Night](screenshots/rain-tokyo-night.png) | ![Rain on Spectrum](screenshots/rain-spectrum.png) | ![Rain on Retro-82](screenshots/rain-retro-82.png) |

![The lock screen on Tokyo Night](screenshots/lock-tokyo-night.png)

| | |
|---|---|
| ![The matrix icon in the bar](screenshots/01-bar-icon.png) | The bar icon. Click it for the panel; right-click to start the screensaver. |
| ![The panel](screenshots/02-panel.png) | The panel: a live preview (click it for the full-screen screensaver) and the three switches. |
| ![Customize Text & Display](screenshots/03-panel-text-and-display.png) | **Customize Text & Display**: font, size, characters, speed, density, trails, glyph changes, frame rate and effects. |
| ![Typeface dropdown](screenshots/04-panel-typeface-dropdown.png) | The typeface dropdown, with a search box. |
| ![Unsaved changes](screenshots/05-panel-unsaved-changes.png) | Unsaved changes turn the section's save, undo and reset icons red; the preview shows the draft. |
| ![Color Theme](screenshots/06-panel-color-theme.png) | **Color Theme**: *Omarchy Theme* or one of the 22 color themes, with its colors shown below. |

## Installation

```bash
omarchy plugin add https://github.com/WhiskeyTangoFussell/Omarchy-Matrix-Screens --enable
```

This adds the matrix icon to the right of your bar. Out of the box the screensaver and lock-screen rain are off; switch them on in the panel. The background rain shows while its tile is selected in the background switcher (`Super + Ctrl + Space`), or with the Background switch.

**Requirements:** Omarchy 4 (Quickshell shell, Hyprland; tested on 4.0.5), with `jq`, `hyprctl` and `fontconfig`, all part of Omarchy. ImageMagick (`magick`) draws the background-switcher tiles. Without it the screensaver and lock screen rain still work, but no tiles are drawn, so the background rain needs `background-mode always`. No other plugins are needed.

**The lock screen:** while the plugin is enabled, it *is* your lock screen. It takes the place of Omarchy's built-in lock the same way `omarchy plugin clone omarchy.lock` does, and disabling or removing the plugin brings the built-in lock back. The lock code is Omarchy 4.0.3's own (same PAM password and fingerprint flows) with the rain added; with the lock-screen switch off it looks like the built-in lock. One difference while the lock-screen rain is on: the built-in lock turns the display off 5 seconds after locking (and after each wake), but this one keeps the rain on screen. Power is then up to your idle settings, such as a sleep-after-lock timer. Updates Omarchy makes to its lock reach this copy only when the plugin is updated. If you use another lock plugin, disable it first.

Plugins run as unsandboxed code in your desktop shell, so read the code before enabling one. This one runs nothing at install time and needs no root access.

## Using it

### The switches

| Switch | On | Off |
|---|---|---|
| Background | Selects the theme's rain tile in the background switcher. | Goes back to your previous wallpaper (or the theme's first). |
| Screensaver | The rain starts when Omarchy would start its screensaver, which then stays out of the way. | Omarchy's screensaver runs as usual. |
| Lock Screen | Rain behind the password box. | Omarchy's blurred wallpaper. |

Each theme gets its own rain tile, drawn by the plugin. If the rain is on when you switch themes, the new theme's tile is selected, so it stays on. The screensaver closes on a key press, a click or a mouse movement, and respects Omarchy's own screensaver toggle; the lock still follows at your lock timeout.

### Customizing

The panel has two collapsible sections. Each header has **save**, **undo** and **reset** icons that act on that section only; they turn red while it has unsaved changes. Unsaved changes are dropped when the panel closes.

- **Customize Text & Display**: the Windows and macOS screen savers' settings, with their defaults. Saved in `settings.json` (below) and used for **every theme**; reset returns to the defaults.

  | Setting | Default | |
  |---|---|---|
  | Font | Caskaydia Cove (bundled) | any installed monospace font, or Omarchy's; named fonts are drawn bold |
  | Size | 16 px | 8–48 |
  | Characters | Classic | Classic (printable ASCII), Hexadecimal, Binary, Unicode (world letters and katakana), Katakana, Katakana (Combined), (Enhanced: mirrored too), (Film: mirrored katakana, digits and symbols) |
  | Speed | 4 | 1–10: 3 to 40 rows a second |
  | Speed Variance | +150% | 0–300%: how much faster than the base speed a stream may fall |
  | Density | 4.5 | 1–10: the gap before a column's next stream, 8 s down to 0.15 s on average |
  | Trail Length | 5 | 1–10: 8% to 68% of the screen height |
  | Length Variance | ±50% | 0–100% around the trail length |
  | Glyph Changes | 3 | 0–10: how often characters flip |
  | Frame Rate | 30 fps | 30, 60, 120 or 144; motion follows real time, so this is smoothness only |
  | Gliding Motion | on | the light glides over fixed characters; off moves in whole rows like cmatrix |
  | Bright White Heads | on | the leading glyph in the head color |
  | Fade Trails | on | trails dim toward black |
  | Glow | on | a soft halo around each head |
  | Blend Colors Along Streams | on | multi-color themes sweep through their colors along each stream instead of one color per stream |
- **Color Theme**: pick the rain's colors from the dropdown (it has a search box). Saved in `settings.json` and used for **every theme**. Reset goes back to *Omarchy Theme*.

### Color themes

| Color theme | Colors |
|---|---|
| **Omarchy Theme** (default) | The active Omarchy theme's `colors.toml`: heads in its foreground color, tails in its accent, green and cyan, on the theme's background. It follows you when you switch themes. |
| Tokyo Night (Neon) | Neon pink, purple and blue, built around the Tokyo Night editor theme's accents |
| Rainbow Spectrum (Pastel), (Vivid) | Eight hues from red to magenta, softened toward pastel or at full saturation |
| Thinkpad | TrackPoint pink-red, the logo's deeper red, greys and whites |
| Midnight, Blackout | Barely visible: dark grey, navy, indigo and violet; or near-black greys. Their heads are dimmed too |
| Matrix Green, Emerald, Lime, Mint, Cyan, Ice Blue, Azure, Violet, Magenta, Pink, Red, Orange, Amber, Gold, White | One color |
| Rainbow | The full spectrum across the screen, drifting slowly over time |

All but *Omarchy Theme* are the palettes of the Windows and macOS versions of the Matrix screen saver, with the same names and colors: white heads (dimmed for Midnight and Blackout) on a black background, each hue family light, medium and dark.

**For theme authors:** with *Omarchy Theme*, a theme can ship its own rain colors as extra keys in its `colors.toml` (Omarchy ignores keys it doesn't use). They replace the default foreground/accent/green/cyan mapping:

```toml
matrix_head_color = "#ffffff"
matrix_tail_colors = "#ff1f3d | #ff7a00 | #ffee00 | #00ff4c | #00e5ff | #3d4dff | #ff2bd6"
matrix_background_color = "#0b0b12"   # optional; defaults to the theme background
```

Colors are `#rrggbb` or any name from the theme's `colors.toml` (`accent`, `foreground`, `bright_cyan`, ...). Tail colors are hue families separated by `|`, shades within a family (light to dark) by `,`: up to 24 colors. See [Spectrum](https://github.com/WhiskeyTangoFussell/omarchy-spectrum-theme) for an example.

## Settings

Settings live in the plugin's own file, `~/.config/omarchy/matrix-screens/settings.json`; Omarchy's `shell.json` only holds the plugin's bare entry. The panel writes most of them, and the plugin picks up hand edits as soon as you save (either key style works). Versions before 0.3.0 kept settings in `shell.json`; they're moved over automatically.

| Key | Default | |
|---|---|---|
| `screensaver`, `lock_screen` | `false`, `false` | the switches |
| `color_theme` | `"omarchy"` | `"omarchy"` (the theme's own colors) or a color theme: `tokyoNight`, `rainbowSpectrum`, `rainbowVivid`, `thinkpad`, `midnight`, `blackout`, `matrixGreen`, `emerald`, `lime`, `mint`, `cyan`, `iceBlue`, `azure`, `violet`, `magenta`, `pink`, `red`, `orange`, `amber`, `gold`, `white`, `rainbow` |
| `background` | `"tile"` | `"tile"`: while a rain tile is selected; `"always"`; `"off"` |
| `font_family`, `font_size` | Caskaydia Cove, `16` | `""` = Omarchy's font |
| `glyph_style` | `"classic"` | `classic`, `hex`, `binary`, `unicode`, `katakana`, `mixed`, `katakanaEnhanced`, `katakanaFilm` |
| `speed`, `speed_spread` | `4`, `150` | 1–10; +0–300% |
| `density` | `4.5` | 1–10 |
| `trail_length`, `length_variance` | `5`, `50` | 1–10; ±0–100% |
| `mutation_rate` | `3` | glyph changes, 0–10 |
| `frame_rate` | `30` | `30`, `60`, `120` or `144` |
| `gliding_motion`, `bright_heads`, `fade_trails`, `glow`, `blend_colors` | `true` | the effects |
| `on_battery` | `"slow"` | `"slow"` caps the frame rate at 30, `"pause"` stops, `"ignore"` |
| `background_tile`, `keep_on_theme_switch` | `true` | draw rain tiles; reselect the tile after a theme switch |
| `screensaver_dismiss_on_mouse` | `true` | close the screensaver on mouse movement |
| `opacity`, `backdrop_opacity` | `1.0`, `0.0` | rain opacity; a black scrim behind it |
| `pause_when_covered`, `pause_when_locked` | `true` | stop the background behind fullscreen windows and the lock |

## Command line

```bash
B=~/.config/omarchy/plugins/io.github.whiskeytangofussell.matrixscreens/bin/matrix-screens
$B status
$B background|screensaver|lock on|off|toggle
$B screensaver launch|stop
$B color-theme [<id>|list]   # show, set or list the color theme
$B colors                    # open the panel at Color Theme
```

The shell IPC target is `matrixscreens` (`omarchy-shell matrixscreens status`); the lock keeps Omarchy's `omarchy-shell lock ...` commands.

## Removal

```bash
omarchy plugin remove io.github.whiskeytangofussell.matrixscreens   # Omarchy's lock comes back
rm -f ~/.config/omarchy/backgrounds/*/matrix-screens.png
rm -rf ~/.local/state/matrix-screens ~/.config/omarchy/matrix-screens
```

If a rain tile was your background, pick another one. Disabling the plugin leaves an empty `omarchy.lock` entry in `bar.layout` in `shell.json`; it shows nothing and can be deleted.

## How it works

`rain.js` is the Windows and macOS screen savers' rain engine (settings, characters, stream simulation and color tables) in JS. `MatrixScreen.qml` keeps each cell's glyph and each column's streams as small squares in textures, and a fragment shader works out every pixel's brightness, color and glow on the GPU; `RainView.qml` binds it to the settings. `Service.qml` is the lock screen and hosts `Rain.qml`, which runs the background (bottom layer), the screensaver (overlay layer), the tiles and the IPC. `RainSettings.qml` reads `settings.json` and the theme's colors (`ThemeSource.qml`); `presets.js` holds the color themes. `Panel.qml` is the bar icon. Omarchy keeps lock services out of reach of other plugin code, so the panel keeps its own `RainSettings` and talks to the service only over IPC. `ColorEditor.qml` (with `colors.js`) is the panel's two sections. `bin/matrix-screens` is the command line and draws the tiles.

For the screensaver, the plugin starts the rain when Omarchy's idle service begins the screensaver, and runs a marker process that Omarchy's launcher sees as "already running". Activity ends the idle cycle and closes the rain.

## Development

```bash
node --test tests/     # engine, settings, color theme and panel tests
./build-shaders.sh     # after editing shaders/matrix.frag (needs qt6-shadertools, or QSB=<path to a qsb>)
omarchy plugin validate .
```

Copy the checkout into `~/.config/omarchy/plugins/io.github.whiskeytangofussell.matrixscreens/` (a symlink isn't watched) and run `omarchy-restart-shell`. Preview the lock with `omarchy-shell lock preview`.

## License

GPL-3.0-or-later (see [LICENSE](LICENSE)), as required by the code it's built on:

- The rain engine (`rain.js`) is ported from the author's Matrix screen savers for Windows and macOS. The renderer and settings handling come from [omatrix](https://github.com/0x1ocean/omarchy-omatrix) by 0x1ocean (GPL-3.0).
- `Service.qml` and `LockView.qml` are based on Omarchy's lock plugin (© David Heinemeier Hansson and contributors, MIT).
- The fonts in `fonts/` are Caskaydia Cove Nerd Font Mono from [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) 3.5.1, patched from Microsoft's [Cascadia Code](https://github.com/microsoft/cascadia-code), under the SIL Open Font License 1.1 ([fonts/OFL.txt](fonts/OFL.txt)).
