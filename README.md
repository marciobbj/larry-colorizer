# colorizer (Larry Plugin)

Inline color highlighter for Larry, inspired by [norcalli/nvim-colorizer.lua](https://github.com/norcalli/nvim-colorizer.lua).

## Supported Formats
- `#RGB` (e.g. `#f0a`)
- `#RRGGBB` (e.g. `#ff5555`, `#a6e3a1`)
- `#RRGGBBAA` (alpha-blended against the active theme background)
- `0xAARRGGBB` (Dart/Flutter/Android, e.g. `Color(0xFF0A0E17)` or standalone in `.dart`/`.kt`/`.java`) and `Color(0xRRGGBB)`
- `rgb(r, g, b)` / `rgba(r, g, b, a)` (integers, percentages, comma or CSS4 space/slash syntax)
- `Color.fromARGB(a, r, g, b)` / `Color.fromRGBO(r, g, b, o)` (Flutter/Dart)
- `hsl(h, s%, l%)` / `hsla(h, s%, l%, a)`
- CSS3 named colors (`cornflowerblue`, `tomato`, `rebeccapurple`, etc. — enabled automatically on CSS/SCSS/HTML/SVG/XML/JSON/TOML/YAML files)

## Commands & Keymaps
- `Alt+C` — `Colorizer: Toggle for Current Buffer`
- Command Palette (`Alt+P` / `F1`):
  - `Colorizer: Switch Mode (background / foreground)`
  - `Colorizer: Toggle CSS Named Colors (all filetypes)`
  - `Colorizer: Toggle Gutter Color Swatches`
  - `Colorizer: List Colors in Current File`

## Configuration (`~/.config/larry/config.json`)

```json
{
  "plugins": {
    "settings": {
      "colorizer": {
        "mode": "background",
        "RGB": true,
        "RRGGBB": true,
        "RRGGBBAA": true,
        "AARRGGBB": true,
        "AARRGGBB_everywhere": false,
        "rgb_fn": true,
        "hsl_fn": true,
        "names": true,
        "names_only_style_files": true,
        "gutter": false
      }
    }
  }
}
```
