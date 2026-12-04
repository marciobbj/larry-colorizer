-- Color parsing, conversion, and CSS3 named colors for larry-colorizer
-- Inspired by norcalli/nvim-colorizer.lua

local M = {}

-- Standard W3C CSS3 named colors
M.CSS_NAMES = {
  aliceblue = "#f0f8ff", antiquewhite = "#faebd7", aqua = "#00ffff", aquamarine = "#7fffd4",
  azure = "#f0ffff", beige = "#f5f5dc", bisque = "#ffe4c4", black = "#000000",
  blanchedalmond = "#ffebcd", blue = "#0000ff", blueviolet = "#8a2be2", brown = "#a52a2a",
  burlywood = "#deb887", cadetblue = "#5f9ea0", chartreuse = "#7fff00", chocolate = "#d2691e",
  coral = "#ff7f50", cornflowerblue = "#6495ed", cornsilk = "#fff8dc", crimson = "#dc143c",
  cyan = "#00ffff", darkblue = "#00008b", darkcyan = "#008b8b", darkgoldenrod = "#b8860b",
  darkgray = "#a9a9a9", darkgreen = "#006400", darkgrey = "#a9a9a9", darkkhaki = "#bdb76b",
  darkmagenta = "#8b008b", darkolivegreen = "#556b2f", darkorange = "#ff8c00", darkorchid = "#9932cc",
  darkred = "#8b0000", darksalmon = "#e9967a", darkseagreen = "#8fbc8f", darkslateblue = "#483d8b",
  darkslategray = "#2f4f4f", darkslategrey = "#2f4f4f", darkturquoise = "#00ced1", darkviolet = "#9400d3",
  deeppink = "#ff1493", deepskyblue = "#00bfff", dimgray = "#696969", dimgrey = "#696969",
  dodgerblue = "#1e90ff", firebrick = "#b22222", floralwhite = "#fffaf0", forestgreen = "#228b22",
  fuchsia = "#ff00ff", gainsboro = "#dcdcdc", ghostwhite = "#f8f8ff", gold = "#ffd700",
  goldenrod = "#daa520", gray = "#808080", green = "#008000", greenyellow = "#adff2f",
  grey = "#808080", honeydew = "#f0fff0", hotpink = "#ff69b4", indianred = "#cd5c5c",
  indigo = "#4b0082", ivory = "#fffff0", khaki = "#f0e68c", lavender = "#e6e6fa",
  lavenderblush = "#fff0f5", lawngreen = "#7cfc00", lemonchiffon = "#fffacd", lightblue = "#add8e6",
  lightcoral = "#f08080", lightcyan = "#e0ffff", lightgoldenrodyellow = "#fafad2", lightgray = "#d3d3d3",
  lightgreen = "#90ee90", lightgrey = "#d3d3d3", lightpink = "#ffb6c1", lightsalmon = "#ffa07a",
  lightseagreen = "#20b2aa", lightskyblue = "#87cefa", lightslategray = "#778899", lightslategrey = "#778899",
  lightsteelblue = "#b0c4de", lightyellow = "#ffffe0", lime = "#00ff00", limegreen = "#32cd32",
  linen = "#faf0e6", magenta = "#ff00ff", maroon = "#800000", mediumaquamarine = "#66cdaa",
  mediumblue = "#0000cd", mediumorchid = "#ba55d3", mediumpurple = "#9370db", mediumseagreen = "#3cb371",
  mediumslateblue = "#7b68ee", mediumspringgreen = "#00fa9a", mediumturquoise = "#48d1cc",
  mediumvioletred = "#c71585", midnightblue = "#191970", mintcream = "#f5fffa", mistyrose = "#ffe4e1",
  moccasin = "#ffe4b5", navajowhite = "#ffdead", navy = "#000080", oldlace = "#fdf5e6",
  olive = "#808000", olivedrab = "#6b8e23", orange = "#ffa500", orangered = "#ff4500",
  orchid = "#da70d6", palegoldenrod = "#eee8aa", palegreen = "#98fb98", paleturquoise = "#afeeee",
  palevioletred = "#db7093", papayawhip = "#ffefd5", peachpuff = "#ffdab9", peru = "#cd853f",
  pink = "#ffc0cb", plum = "#dda0dd", powderblue = "#b0e0e6", purple = "#800080",
  rebeccapurple = "#663399", red = "#ff0000", rosybrown = "#bc8f8f", royalblue = "#4169e1",
  saddlebrown = "#8b4513", salmon = "#fa8072", sandybrown = "#f4a460", seagreen = "#2e8b57",
  seashell = "#fff5ee", sienna = "#a0522d", silver = "#c0c0c0", skyblue = "#87ceeb",
  slateblue = "#6a5acd", slategray = "#708090", slategrey = "#708090", snow = "#fffafa",
  springgreen = "#00ff7f", steelblue = "#4682b4", tan = "#d2b48c", teal = "#008080",
  thistle = "#d8bfd8", tomato = "#ff6347", turquoise = "#40e0d0", violet = "#ee82ee",
  wheat = "#f5deb3", white = "#ffffff", whitesmoke = "#f5f5f5", yellow = "#ffff00",
  yellowgreen = "#9acd32",
}

local function clamp(v, lo, hi)
  if v < lo then return lo end
  if v > hi then return hi end
  return v
end

local function round(v)
  return math.floor(v + 0.5)
end

function M.rgb_to_hex(r, g, b)
  return string.format("#%02x%02x%02x",
    clamp(round(r), 0, 255),
    clamp(round(g), 0, 255),
    clamp(round(b), 0, 255))
end

function M.hex_to_rgb(hex)
  local clean = hex:gsub("^#", "")
  if #clean == 3 then
    local r = tonumber(clean:sub(1, 1) .. clean:sub(1, 1), 16)
    local g = tonumber(clean:sub(2, 2) .. clean:sub(2, 2), 16)
    local b = tonumber(clean:sub(3, 3) .. clean:sub(3, 3), 16)
    return r, g, b, 1.0
  elseif #clean == 6 then
    local r = tonumber(clean:sub(1, 2), 16)
    local g = tonumber(clean:sub(3, 4), 16)
    local b = tonumber(clean:sub(5, 6), 16)
    return r, g, b, 1.0
  elseif #clean == 8 then
    local r = tonumber(clean:sub(1, 2), 16)
    local g = tonumber(clean:sub(3, 4), 16)
    local b = tonumber(clean:sub(5, 6), 16)
    local a = tonumber(clean:sub(7, 8), 16)
    if r and g and b and a then
      return r, g, b, a / 255.0
    end
  end
  return nil
end

-- Parse 0xAARRGGBB / AARRGGBB (alpha first, e.g. Dart/Flutter/Android Color(0xFF0A0E17))
function M.aarrggbb_to_rgb(hex)
  local clean = hex:gsub("^0[xX]", ""):gsub("^#", "")
  if #clean == 8 then
    local a = tonumber(clean:sub(1, 2), 16)
    local r = tonumber(clean:sub(3, 4), 16)
    local g = tonumber(clean:sub(5, 6), 16)
    local b = tonumber(clean:sub(7, 8), 16)
    if a and r and g and b then
      return r, g, b, a / 255.0
    end
  end
  return nil
end

-- Blend RGBA over an opaque background RGB so translucent colors render accurately in terminals.
function M.blend_alpha(r, g, b, a, bg_r, bg_g, bg_b)
  a = clamp(a or 1.0, 0.0, 1.0)
  if a >= 0.999 then
    return r, g, b
  end
  return
    r * a + bg_r * (1 - a),
    g * a + bg_g * (1 - a),
    b * a + bg_b * (1 - a)
end

-- Convert HSL (h: 0..360, s: 0..100, l: 0..100) to RGB (0..255).
function M.hsl_to_rgb(h, s, l)
  h = (h % 360) / 360.0
  s = clamp(s, 0, 100) / 100.0
  l = clamp(l, 0, 100) / 100.0

  if s == 0 then
    local v = l * 255
    return v, v, v
  end

  local function hue2rgb(p, q, t)
    if t < 0 then t = t + 1 end
    if t > 1 then t = t - 1 end
    if t < 1 / 6 then return p + (q - p) * 6 * t end
    if t < 1 / 2 then return q end
    if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
    return p
  end

  local q = l < 0.5 and (l * (1 + s)) or (l + s - l * s)
  local p = 2 * l - q
  return
    hue2rgb(p, q, h + 1 / 3) * 255,
    hue2rgb(p, q, h) * 255,
    hue2rgb(p, q, h - 1 / 3) * 255
end

-- Perceived luminance (YIQ/WCAG-inspired) to pick readable black or white foreground text.
function M.contrast_fg(r, g, b)
  local brightness = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
  if brightness > 0.55 then
    return "#000000"
  end
  return "#ffffff"
end

-- Parse a channel value: "255" -> 255, "50%" -> 127.5
function M.parse_rgb_channel(tok)
  local pct = tok:match("^([%d%.]+)%%$")
  if pct then
    local n = tonumber(pct)
    if n then return clamp(n, 0, 100) * 2.55 end
    return nil
  end
  local n = tonumber(tok)
  if n then return clamp(n, 0, 255) end
  return nil
end

function M.parse_alpha(tok)
  if not tok or tok == "" then
    return 1.0
  end
  local pct = tok:match("^([%d%.]+)%%$")
  if pct then
    local n = tonumber(pct)
    if n then return clamp(n / 100.0, 0, 1) end
    return nil
  end
  local n = tonumber(tok)
  if n then return clamp(n, 0, 1) end
  return nil
end

-- Convert a 1-based UTF-8 byte index in `s` to a 1-based Unicode rune column.
function M.byte_to_rune_col(s, byte_idx)
  local col = 1
  for i = 1, byte_idx - 1 do
    local b = string.byte(s, i)
    if not b then break end
    -- Count UTF-8 leading bytes (ignore continuation bytes 0x80..0xBF)
    if b < 0x80 or b >= 0xC0 then
      col = col + 1
    end
  end
  return col
end

function M.is_word_char(ch)
  if not ch or ch == "" then return false end
  return ch:match("[%w_%-]") ~= nil
end

function M.is_hex_boundary(line, s, e)
  if s > 1 then
    local prev = line:sub(s - 1, s - 1)
    if prev:match("[%w_]") then
      return false
    end
  end
  if e < #line then
    local nxt = line:sub(e + 1, e + 1)
    if nxt:match("[%w_]") then
      return false
    end
  end
  return true
end

return M
