{
  config,
  lib,
  pkgs,
  llm-agents,
  ...
}: let
  mergeToml = pkgs.writers.writePython3 "merge-toml" {
    libraries = [pkgs.python3Packages.tomlkit];
    flakeIgnore = ["E501"];
  } (builtins.readFile ./merge-toml.py);
in {
  # Codex writes to config.toml itself (trust state, desktop app settings), so
  # only the keys in config.shared.toml are managed here.
  home.activation.mergeCodexConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${mergeToml} ${../../../config/dot_codex/config.shared.toml} \
      ${lib.escapeShellArg "${config.home.homeDirectory}/.codex/config.toml"}
  '';

  home.packages = [
    (pkgs.symlinkJoin {
      name = "codex-with-runtimes";
      paths = [llm-agents.codex];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = let
        runtimeDeps = pkgs.lib.makeBinPath [
          pkgs.nodejs
          pkgs.bun
        ];
      in ''
        # llm-agents' codex does not disable its self-updater; the read-only
        # Nix store would make an update fail, so suppress it explicitly.
        wrapProgram $out/bin/codex \
          --prefix PATH : ${runtimeDeps} \
          --set DISABLE_AUTOUPDATER 1

        # codex-xhigh: reasoning effort xhigh
        cat > $out/bin/codex-xhigh << 'EOF'
#!/usr/bin/env bash
exec "$(dirname "$0")/codex" --config model_reasoning_effort="xhigh" "$@"
EOF
        chmod +x $out/bin/codex-xhigh

        # codex-medium: reasoning effort medium
        cat > $out/bin/codex-medium << 'EOF'
#!/usr/bin/env bash
exec "$(dirname "$0")/codex" --config model_reasoning_effort="medium" "$@"
EOF
        chmod +x $out/bin/codex-medium
      '';
      meta.mainProgram = "codex";
    })
  ];
}
