{pkgs, ...}: let
  state = "/var/lib/nanobot";
  workspace = "${state}/workspace";
  secrets = "/etc/nanobot";
  python = pkgs.python312;
  nanobot = pkgs.writeShellScriptBin "nanobot" ''
    exec ${pkgs.uv}/bin/uv tool run --no-python-downloads \
      --python ${python}/bin/python3 --from nanobot-ai==0.5.0 --with "discord.py>=2.5.2,<3.0.0" nanobot "$@"
  '';
  config = pkgs.writeText "nanobot.json" (builtins.toJSON {
    agents.defaults = {
      inherit workspace;
      modelPreset = "daily";
      dream.enabled = false;
    };
    modelPresets = {
      daily = {
        provider = "gemini";
        model = "gemini-3.6-flash";
        maxTokens = 16384;
      };
      deep = {
        provider = "gemini";
        model = "gemini-3.6-flash";
      };
    };
    providers.gemini.apiKey = "${"$"}{GEMINI_API_KEY}";
    channels.discord = {
      enabled = true;
      token = "${"$"}{DISCORD_BOT_TOKEN}";
      allowFrom = ["401273085853958145"];
      groupPolicy = "open";
      sendToolHints = true;
    };
    gateway.heartbeat.enabled = false;
    tools = {
      restrictToWorkspace = true;
      exec.sandbox = "bwrap";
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
    Environment = ["HOME=${state}" "UV_CACHE_DIR=${state}/uv-cache"];
    EnvironmentFile = credentials;
    UMask = "0077";
  };
  paths = [pkgs.bubblewrap pkgs.cacert pkgs.sqlite python];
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
  users.groups.nanobot = {};
  users.users.nanobot = {
    isSystemUser = true;
    group = "nanobot";
    home = state;
  };

  systemd.tmpfiles.rules = [
    "d ${state} 0700 nanobot nanobot -"
    "d ${workspace} 0700 nanobot nanobot -"
    "L+ ${workspace}/SOUL.md - - - - ${./nanobot/SOUL.md}"
    "L+ ${workspace}/USER.md - - - - ${./nanobot/USER.md}"
  ];

  systemd.services.nanobot = {
    description = "nanobot Discord gateway";
    wantedBy = ["multi-user.target"];
    wants = ["network-online.target"];
    after = ["network-online.target"];
    unitConfig.ConditionPathExists = credentials;
    path = paths;
    serviceConfig = serviceConfig // {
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
    path = paths;
    serviceConfig = serviceConfig // {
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
