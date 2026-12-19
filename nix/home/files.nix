{
  config,
  inputs,
  lib,
  llm-agents,
  pkgs,
  rootDir,
  ...
}: let
  link = config.lib.file.mkOutOfStoreSymlink;
  configDir = "${rootDir}/config";
  scopeDir = "${config.xdg.dataHome}/herdr-scope";
  scopeRelease = "${config.xdg.dataHome}/herdr-scope-release";
in {
  xdg.dataFile."herdr-scope-release".source = inputs.herdr-scope.outPath;

  # Developers can point herdr-scope at any local checkout with ln -sfn.
  # A stable release link follows flake.lock updates across generations.
  home.activation.linkHerdrScope = lib.hm.dag.entryAfter ["linkGeneration"] ''
    if [ ! -e ${lib.escapeShellArg scopeDir} ]; then
      run ln -sfn ${lib.escapeShellArg scopeRelease} ${lib.escapeShellArg scopeDir}
    fi
  '';

  # ~/.config/* -> config/dot_config/*
  xdg.configFile = {
    "broot".source = link "${configDir}/dot_config/broot";
    "lazygit".source = link "${configDir}/dot_config/lazygit";
    "luacheck".source = link "${configDir}/dot_config/luacheck";
    "nvim".source = link "${configDir}/dot_config/nvim";
    "ripgrep".source = link "${configDir}/dot_config/ripgrep";
    "sheldon".source = link "${configDir}/dot_config/sheldon";
    "starship.toml".source = link "${configDir}/dot_config/starship.toml";
    "wezterm".source = link "${configDir}/dot_config/wezterm";
    "yazi".source = link "${configDir}/dot_config/yazi";
    "zsh".source = link "${configDir}/dot_config/zsh";
    "karabiner".source = link "${configDir}/dot_config/karabiner";
    "zed".source = link "${configDir}/dot_config/zed";
    "glow".source = link "${configDir}/dot_config/glow";
    "ghostty".source = link "${configDir}/dot_config/ghostty";
    "herdr/config.toml" = {
      source = link "${configDir}/dot_config/herdr/config.toml";
      force = true;
    };
    "herdr/scripts/herdr-open" = {
      source = link "${configDir}/dot_config/herdr/scripts/herdr-open";
    };
    "herdr/scripts/herdr-open-document" = {
      source = link "${configDir}/dot_config/herdr/scripts/herdr-open-document";
    };
    "herdr/plugins/config/choplin.quickselect/config.toml" = {
      source = link "${configDir}/dot_config/herdr/quickselect.toml";
    };
    "herdr-app/keys.json" = {
      source = link "${configDir}/dot_config/herdr-app/keys.json";
      force = true;
    };
    "herdr-app/layouts/scope.json" = {
      source = link "${scopeDir}/layouts/scope.json";
      force = true;
    };
    # Link each custom mod as a directory so new files are visible immediately.
    "herdr-app/mods/pane-history".source = link "${scopeDir}/mods/pane-history";
    "herdr-app/mods/work-list".source = link "${scopeDir}/mods/work-list";
    "herdr-app/mods/tab-bar".source = link "${scopeDir}/mods/tab-bar";
    "rex/init.lua".source = pkgs.replaceVars ../../config/dot_config/rex/init.lua {
      nix_codex_path = "${llm-agents.codex}/libexec/codex/bin/codex";
    };
    "rex/open_tool.lua".source = link "${configDir}/dot_config/rex/open_tool.lua";
    "rex/quickselect.lua".source = link "${configDir}/dot_config/rex/quickselect.lua";
    "rex/quickselect_picker.lua".source = link "${configDir}/dot_config/rex/quickselect_picker.lua";
    "gh".source = link "${configDir}/dot_config/gh";
    "delta".source = link "${configDir}/dot_config/delta";
    "3d-print".source = link "${configDir}/dot_config/3d-print";
    "k9s/aliases.yaml".source = link "${configDir}/dot_config/k9s/aliases.yaml";
    "llm-wiki".source = link "${configDir}/dot_config/llm-wiki";
    "opencode/opencode.json".source = link "${configDir}/dot_config/opencode/opencode.json";
    "opencode/plugins/local-context.ts".source = link "${configDir}/dot_config/opencode/plugins/local-context.ts";
    # OpenCode global instructions use the agent-neutral shared rules.
    "opencode/AGENTS.md".source = link "${configDir}/dot_agents/AGENTS.md";
    "wtm".source = link "${configDir}/dot_config/wtm";
  };

  # ~/* -> config/dot_*
  home.file = {
    ".clang-format".source = link "${configDir}/dot_clang-format";
    # Shared global agent instructions and agent-specific entry points.
    ".agents/AGENTS.md".source = link "${configDir}/dot_agents/AGENTS.md";
    ".codex/AGENTS.md" = {
      source = link "${configDir}/dot_agents/AGENTS.md";
      # Replace Codex's empty placeholder file on first activation.
      force = true;
    };
    ".codex/hooks.json".source = link "${configDir}/dot_codex/hooks.json";
    ".codex/rex-codex-resume.sh" = {
      source = link "${configDir}/dot_codex/rex-codex-resume.sh";
      force = true;
    };
    # ~/.claude/* -> config/dot_claude/* (individual files to allow Claude to add its own)
    ".claude/CLAUDE.md".source = link "${configDir}/dot_claude/CLAUDE.md";
    ".claude/settings.json".source = link "${configDir}/dot_claude/settings.json";
    ".direnvrc".source = link "${configDir}/dot_direnvrc";
    ".editorconfig".source = link "${configDir}/dot_editorconfig";
    ".git-scripts".source = link "${configDir}/dot_git-scripts";
    ".gitattributes".source = link "${configDir}/dot_gitattributes";
    ".gitconfig".source = link "${configDir}/dot_gitconfig";
    ".gitconfig.scalar-labs".source = link "${configDir}/dot_gitconfig.scalar-labs";
    ".gitignore_global".source = link "${configDir}/dot_gitignore_global";
    ".ideavimrc".source = link "${configDir}/dot_ideavimrc";
    ".tigrc".source = link "${configDir}/dot_tigrc";
    ".tmux.conf".source = link "${configDir}/dot_tmux.conf";
    ".vimrc".source = link "${configDir}/dot_vimrc";
    ".zsh".source = link "${configDir}/dot_zsh";
    ".zshenv".source = link "${configDir}/dot_zshenv";
    ".zshrc".source = link "${configDir}/dot_zshrc";
  };
}
