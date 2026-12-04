-- larry-colorizer: high-performance inline color highlighter for Larry
-- Based on norcalli/nvim-colorizer.lua
--
-- Features:
--   • Highlights #RGB, #RRGGBB, #RRGGBBAA, 0xAARRGGBB (Flutter/Dart/Android), rgb()/rgba(),
--     Color.fromARGB()/Color.fromRGBO(), hsl()/hsla(), and CSS3 color names
--   • Modes: "background" (contrasting fg/bg block) or "foreground" (colored text)
--   • Optional gutter color swatches
--   • Live updates on open, edit, tab switch, save, and theme change
--   • Commands: Toggle (Alt+C), Cycle Mode, Toggle CSS Names, Toggle Gutter, List Colors Picker

local colors = require("colors")

larry.plugin({
  name = "colorizer",
  version = "1.1.0",
  description = "Inline color highlighter (#RGB, #RRGGBB, #RRGGBBAA, 0xAARRGGBB, rgb(), hsl(), CSS names)",
  author = "Larry",
})

local user_cfg = larry.config("colorizer")

local NAMESPACE = "colorizer"
local MAX_SCAN_LINES = user_cfg.max_lines or 4000

local state = {
  enabled = (user_cfg.enabled ~= false),
  mode = user_cfg.mode or "background",       -- "background" | "foreground"
  rgb_hex = (user_cfg.RGB ~= false),          -- #RGB
  rrggbb_hex = (user_cfg.RRGGBB ~= false),    -- #RRGGBB
  rrggbbaa_hex = (user_cfg.RRGGBBAA ~= false),-- #RRGGBBAA
  aarrggbb_hex = (user_cfg.AARRGGBB ~= false),-- 0xAARRGGBB (Flutter/Dart/Android)
  aarrggbb_everywhere = (user_cfg.AARRGGBB_everywhere == true),
  rgb_fn = (user_cfg.rgb_fn ~= false),        -- rgb(...) / rgba(...) / Color.fromARGB / Color.fromRGBO
  hsl_fn = (user_cfg.hsl_fn ~= false),        -- hsl(...) / hsla(...)
  names = (user_cfg.names ~= false),          -- CSS3 named colors
  names_only_style_files = (user_cfg.names_only_style_files ~= false),
  gutter = (user_cfg.gutter == true),         -- optional gutter swatch "■"
  disabled_buffers = {},                      -- absPath -> true
  last_matches = {},                          -- absPath -> { {line, col, token, hex}, ... }
}

local STYLE_FILETYPES = {
  css = true, scss = true, html = true, xml = true, svg = true,
  toml = true, json = true, yaml = true, conf = true, ini = true,
}

local ARGB_HEX_FILETYPES = {
  dart = true, kt = true, kts = true, java = true,
}

local function active_bg_rgb()
  local pal = larry.ui.palette()
  if pal and pal.background and pal.background:sub(1, 1) == "#" then
    local r, g, b = colors.hex_to_rgb(pal.background)
    if r then
      return r, g, b
    end
  end
  return 30, 30, 46
end

local function parse_rgb_fn(args_str)
  -- Support both comma-separated `255, 128, 0, 0.5` and space/slash `255 128 0 / 50%`
  local normalized = args_str:gsub("/", " "):gsub(",", " ")
  local toks = {}
  for tok in normalized:gmatch("%S+") do
    table.insert(toks, tok)
  end
  if #toks < 3 or #toks > 4 then
    return nil
  end
  local r = colors.parse_rgb_channel(toks[1])
  local g = colors.parse_rgb_channel(toks[2])
  local b = colors.parse_rgb_channel(toks[3])
  local a = (#toks == 4) and colors.parse_alpha(toks[4]) or 1.0
  if not (r and g and b and a) then
    return nil
  end
  return r, g, b, a
end

local function parse_byte_channel(tok)
  local n = tonumber(tok)
  if n and n >= 0 and n <= 255 then
    return n
  end
  return nil
end

local function parse_argb_fn(args_str)
  local normalized = args_str:gsub(",", " ")
  local toks = {}
  for tok in normalized:gmatch("%S+") do
    table.insert(toks, tok)
  end
  if #toks ~= 4 then
    return nil
  end
  local a = parse_byte_channel(toks[1])
  local r = parse_byte_channel(toks[2])
  local g = parse_byte_channel(toks[3])
  local b = parse_byte_channel(toks[4])
  if not (a and r and g and b) then
    return nil
  end
  return r, g, b, a / 255.0
end

local function parse_rgbo_fn(args_str)
  local normalized = args_str:gsub(",", " ")
  local toks = {}
  for tok in normalized:gmatch("%S+") do
    table.insert(toks, tok)
  end
  if #toks ~= 4 then
    return nil
  end
  local r = parse_byte_channel(toks[1])
  local g = parse_byte_channel(toks[2])
  local b = parse_byte_channel(toks[3])
  local o = colors.parse_alpha(toks[4])
  if not (r and g and b and o) then
    return nil
  end
  return r, g, b, o
end

local function parse_hsl_fn(args_str)
  local normalized = args_str:gsub("/", " "):gsub(",", " ")
  local toks = {}
  for tok in normalized:gmatch("%S+") do
    table.insert(toks, tok)
  end
  if #toks < 3 or #toks > 4 then
    return nil
  end
  local h_str = toks[1]:gsub("deg$", "")
  local s_str = toks[2]:match("^([%d%.]+)%%$")
  local l_str = toks[3]:match("^([%d%.]+)%%$")
  local h = tonumber(h_str)
  local s = tonumber(s_str or "")
  local l = tonumber(l_str or "")
  local a = (#toks == 4) and colors.parse_alpha(toks[4]) or 1.0
  if not (h and s and l and a) then
    return nil
  end
  local r, g, b = colors.hsl_to_rgb(h, s, l)
  return r, g, b, a
end

local function make_highlight(line_num, start_col, end_col, r, g, b)
  local hex = colors.rgb_to_hex(r, g, b)
  if state.mode == "foreground" then
    return {
      line = line_num,
      col = start_col,
      end_col = end_col,
      fg = hex,
      bold = true,
      priority = 20,
    }, hex
  end
  return {
    line = line_num,
    col = start_col,
    end_col = end_col,
    fg = colors.contrast_fg(r, g, b),
    bg = hex,
    priority = 20,
  }, hex
end

local function scan_line(line_num, line, allow_names, allow_argb_hex, bg_r, bg_g, bg_b, out_hl, out_matches, gutter_by_line)
  local len = #line
  if len < 3 then
    return
  end

  local occupied = {}
  local function mark_occupied(s, e)
    for idx = s, e do
      occupied[idx] = true
    end
  end
  local function is_occupied(s, e)
    for idx = s, e do
      if occupied[idx] then return true end
    end
    return false
  end

  local function record(s, e, r, g, b, a)
    local br, bg, bb = colors.blend_alpha(r, g, b, a, bg_r, bg_g, bg_b)
    local start_col = colors.byte_to_rune_col(line, s)
    local end_col = colors.byte_to_rune_col(line, e + 1)
    local hl, hex = make_highlight(line_num, start_col, end_col, br, bg, bb)
    table.insert(out_hl, hl)
    table.insert(out_matches, {
      line = line_num,
      col = start_col,
      token = line:sub(s, e),
      hex = hex,
    })
    if state.gutter and not gutter_by_line[line_num] then
      gutter_by_line[line_num] = {
        line = line_num,
        text = "■",
        color = hex,
        priority = 15,
      }
    end
    mark_occupied(s, e)
  end

  -- 1. Hex literals: #RRGGBBAA, #RRGGBB, #RGB
  local pos = 1
  while pos <= len do
    local s, e, hex_body = line:find("#(%x+)", pos)
    if not s then break end
    local hlen = #hex_body
    if colors.is_hex_boundary(line, s, e) then
      local allowed =
        (hlen == 8 and state.rrggbbaa_hex) or
        (hlen == 6 and state.rrggbb_hex) or
        (hlen == 3 and state.rgb_hex)
      if allowed then
        local r, g, b, a = colors.hex_to_rgb(hex_body)
        if r then
          record(s, e, r, g, b, a)
        end
      end
    end
    pos = e + 1
  end

  -- 1b. 0xAARRGGBB (Flutter/Dart/Android) and Color(0xRRGGBB)
  if state.aarrggbb_hex then
    pos = 1
    while pos <= len do
      local s, e, hex_body = line:find("0[xX](%x+)", pos)
      if not s then break end
      if not is_occupied(s, e) and colors.is_hex_boundary(line, s, e) then
        local hlen = #hex_body
        local before = line:sub(1, s - 1):lower()
        local in_color_call = before:match("color%s*%(%s*$") ~= nil
        if hlen == 8 and (allow_argb_hex or in_color_call) then
          local r, g, b, a = colors.aarrggbb_to_rgb(hex_body)
          if r then
            record(s, e, r, g, b, a)
          end
        elseif hlen == 6 and in_color_call then
          local r, g, b, a = colors.hex_to_rgb(hex_body)
          if r then
            record(s, e, r, g, b, a)
          end
        end
      end
      pos = e + 1
    end
  end

  -- 2. rgb(...) / rgba(...) and Flutter Color.fromARGB(...) / Color.fromRGBO(...)
  if state.rgb_fn then
    local lower = line:lower()
    pos = 1
    while pos <= len do
      local s, e, args_str = lower:find("rgba?%s*%(([^%)]+)%)", pos)
      if not s then break end
      if not is_occupied(s, e) and (s == 1 or not colors.is_word_char(lower:sub(s - 1, s - 1))) then
        local r, g, b, a = parse_rgb_fn(args_str)
        if r then
          record(s, e, r, g, b, a)
        end
      end
      pos = e + 1
    end

    pos = 1
    while pos <= len do
      local s, e, args_str = lower:find("color%.fromargb%s*%(([^%)]+)%)", pos)
      if not s then break end
      if not is_occupied(s, e) and (s == 1 or not colors.is_word_char(lower:sub(s - 1, s - 1))) then
        local r, g, b, a = parse_argb_fn(args_str)
        if r then
          record(s, e, r, g, b, a)
        end
      end
      pos = e + 1
    end

    pos = 1
    while pos <= len do
      local s, e, args_str = lower:find("color%.fromrgbo%s*%(([^%)]+)%)", pos)
      if not s then break end
      if not is_occupied(s, e) and (s == 1 or not colors.is_word_char(lower:sub(s - 1, s - 1))) then
        local r, g, b, a = parse_rgbo_fn(args_str)
        if r then
          record(s, e, r, g, b, a)
        end
      end
      pos = e + 1
    end
  end

  -- 3. hsl(...) / hsla(...)
  if state.hsl_fn then
    local lower = line:lower()
    pos = 1
    while pos <= len do
      local s, e, args_str = lower:find("hsla?%s*%(([^%)]+)%)", pos)
      if not s then break end
      if not is_occupied(s, e) and (s == 1 or not colors.is_word_char(lower:sub(s - 1, s - 1))) then
        local r, g, b, a = parse_hsl_fn(args_str)
        if r then
          record(s, e, r, g, b, a)
        end
      end
      pos = e + 1
    end
  end

  -- 4. CSS3 named colors
  if allow_names then
    pos = 1
    while pos <= len do
      local s, e = line:find("%a+", pos)
      if not s then break end
      if not is_occupied(s, e) then
        local prev_ch = (s > 1) and line:sub(s - 1, s - 1) or ""
        local next_ch = (e < len) and line:sub(e + 1, e + 1) or ""
        if not colors.is_word_char(prev_ch) and not colors.is_word_char(next_ch) then
          local word = line:sub(s, e):lower()
          local hex = colors.CSS_NAMES[word]
          if hex then
            local r, g, b = colors.hex_to_rgb(hex)
            if r then
              record(s, e, r, g, b, 1.0)
            end
          end
        end
      end
      pos = e + 1
    end
  end
end

local function clear_buffer(path)
  if path and path ~= "" then
    larry.highlights.clear(path, NAMESPACE)
    larry.gutter.clear(path, NAMESPACE)
    state.last_matches[path] = nil
  end
  larry.ui.clear_badge(NAMESPACE)
end

local function refresh_current_buffer()
  local path = larry.buf.filepath()
  if path == "" then
    larry.ui.clear_badge(NAMESPACE)
    return
  end

  if not state.enabled or state.disabled_buffers[path] then
    clear_buffer(path)
    return
  end

  local lines = larry.buf.lines()
  local limit = #lines
  if limit > MAX_SCAN_LINES then
    limit = MAX_SCAN_LINES
  end

  local ft = larry.buf.filetype()
  local allow_names = state.names and (not state.names_only_style_files or STYLE_FILETYPES[ft] == true)
  local allow_argb_hex = state.aarrggbb_everywhere or (ARGB_HEX_FILETYPES[ft] == true)
  local bg_r, bg_g, bg_b = active_bg_rgb()

  local highlights = {}
  local matches = {}
  local gutter_by_line = {}

  for i = 1, limit do
    scan_line(i, lines[i], allow_names, allow_argb_hex, bg_r, bg_g, bg_b, highlights, matches, gutter_by_line)
  end

  larry.highlights.set(path, NAMESPACE, highlights)

  if state.gutter then
    local signs = {}
    for _, sign in pairs(gutter_by_line) do
      table.insert(signs, sign)
    end
    larry.gutter.set(path, NAMESPACE, signs)
  else
    larry.gutter.clear(path, NAMESPACE)
  end

  state.last_matches[path] = matches

  if #matches > 0 then
    local label = (#matches == 1) and "1 color" or (tostring(#matches) .. " colors")
    larry.ui.set_badge(NAMESPACE, label, "magenta", 15)
  else
    larry.ui.clear_badge(NAMESPACE)
  end
end

-- Lifecycle hooks
larry.on("init", refresh_current_buffer)
larry.on("file_open", refresh_current_buffer)
larry.on("buffer_change", refresh_current_buffer)
larry.on("tab_switch", refresh_current_buffer)
larry.on("after_save", refresh_current_buffer)
larry.on("theme_change", refresh_current_buffer)

-- Commands & Keymaps
larry.cmd.register("colorizer.toggle", {
  title = "Colorizer: Toggle for Current Buffer",
  category = "Colorizer",
  key = "alt+c",
}, function()
  local path = larry.buf.filepath()
  if path == "" then
    state.enabled = not state.enabled
    larry.ui.set_status("Colorizer: " .. (state.enabled and "ON" or "OFF"))
    return
  end
  if state.disabled_buffers[path] then
    state.disabled_buffers[path] = nil
    state.enabled = true
    refresh_current_buffer()
    larry.ui.set_status("Colorizer: ON (" .. state.mode .. ")")
  else
    state.disabled_buffers[path] = true
    clear_buffer(path)
    larry.ui.set_status("Colorizer: OFF for buffer")
  end
end)

larry.cmd.register("colorizer.cycle_mode", {
  title = "Colorizer: Switch Mode (background / foreground)",
  category = "Colorizer",
}, function()
  if state.mode == "background" then
    state.mode = "foreground"
  else
    state.mode = "background"
  end
  refresh_current_buffer()
  larry.ui.set_status("Colorizer mode: " .. state.mode)
end)

larry.cmd.register("colorizer.toggle_names", {
  title = "Colorizer: Toggle CSS Named Colors (all filetypes)",
  category = "Colorizer",
}, function()
  if not state.names then
    state.names = true
    state.names_only_style_files = false
  elseif state.names_only_style_files then
    state.names_only_style_files = false
  else
    state.names = false
  end
  refresh_current_buffer()
  local desc = not state.names and "OFF" or (state.names_only_style_files and "style files" or "ALL files")
  larry.ui.set_status("Colorizer CSS names: " .. desc)
end)

larry.cmd.register("colorizer.toggle_gutter", {
  title = "Colorizer: Toggle Gutter Color Swatches",
  category = "Colorizer",
}, function()
  state.gutter = not state.gutter
  refresh_current_buffer()
  larry.ui.set_status("Colorizer gutter swatches: " .. (state.gutter and "ON" or "OFF"))
end)

larry.cmd.register("colorizer.list", {
  title = "Colorizer: List Colors in Current File",
  category = "Colorizer",
}, function()
  refresh_current_buffer()
  local path = larry.buf.filepath()
  local matches = state.last_matches[path] or {}
  if #matches == 0 then
    larry.ui.set_status("Colorizer: no colors found in file")
    return
  end
  local items = {}
  for i, m in ipairs(matches) do
    table.insert(items, {
      id = tostring(i),
      label = m.token,
      detail = string.format("%s  L%d:%d", m.hex, m.line, m.col),
      path = path,
      line = m.line,
      col = m.col,
    })
  end
  larry.ui.show_picker("Colors in File", items, function(chosen)
    larry.cursor.set(chosen.line, chosen.col)
    larry.ui.set_status("Color: " .. chosen.label .. " (" .. chosen.detail .. ")")
  end)
end)
