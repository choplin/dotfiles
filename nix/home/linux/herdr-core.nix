{pkgs, ...}: let
  herdrCore = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "herdr-core";
    version = "0.1.23";

    src = pkgs.fetchurl {
      url = "https://releases.herdr.dev/core/${finalAttrs.version}/herdr-core-linux-x86_64.tar.gz";
      hash = "sha256-wneaGD2NrlGD4Io0krf8sk6V1domOGQoNlqISpwCBm0=";
    };
    sourceRoot = ".";
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 herdr-core "$out/bin/herdr-core"
      ln -s herdr-core "$out/bin/hc"
      runHook postInstall
    '';

    meta = {
      mainProgram = "hc";
      platforms = ["x86_64-linux"];
    };
  });
in {
  home.packages = [herdrCore];

  systemd.user.services.herdr-core-start = {
    Unit.Description = "Start Herdr Core";
    Service = {
      Type = "oneshot";
      Environment = ["HERDR_SERVER_TERMINAL=1"];
      ExecStart = "${herdrCore}/bin/hc server start";
      RemainAfterExit = true;
    };
    Install.WantedBy = ["default.target"];
  };
}
