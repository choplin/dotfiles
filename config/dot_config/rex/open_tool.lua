-- Open a terminal program in a new tab or in a split to the right, starting in
-- the focused pane's working directory.
local TERMINAL = "com.superlogical.terminal"

local function must(result, err)
  if result == nil then error(err, 0) end
  return result
end

-- Ask the running processes, because not every shell reports its directory.
-- A foreground program owned by another user has no cwd, so try its ancestors.
local function working_directory(block_id)
  local process = must(rex.block.call(TERMINAL, "process", { block_id = block_id }))
  if process.foreground and process.foreground.cwd then return process.foreground.cwd end
  for _, ancestor in ipairs(process.ancestors or {}) do
    if ancestor.cwd then return ancestor.cwd end
  end
  error("cannot determine the focused pane's working directory", 0)
end

local function layout(ctx, command)
  if ctx.block_id == nil then error("no focused pane", 0) end
  return rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    options = { command = { command }, cwd = working_directory(ctx.block_id) },
  })
end

-- The app ignores a request to show a tab that it has not loaded yet, which is
-- the case right after the server creates one. So ask again until the tab is the
-- session's active one. The app handles its own updates between queued actions.
local MAX_ATTEMPTS = 500

rex.action({
  name = "show_new_tab",
  title = "Show Newly Opened Tab",
  args = { window_id = "string", attempt = "integer?" },
  run = function(ctx, args)
    local view = must(rex.session.view({ session_id = ctx.session_id }))
    if view.active_window_id == args.window_id then return end
    local index
    for i, window in ipairs(view.windows) do
      if window.window_id == args.window_id then index = i end
    end
    if index == nil then return end -- The program has already exited.

    local attempt = (args.attempt or 1) + 1
    if attempt > MAX_ATTEMPTS then error("the app did not show the new tab", 0) end
    if ctx.server then
      -- The app looks up session.select's IDs on the local server, even when the
      -- focused session is on a remote host. Select by position there instead.
      rex.client.queue("client.tab.goto", { index = index })
    else
      rex.client.queue("session.select", { session_id = ctx.session_id, window_id = args.window_id })
    end
    rex.client.queue("show_new_tab", { window_id = args.window_id, attempt = attempt })
  end,
})

for _, command in ipairs({ "lazygit", "yazi" }) do
  rex.action({
    name = command .. "_tab",
    title = "Open " .. command .. " in New Tab",
    run = function(ctx, args)
      local window = must(rex.session.new_window({
        session_id = ctx.session_id,
        window_label = command,
        focus = false,
        layout = layout(ctx, command),
      }))
      rex.client.queue("show_new_tab", { window_id = window.window_id })
    end,
  })
  rex.action({
    name = command .. "_split",
    title = "Open " .. command .. " in Split",
    run = function(ctx, args)
      must(rex.session.new_split({
        session_id = ctx.session_id,
        anchor_id = ctx.block_id,
        direction = "horizontal",
        side = "after",
        focus = true,
        layout = layout(ctx, command),
      }))
    end,
  })
end
