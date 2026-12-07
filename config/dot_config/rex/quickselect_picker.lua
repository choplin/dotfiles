-- Find links in a Rex pane and render the keyboard hints.
local TERMINAL = "com.superlogical.terminal"
local HINT_KEYS = "asdfghjklqwertyuiopzxcvbnm"
local URL_CHARS = "^[A-Za-z0-9%._~:/?#%[%]@!$&'()*+,;=%%-]+"
local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local PATH_SEPARATORS = "（）［］｛｝〈〉《》「」『』【】、。！，；：？　"
local DIM, MATCH, HINT = "\27[0;2;90m", "\27[0;33m", "\27[0;1;30;46m"

local function call(method, args)
  local result, err = rex.block.call(TERMINAL, method, args)
  if result == nil then error(err, 0) end
  return result
end

-- Read only the end of the output, because scrollback can be tens of megabytes.
local function read_screen(block_id, size)
  local first = call("format", { block_id = block_id, format = "text", max_bytes = 65536 })
  local text = first.content
  if first.id ~= nil then
    -- Allow several bytes per cell, since one character can take four or more.
    local offset = math.max(0, first.total - size.rows * (size.columns * 8 + 1))
    text = ""
    repeat
      local part = call("blob_read", { block_id = block_id, id = first.id, offset = offset, max_bytes = 983040 })
      text, offset = text .. part.data, offset + #part.data
    until part.eof or #part.data == 0
  end
  local lines, rows = {}, {}
  for line in (text:gsub("\r", ""):gsub("\n$", "") .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = line:gsub(" +$", "")
  end
  for i = math.max(1, #lines - size.rows + 1), #lines do rows[#rows + 1] = lines[i] end
  return rows
end

local function display_width(text)
  local width = 0
  for char in text:gmatch(UTF8_CHAR) do
    local lead, b2, b3, b4 = char:byte(1, 4)
    local code = lead
    if lead >= 240 then code = (lead - 240) * 0x40000 + (b2 - 128) * 0x1000
      + (b3 - 128) * 64 + b4 - 128
    elseif lead >= 224 then code = (lead - 224) * 4096 + (b2 - 128) * 64 + (b3 - 128)
    elseif lead >= 194 then code = (lead - 192) * 64 + (b2 - 128) end
    if (code >= 0x300 and code <= 0x36F) or (code >= 0x200B and code <= 0x200F)
      or (code >= 0xFE00 and code <= 0xFE0F) then
      width = width + 0
    elseif (code >= 0x1100 and code <= 0x115F) or (code >= 0x2E80 and code <= 0xA4CF)
      or (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0xF900 and code <= 0xFAFF)
      or (code >= 0xFE30 and code <= 0xFE6F) or (code >= 0xFF00 and code <= 0xFF60)
      or (code >= 0xFFE0 and code <= 0xFFE6) or (code >= 0x1F300 and code <= 0x1FAFF)
      or (code >= 0x20000 and code <= 0x3FFFD) then
      width = width + 2
    else
      width = width + 1
    end
  end
  return width
end

-- Join rows that fill the width with the next one. cells[i] is where byte i of
-- the joined text is on screen.
local function logical_lines(rows, columns)
  local result, text, cells = {}, "", {}
  for number, row in ipairs(rows) do
    local first = text == "" and 1 or row:find("%S") or #row + 1
    for byte = first, #row do cells[#cells + 1] = { row = number, byte = byte } end
    text = text .. row:sub(first)
    if display_width(row) < columns or number == #rows then
      result[#result + 1] = { text = text, cells = cells }
      text, cells = "", {}
    end
  end
  return result
end

local function count(text, char) return select(2, text:gsub("%" .. char, "")) end

-- Drop sentence punctuation and unbalanced closing brackets.
local function trim_url(url)
  while true do
    local last = url:sub(-1)
    local open = ({ [")"] = "(", ["]"] = "[" })[last]
    if not (last:find("[.,;:!?]") or (open and count(url, last) > count(url, open))) then
      return url
    end
    url = url:sub(1, -2)
  end
end

local function find_html_paths(found, line, first, last)
  local segment = line.text:sub(first, last)
  -- Mask escaped characters without changing byte offsets into the screen.
  local masked = segment:gsub("\\[^%w/]", "__")
  -- Treat full-width prose punctuation as a delimiter outside quoted paths.
  for separator in PATH_SEPARATORS:gmatch(UTF8_CHAR) do
    masked = masked:gsub(separator, string.rep(" ", #separator))
  end
  local from = 1
  while true do
    local start = masked:find("[^%s<>()%[%]{},;:=]", from)
    if not start then return end
    local quote = masked:sub(start, start)
    local closing = (quote == "'" or quote == '"') and masked:find(quote, start + 1, true)
    local finish = closing or (masked:find("[%s<>()%[%]{},;:=\"']", start + 1) or #masked + 1) - 1
    local path_start = closing and start + 1 or start
    local displayed = segment:sub(path_start, closing and finish - 1 or finish)
    if not closing then displayed = displayed:gsub("[.!?]+$", "") end
    local path = closing and displayed or displayed:gsub("\\([^%w/])", "%1")
    if path:lower():match("[^/]%.html?$") then
      found[#found + 1] = {
        target = path, is_path = true, displayed = displayed,
        start = first + path_start - 1, cells = line.cells,
      }
    end
    from = finish + 1
  end
end

local function find_links(lines)
  local found = {}
  for _, line in ipairs(lines) do
    local lower, from, gap_start = line.text:lower(), 1, 1
    while true do
      local start
      for _, scheme in ipairs({ "https?://", "file://" }) do
        local at = lower:find(scheme, from)
        if at and (not start or at < start) then start = at end
      end
      if not start then
        find_html_paths(found, line, gap_start, #line.text)
        break
      end
      local url = trim_url(line.text:match(URL_CHARS, start) or line.text:sub(start, start))
      local rest = url:match("^%a+://(.+)$")
      from = start + math.max(#url, 1)
      find_html_paths(found, line, gap_start, start - 1)
      if rest and (url:lower():find("^file:") or not rest:find("^[/?#]"))
        and not url:gsub("%%%x%x", ""):find("%", 1, true) then
        found[#found + 1] = { target = url, displayed = url, start = start, cells = line.cells }
      end
      gap_start = from
    end
  end
  return found
end

-- Give each distinct target one hint. Returns the target for each hint, the hints'
-- length, and the style and text to draw over the cells of each row.
local function assign_hints(found)
  local order, seen = {}, {}
  for _, match in ipairs(found) do
    if not seen[match.target] and #order < #HINT_KEYS * #HINT_KEYS then
      order[#order + 1], seen[match.target] = match, true
    end
  end
  local length = #order > #HINT_KEYS and 2 or 1
  local urls, hints, marks = {}, {}, {}
  for i, match in ipairs(order) do
    local low, high = (i - 1) % #HINT_KEYS + 1, math.floor((i - 1) / #HINT_KEYS) + 1
    local hint = HINT_KEYS:sub(low, low)
    if length == 2 then hint = HINT_KEYS:sub(high, high) .. hint end
    urls[hint] = { target = match.target, is_path = match.is_path }
    hints[match.target] = hint
  end
  for _, match in ipairs(found) do
    local hint = hints[match.target]
    if hint then
      local hint_index = 1
      for offset, char in match.displayed:gmatch("()(" .. UTF8_CHAR .. ")") do
        local key = hint:sub(hint_index, hint_index)
        for i = 1, #char do
          local cell = match.cells[match.start + offset + i - 2]
          marks[cell.row] = marks[cell.row] or {}
          marks[cell.row][cell.byte] = key == "" and { style = MATCH }
            or { style = HINT, text = i == 1 and key .. string.rep(" ", math.max(0, display_width(char) - 1)) or "" }
        end
        hint_index = hint_index + 1
      end
    end
  end
  return urls, length, marks
end

local function render(rows, marks, height)
  -- Hide the cursor and turn off wrapping, so a long row is cut at the edge.
  local out = { "\27[?25l\27[?7l\27[0m\27[2J" }
  local skipped = math.max(0, #rows - height)
  for number = skipped + 1, #rows do
    local row, style = rows[number], nil
    out[#out + 1] = ("\27[%d;1H"):format(number - skipped)
    for byte = 1, #row do
      local mark = (marks[number] or {})[byte] or { style = DIM }
      if mark.style ~= style then
        style = mark.style
        out[#out + 1] = style
      end
      out[#out + 1] = mark.text or row:sub(byte, byte)
    end
  end
  if next(marks) == nil then
    out[#out + 1] = ("\27[%d;1H%s No URLs or HTML files, press Esc to close "):format(height, HINT)
  end
  return table.concat(out)
end

local function block_rect(node, block_id)
  if node == nil then return nil end
  if node.block_id == block_id then return node.rect end
  if node.split == nil then return nil end
  return block_rect(node.split.before, block_id) or block_rect(node.split.after, block_id)
end

-- Return the window that shows the source pane, its bounds there, and its label.
local function locate_source(block_id)
  for _, window in ipairs(assert(rex.session.view({})).windows or {}) do
    for _, layer in ipairs(window.layers or {}) do
      local rect = block_rect(layer.layout, block_id)
      if window.zoomed_block_id == block_id or window.tiled_zoomed_block_id == block_id then
        rect = rect and { 0, 0, 1, 1 }
      end
      for _, block in ipairs(rect and layer.blocks or {}) do
        if block.block_id == block_id then return window.window_id, rect, block.label end
      end
    end
  end
  error("the source pane is not in a window", 0)
end

local function working_directory(block_id)
  local process = rex.block.call(TERMINAL, "process", { block_id = block_id })
  if not process then return end
  if process.foreground and process.foreground.cwd then return process.foreground.cwd end
  for _, ancestor in ipairs(process.ancestors or {}) do
    if ancestor.cwd then return ancestor.cwd end
  end
end

local function snapshot(block_id)
  local window_id, bounds, label = locate_source(block_id)
  if label == "quickselect" then return end
  local size = call("size", { block_id = block_id })
  local rows = read_screen(block_id, size)
  local choices, length, marks = assign_hints(find_links(logical_lines(rows, size.columns)))
  return {
    window_id = window_id,
    bounds = bounds,
    choices = choices,
    length = length,
    size = { columns = size.columns, rows = size.rows },
    screen = render(rows, marks, size.rows),
  }
end

return { snapshot = snapshot, working_directory = working_directory }
