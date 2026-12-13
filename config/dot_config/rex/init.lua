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
rex.bind("ctrl+shift+j", "session.next")
rex.bind("ctrl+shift+k", "session.previous")
rex.bind("ctrl+shift+u", "session_step_and_collapse", { action = "session.next" })
rex.bind("ctrl+shift+i", "session_step_and_collapse", { action = "session.previous" })
rex.bind("ctrl+y>c", "session.collapse")
rex.bind("ctrl+y>shift+c", "session.collapse_others")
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

-- Enter vi-style copy mode (also on shift+cmd+c by default).
rex.bind("ctrl+shift+x", "pane.copy_mode.enter")

-- Toggle the toolbar layout (also on shift+cmd+s by default).
rex.bind("cmd+\\", "client.tab_style.toggle")

-- Pick a URL or HTML file path on screen (defines open_visible_url).
require("quickselect")
rex.bind("ctrl+shift+p", "open_visible_url")

-- Open lazygit or yazi in the focused pane's directory (defines the actions).
-- cmd+y replaces the default Quick Look shortcut.
require("open_tool")
rex.bind("cmd+l", "lazygit_tab")
rex.bind("cmd+y", "yazi_tab")
rex.bind("shift+cmd+l", "lazygit_split")
rex.bind("shift+cmd+y", "yazi_split")

-- Detect a resumed Codex session while its TUI prepares the OSC 7577 report.
rex.set("resume.trust.codex.detect", true)

-- Work around Rex 1.0.1 returning no_rule when Codex reports its absolute
-- executable path via OSC 7577 and only the built-in Codex rule is present.
-- Home Manager substitutes the exact native executable path.
local nix_codex_path = "@nix_codex_path@"
rex.set("resume.trust.codex-nix", {
  command = { nix_codex_path, "resume", rex.match.uuid },
})
