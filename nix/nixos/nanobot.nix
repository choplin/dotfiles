{pkgs, ...}: let
  state = "/var/lib/nanobot";
  workspace = "${state}/workspace";
  owner = "401273085853958145";
  secrets = "/etc/nanobot";
  python = pkgs.python312;
  version = "0.5.0";
  # Pin the PyPI resolution window and verify the complete installed tree.
  pythonPackages =
    pkgs.runCommand "nanobot-python-packages-${version}" {
      nativeBuildInputs = [pkgs.uv];
      outputHashMode = "recursive";
      outputHash = "sha256-jcHl9vFuUamy+zGXVWqixwjzSg1UvEDGoeDC6pWDDUE=";
      SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
    } ''
      uv --no-config --no-cache pip install \
        --python ${python}/bin/python3 --no-python-downloads \
        --index-url https://pypi.org/simple --only-binary :all: \
        --exclude-newer 2026-12-14T03:15:00Z --target "$out" \
        nanobot-ai==${version} 'discord.py>=2.5.2,<3.0.0'
      rm -rf "$out/bin"
    '';
  nanobot =
    pkgs.runCommand "nanobot-${version}" {
      nativeBuildInputs = [pkgs.makeWrapper pkgs.patchelf pkgs.patch];
    } ''
      sitePackages="$out/${python.sitePackages}"
      mkdir -p "$out/bin" "$sitePackages"
      cp -r --no-preserve=mode ${pythonPackages}/. "$sitePackages/"
      patch --fuzz=0 -d "$sitePackages/nanobot" -p1 < ${./nanobot/personal.patch}
      # Python's default launcher search only covers /bin and /usr/bin.
      substituteInPlace "$sitePackages/nanobot/security/sandbox_launcher.py" \
        --replace-fail 'path=os.defpath' 'path="${pkgs.bubblewrap}/bin"'
      cp ${./nanobot/personal.py} "$sitePackages/nanobot/personal.py"
      tui="$sitePackages/nanobot/tui/bin/nanobot-tui-linux-x64"
      chmod +x "$tui"
      patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} "$tui"
      makeWrapper ${python}/bin/python3 "$out/bin/nanobot" \
        --set PYTHONPATH "$sitePackages" --set PYTHONNOUSERSITE 1 --add-flags '-m nanobot'
    '';
  # Add commands here for both the gateway PATH and the sandbox mounts.
  sandboxTools = [
    pkgs.bash
    pkgs.coreutils
    pkgs.curl
    pkgs.fd
    pkgs.gh
    pkgs.git
    pkgs.jq
    pkgs.ripgrep
    pkgs.sqlite
    pkgs.yq-go
    python
  ];
  gitConfig = pkgs.writeText "nanobot-gitconfig" ''
    [credential "https://github.com"]
      helper = !${pkgs.gh}/bin/gh auth git-credential
    [http]
      sslCAInfo = ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
  '';
  sandboxClosure = pkgs.closureInfo {rootPaths = sandboxTools ++ [pkgs.cacert gitConfig];};
  # Expose only the runtime closure to bwrap, keeping other store paths private.
  config = pkgs.runCommand "nanobot.json" {} ''
    ${pkgs.jq}/bin/jq --rawfile paths ${sandboxClosure}/store-paths \
      '.tools.exec.sandboxRoBinds = ($paths | split("\n") | map(select(length > 0)))' \
      ${baseConfig} > "$out"
  '';
  baseConfig = pkgs.writeText "nanobot-base.json" (builtins.toJSON {
    agents.defaults = {
      inherit workspace;
      modelPreset = "gemini-3.6-flash-api";
      dream.enabled = false;
    };
    modelPresets = {
      "gemini-3.6-flash-api" = {
        provider = "gemini";
        model = "gemini-3.6-flash";
        maxTokens = 16384;
      };
      "gpt-6.2-sol-chatgpt-pro" = {
        provider = "openai_codex";
        model = "openai-codex/gpt-6.2-sol";
      };
      "gpt-6.3-astra-chatgpt-pro" = {
        provider = "openai_codex";
        model = "openai-codex/gpt-6.3-astra";
      };
    };
    providers.gemini.apiKey = "${"$"}{GEMINI_API_KEY}";
    channels.discord = {
      enabled = true;
      token = "${"$"}{DISCORD_BOT_TOKEN}";
      allowFrom = [owner];
      groupPolicy = "open";
      sendToolHints = true;
    };
    gateway.heartbeat.enabled = false;
    tools = {
      restrictToWorkspace = true;
      exec = {
        sandbox = "bwrap";
        allowedEnvKeys = ["GH_TOKEN" "GIT_CONFIG_GLOBAL" "PATH" "SSL_CERT_FILE"];
      };
    };
  });
  credentials = [
    "${secrets}/gemini.env"
    "${secrets}/discord.env"
  ];
  serviceConfig = {
    User = "nanobot";
    Group = "nanobot";
    StateDirectory = "nanobot";
    StateDirectoryMode = "0700";
    WorkingDirectory = state;
    Environment = [
      "HOME=${state}"
      "NANOBOT_OWNER=${owner}"
      "NANOBOT_CLAUDE=${pkgs.claude-code}/bin/claude"
    ];
    EnvironmentFile = credentials;
    UMask = "0077";
  };
  tuiClient = pkgs.writeShellScriptBin "nanobot-tui" ''
    export NANOBOT_TUI_API_URL=http://127.0.0.1:8765
    export NANOBOT_TUI_BOOTSTRAP_URL="$NANOBOT_TUI_API_URL/webui/bootstrap"
    export NANOBOT_TUI_HEALTH_URL=http://127.0.0.1:18790/health
    export NANOBOT_TUI_WORKSPACE=${workspace}
    exec ${nanobot}/${python.sitePackages}/nanobot/tui/bin/nanobot-tui-linux-x64 "$@"
  '';
  nudge = pkgs.writeShellScript "nanobot-nudge" ''
    set -euo pipefail
    report=$(${python}/bin/python3 "${workspace}/skills/nudge/scripts/nudge_check.py")
    if [[ -z "$report" ]]; then
      exit 0
    fi
    trigger_id=$(<"${secrets}/nudge-trigger")
    printf '次の nudge 判定結果を、短い日本語の通知として伝えてください。記録の変更は不要です。\n\n%s\n' "$report" |
      ${nanobot}/bin/nanobot --home ${state} trigger --config ${config} "$trigger_id"
  '';
in {
  environment.systemPackages = [nanobot tuiClient];

  users.groups.nanobot = {};
  users.users.nanobot = {
    isSystemUser = true;
    group = "nanobot";
    home = state;
  };

  systemd.tmpfiles.rules = [
    "d ${state} 0700 nanobot nanobot -"
    "d ${workspace} 0700 nanobot nanobot -"
    "d ${state}/coding 0700 nanobot nanobot -"
    "L+ ${workspace}/SOUL.md - - - - ${./nanobot/SOUL.md}"
    "L+ ${workspace}/USER.md - - - - ${./nanobot/USER.md}"
  ];

  systemd.services.nanobot = {
    description = "nanobot Discord gateway";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];
    unitConfig.ConditionPathExists = credentials;
    path = [pkgs.bubblewrap] ++ sandboxTools;
    serviceConfig =
      serviceConfig
      // {
        EnvironmentFile = credentials ++ ["-${secrets}/github.env"];
        Environment =
          serviceConfig.Environment
          ++ [
            "GIT_CONFIG_GLOBAL=${gitConfig}"
            "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
          ];
        RuntimeDirectory = "nanobot";
        RuntimeDirectoryMode = "0700";
        ExecStartPre = "${pkgs.coreutils}/bin/install -m 0600 ${config} /run/nanobot/config.json";
        ExecStart = "${nanobot}/bin/nanobot --home ${state} gateway --config /run/nanobot/config.json";
        Restart = "on-failure";
        RestartSec = "10s";
      };
  };

  systemd.services.nanobot-nudge = {
    description = "Check for overdue nudge reminders";
    after = ["network-online.target" "nanobot.service"];
    wants = ["network-online.target"];
    unitConfig.ConditionPathExists = credentials ++ ["${secrets}/nudge-trigger"];
    path = [pkgs.bubblewrap pkgs.cacert pkgs.sqlite python];
    serviceConfig =
      serviceConfig
      // {
        Type = "oneshot";
        ExecStart = nudge;
      };
  };
  systemd.timers.nanobot-nudge = {
    description = "Check nudge daily at 09:30 Japan time";
    wantedBy = ["timers.target"];
    timerConfig.OnCalendar = "*-*-* 09:30:00 Asia/Tokyo";
  };
}
