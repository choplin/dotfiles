-- Runs in the detached block that quickselect.lua starts, as a "rex do" script
-- whose block is the source pane. Draws that pane's screen with a hint on each
-- URL, then places itself over the pane.
local TERMINAL = "com.superlogical.terminal"
local HINT_KEYS = "asdfghjklqwertyuiopzxcvbnm"
local URL_CHARS = "^[A-Za-z0-9%._~:/?#%[%]@!$&'()*+,;=%%-]+"
local DIM, MATCH, HINT = "\27[0;2;90m", "\27[0;33m", "\27[0;1;30;46m"

local function call(method, args)
  local result, err = rex.block.call(TERMINAL, method, args)
  if result == nil then error(err, 0) end
  return result
end

-- Read only the end of the output, because scrollback can be tens of megabytes.
local function read_screen(size)
  local first = call("format", { format = "text", max_bytes = 65536 })
  local text = first.content
  if first.id ~= nil then
    -- Allow several bytes per cell, since one character can take four or more.
    local offset = math.max(0, first.total - size.rows * (size.columns * 8 + 1))
    text = ""
    repeat
      local part = call("blob_read", { id = first.id, offset = offset, max_bytes = 983040 })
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
  for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local lead, b2, b3 = char:byte(1, 3)
    local code = lead
    if lead >= 240 then code = 0x10000 + (lead - 240) * 0x40000 + (b2 - 144) * 0x1000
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

local function find_urls(lines)
  local found = {}
  for _, line in ipairs(lines) do
    local lower, from = line.text:lower(), 1
    while true do
      local start
      for _, scheme in ipairs({ "https?://", "file://" }) do
        local at = lower:find(scheme, from)
        if at and (not start or at < start) then start = at end
      end
      if not start then break end
      local url = trim_url(line.text:match(URL_CHARS, start) or line.text:sub(start, start))
      local rest = url:match("^%a+://(.+)$")
      if rest and (url:lower():find("^file:") or not rest:find("^[/?#]"))
        and not url:gsub("%%%x%x", ""):find("%", 1, true) then
        found[#found + 1] = { url = url, start = start, cells = line.cells }
      end
      from = start + math.max(#url, 1)
    end
  end
  return found
end

-- Give each distinct URL one hint. Returns the URL for each hint, the hints'
-- length, and the style and text to draw over the cells of each row.
local function assign_hints(found)
  local order, seen = {}, {}
  for _, match in ipairs(found) do
    if not seen[match.url] and #order < #HINT_KEYS * #HINT_KEYS then
      order[#order + 1], seen[match.url] = match.url, true
    end
  end
  local length = #order > #HINT_KEYS and 2 or 1
  local urls, hints, marks = {}, {}, {}
  for i, url in ipairs(order) do
    local low, high = (i - 1) % #HINT_KEYS + 1, math.floor((i - 1) / #HINT_KEYS) + 1
    local hint = HINT_KEYS:sub(low, low)
    if length == 2 then hint = HINT_KEYS:sub(high, high) .. hint end
    urls[hint], hints[url] = url, hint
  end
  for _, match in ipairs(found) do
    local hint = hints[match.url]
    for i = 1, hint and #match.url or 0 do
      local cell = match.cells[match.start + i - 1]
      marks[cell.row] = marks[cell.row] or {}
      marks[cell.row][cell.byte] = i <= #hint
        and { style = HINT, text = hint:sub(i, i) } or { style = MATCH }
    end
  end
  return urls, length, marks
end

local function draw(rows, marks, height)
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
    out[#out + 1] = ("\27[%d;1H%s No URLs, press any key to close "):format(height, HINT)
  end
  io.write(table.concat(out))
  io.flush()
end

local function read_choice(urls, length)
  local typed = ""
  while true do
    local key = io.read(1)
    if key == nil or key == "\27" or key == "\3" or next(urls) == nil then return nil end
    if key == "\8" or key == "\127" then
      typed = typed:sub(1, -2)
    elseif HINT_KEYS:find(key, 1, true) then
      typed = typed .. key
    end
    if #typed == length then
      if urls[typed] then return urls[typed] end
      typed = ""
    end
  end
end

local own_block = os.getenv("REX_BLOCK")

local function must(result, err)
  if result == nil then error(err, 0) end
  return result
end

local function block_rect(node, block_id)
  if node == nil then return nil end
  if node.block_id == block_id then return node.rect end
  if node.split == nil then return nil end
  return block_rect(node.split.before, block_id) or block_rect(node.split.after, block_id)
end

-- Return the window that shows the source pane, its bounds there, and its label.
local function locate_source()
  for _, window in ipairs(must(rex.session.view({})).windows or {}) do
    for _, layer in ipairs(window.layers or {}) do
      local rect = block_rect(layer.layout, rex.block_id)
      if window.zoomed_block_id == rex.block_id or window.tiled_zoomed_block_id == rex.block_id then
        rect = rect and { 0, 0, 1, 1 }
      end
      for _, block in ipairs(rect and layer.blocks or {}) do
        if block.block_id == rex.block_id then return window.window_id, rect, block.label end
      end
    end
  end
  error("the source pane is not in a window", 0)
end

-- Place this block in a layer over the source pane. A layer can only be created
-- with a new block in it, so start a placeholder, join it, and close it. The
-- placeholder gets almost no space, so closing it doesn't visibly move anything.
local function show(window_id, bounds)
  local layer = must(rex.session.new_layer({
    window_id = window_id,
    bounds = bounds,
    layout = {
      block = {
        flavor = "com.superlogical.terminal.shell",
        options = { shell = "none", command = { "/bin/cat" } },
      },
    },
  }))
  local placeholder = layer.block_ids[1]
  local moved, err = rex.session.move_block({
    block_id = own_block, anchor_block_id = placeholder, side = "before", ratio = 0.999,
  })
  must(rex.call("block.close", { session_id = rex.session_id, block_id = placeholder }))
  must(moved, err)
  must(rex.session.focus_block({ block_id = own_block }))
end

local window_id, bounds, label = locate_source()
if label == "quickselect" then return end
if rex.args.show then return show(window_id, bounds) end

local size = call("size", {})
local rows = read_screen(size)
local urls, length, marks = assign_hints(find_urls(logical_lines(rows, size.columns)))

-- quickselect.lua gave this block the source pane's size.
local drawn = call("size", { block_id = own_block })
draw(rows, marks, drawn.rows)
show(window_id, bounds)

-- The app may still settle on another size once the block is visible.
for _ = 1, 10 do
  rex.sleep(0.02)
  local now = call("size", { block_id = own_block })
  if now.columns ~= drawn.columns or now.rows ~= drawn.rows then
    drawn = now
    draw(rows, marks, drawn.rows)
  end
end

local url = read_choice(urls, length)
if url ~= nil then
  local result, err = rex.exec({ "/usr/bin/open", url })
  if result == nil then error(err, 0) end
  if not result.ok then error(result.stderr, 0) end
end
