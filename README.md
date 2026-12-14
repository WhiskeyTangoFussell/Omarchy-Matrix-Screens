# Matrix Screens for Omarchy

Matrix digital rain as your desktop background and screensaver, in your theme's colors or one of 22 color themes. A bar icon switches each one on or off.

![Matrix Screens on Tokyo Night: the rain as the desktop background, with the bar panel open](preview.png)

## Features

- **Background and screensaver**, each switched on or off on its own. Both draw the same rain with the same font, size, speed and colors.
- **Every theme works.** With the *Omarchy Theme* color theme the rain takes the active theme's own colors, and follows you when you switch themes.
- **22 color themes** from the Windows and macOS versions of the Matrix screen saver: Tokyo Night (Neon), two Rainbow Spectrums, Thinkpad, Midnight, Blackout, an animated Rainbow and fifteen single colors.
- **The Windows and macOS screen savers' rain:** the same engine, settings and defaults: font, size, characters (Classic, Hexadecimal, Binary, Unicode and four Katakana sets), speed, speed variance, density, trail length, length variance, glyph changes, frame rate, and gliding motion, bright white heads, fading trails, glow and color blending.
- **Customize from the bar:** every text and display setting and the color theme, with a live preview.
- **Bundled font:** Caskaydia Cove Nerd Font Mono, so the rain looks the same whatever fonts you have installed.
- **Light on power:** the background rain stops while windows cover the screen (tiled windows filling it, or a fullscreen one), under the lock and the screensaver, and while another wallpaper is selected.

## Screenshots

| Tokyo Night | Spectrum | Retro-82 |
|---|---|---|
| ![Rain on Tokyo Night](screenshots/rain-tokyo-night.png) | ![Rain on Spectrum](screenshots/rain-spectrum.png) | ![Rain on Retro-82](screenshots/rain-retro-82.png) |

| | |
|---|---|
| ![The matrix icon in the bar](screenshots/01-bar-icon.png) | The bar icon. Click it for the panel; right-click to start the screensaver. |
| ![The panel](screenshots/02-panel.png) | The panel: a live preview (click it for the full-screen screensaver), the color theme and the two switches. |
| ![Customize Text & Display](screenshots/03-panel-text-and-display.png) | **Customize Text & Display**: font, size, characters, speed, density, trails, glyph changes, frame rate and effects. |
| ![Color theme dropdown](screenshots/06-panel-color-theme.png) | The color theme dropdown under the preview: *Omarchy Theme* or one of the 22 color themes. |

## Installation

```bash
omarchy plugin add https://github.com/WhiskeyTangoFussell/Omarchy-Matrix-Screens --enable
```

This adds the matrix icon to the right of your bar. Out of the box the screensaver rain is off; switch it on in the panel. The background rain shows while its tile is selected in the background switcher (`Super + Ctrl + Space`), or with the Background switch.

**Requirements:** Omarchy 4 (Quickshell shell, Hyprland; tested on 4.0.5), with `jq`, `hyprctl` and `fontconfig`, all part of Omarchy. ImageMagick (`magick`) draws the background-switcher tiles. Without it the screensaver rain still works, but no tiles are drawn, so the background rain needs `background-mode always`. No other plugins are needed.

**The lock screen** is Omarchy's own. Versions before this one replaced it; if no lock screen is enabled when the plugin starts, it switches Omarchy's lock back on.

Plugins run as unsandboxed code in your desktop shell, so read the code before enabling one. This one runs nothing at install time and needs no root access.

## Using it

### The switches

| Switch | On | Off |
|---|---|---|
| Background | Selects the theme's rain tile in the background switcher. | Goes back to your previous wallpaper (or the theme's first). |
| Screensaver | The rain starts when Omarchy would start its screensaver, which then stays out of the way. | Omarchy's screensaver runs as usual. |

Each theme gets its own rain tile, drawn by the plugin. The Background switch stays as you left it when you switch themes: on selects the new theme's tile, off keeps the new theme's own wallpaper. The screensaver closes on a key press, a click or a mouse movement, and respects Omarchy's own screensaver toggle; the lock still follows at your lock timeout.

### Customizing

Under the preview is the color theme dropdown; below the switches is the collapsible **Customize Text & Display** section. Changes are saved as you make them (sliders when you let go), and the preview shows them straight away.

- **Customize Text & Display**: the Windows and macOS screen savers' settings, with their defaults. Saved in `settings.json` (below) and used for **every theme**.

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
- **Color theme**: pick the rain's colors from the dropdown under the preview. Saved in `settings.json` and used for **every theme**. *Omarchy Theme* is the default.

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
| `background_on`, `screensaver` | as left, `false` | the switches; `background_on` is kept across theme switches |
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
| `background_tile` | `true` | draw rain tiles |
| `screensaver_dismiss_on_mouse` | `true` | close the screensaver on mouse movement |
| `opacity`, `backdrop_opacity` | `1.0`, `0.0` | rain opacity; a black scrim behind it |
| `pause_when_covered`, `pause_when_locked` | `true` | stop the background while windows cover the screen (95% of it, so gaps don't count) and under the lock |

## Command line

```bash
B=~/.config/omarchy/plugins/io.github.whiskeytangofussell.matrixscreens/bin/matrix-screens
$B status
$B background|screensaver on|off|toggle
$B screensaver launch|stop
$B color-theme [<id>|list]   # show, set or list the color theme
$B colors                    # open the panel's color theme list
```

The shell IPC target is `matrixscreens` (`omarchy-shell matrixscreens status`).

## Removal

```bash
omarchy plugin remove io.github.whiskeytangofussell.matrixscreens
rm -f ~/.config/omarchy/backgrounds/*/matrix-screens.png
rm -rf ~/.local/state/matrix-screens ~/.config/omarchy/matrix-screens
```

If a rain tile was your background, pick another one.

## How it works

`rain.js` is the Windows and macOS screen savers' rain engine (settings, characters, stream simulation and color tables) in JS. `MatrixScreen.qml` sends each stream to the GPU once, when it starts (where its head is and how fast it falls), and a fragment shader moves the heads and works out every pixel's glyph, brightness, color and glow, so the CPU's share per frame is just the simulation; `RainView.qml` binds it to the settings. `Service.qml` hosts `Rain.qml`, which runs the background (bottom layer), the screensaver (overlay layer), the tiles and the IPC. `RainSettings.qml` reads `settings.json` and the theme's colors (`ThemeSource.qml`); `presets.js` holds the color themes. `Panel.qml` is the bar icon. The panel keeps its own `RainSettings` and talks to the service over IPC. `coverage.js` decides when windows cover a monitor. `ColorEditor.qml` (with `colors.js`) is the panel's Customize Text & Display section. `bin/matrix-screens` is the command line and draws the tiles.

For the screensaver, the plugin starts the rain when Omarchy's idle service begins the screensaver, and runs a marker process that Omarchy's launcher sees as "already running". Activity ends the idle cycle and closes the rain.

## Development

```bash
node --test tests/     # engine, settings, color theme, coverage and panel tests
./build-shaders.sh     # after editing shaders/matrix.frag (needs qt6-shadertools, or QSB=<path to a qsb>)
omarchy plugin validate .
```

Copy the checkout into `~/.config/omarchy/plugins/io.github.whiskeytangofussell.matrixscreens/` (a symlink isn't watched) and run `omarchy-restart-shell`.

## License

GPL-3.0-or-later (see [LICENSE](LICENSE)), as required by the code it's built on:

- The rain engine (`rain.js`) is ported from the author's Matrix screen savers for Windows and macOS. The renderer and settings handling come from [omatrix](https://github.com/0x1ocean/omarchy-omatrix) by 0x1ocean (GPL-3.0).
- The fonts in `fonts/` are Caskaydia Cove Nerd Font Mono from [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) 3.5.1, patched from Microsoft's [Cascadia Code](https://github.com/microsoft/cascadia-code), under the SIL Open Font License 1.1 ([fonts/OFL.txt](fonts/OFL.txt)).
