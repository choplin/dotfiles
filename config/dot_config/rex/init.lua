-- Rex configuration migrated from Herdr (~/.config/herdr/config.toml).
-- The Herdr prefix ctrl+y is the first key of every sequence.

-- Switch session, then collapse every other session in the sidebar.
rex.action({
  name = "session_step_and_collapse",
  title = "Switch Session and Collapse Others",
  args = { action = "string" },
  run = function(ctx, args)
    rex.client.queue(args.action, {})
    rex.client.queue("session.collapse_others", {})
  end,
})
rex.bind("ctrl+shift+j", "session_step_and_collapse", { action = "session.next" })
rex.bind("ctrl+shift+k", "session_step_and_collapse", { action = "session.previous" })
rex.bind("ctrl+y>c", "session.collapse_others")
rex.bind("ctrl+shift+h", "client.tab.previous")
rex.bind("ctrl+shift+l", "client.tab.next")
rex.bind("ctrl+shift+,", "client.tab.previous")
rex.bind("ctrl+shift+m", "client.tab.next")
rex.bind("ctrl+y>o", "pane.focus_next")
rex.bind("ctrl+y>ctrl+o", "pane.focus_next")
rex.bind("ctrl+y>shift+o", "pane.focus_previous")
rex.bind("ctrl+y>ctrl+shift+o", "pane.focus_previous")

-- ctrl+y now only starts a sequence; pass it through to programs that use it.
rex.bind("ctrl+y>ctrl+y", "pane.send_key", { key = "ctrl+y" })

-- Open the activity picker directly.
rex.bind("shift+cmd+k", "pane.view_activity")

-- Toggle the toolbar layout (also on shift+cmd+s by default).
rex.bind("cmd+\\", "client.tab_style.toggle")

-- Pick a URL on screen and open it (defines open_visible_url).
require("quickselect")
rex.bind("ctrl+shift+p", "open_visible_url")

-- Resume `codex resume <uuid>` after a server restart even before the Codex
-- hook (~/.codex/rex-codex-resume.sh) reports, which happens on the first turn.
rex.set("resume.trust.codex.detect", true)
