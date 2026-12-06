-- Label the URLs on the focused terminal's screen and open the chosen one.
-- This starts quickselect_picker.lua in a detached block, which no window shows.
-- The picker places itself over the pane once it has drawn, so the pane never
-- flashes blank.
local TERMINAL = "com.superlogical.terminal"
local PICKER = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config")
  .. "/rex/quickselect_picker.lua"

-- Raw mode delivers each key at once. If the picker fails, show its error.
local RUN_PICKER = [[
stty raw -echo
rex do "$1" -s "$2" -b "$3" && exit
stty sane
rex do "$1" -s "$2" -b "$3" show=true || exit
printf '\nPress Enter to close.'
read -r _
]]

local function must(result, err)
  if result == nil then error(err, 0) end
  return result
end

rex.action({
  name = "open_visible_url",
  title = "Open Visible URL",
  keywords = "quickselect hint link browser",
  run = function(ctx, args)
    if ctx.block_id == nil then error("no focused pane", 0) end
    local size = must(rex.block.call(TERMINAL, "size", { block_id = ctx.block_id }))
    local picker = must(rex.session.new_block({
      flavor = "com.superlogical.terminal.shell",
      label = "quickselect",
      options = {
        shell = "none",
        command = { "/bin/sh", "-c", RUN_PICKER, "quickselect", PICKER, ctx.session_id, ctx.block_id },
      },
    }))
    must(rex.block.call(TERMINAL, "resize", {
      block_id = picker.block_id, columns = size.columns, rows = size.rows,
    }))
  end,
})
