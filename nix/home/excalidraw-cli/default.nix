{pkgs, ...}: let
  version = "0.3.0";

  excalidraw-cli = pkgs.buildNpmPackage {
    pname = "excalidraw-cli";
    inherit version;
    src = ./.;

    npmDepsHash = "sha256-19EWg2XwmoaQ6Qr0N9/nkHKBREGpYwRuoqarKtdhBUA=";
    dontNpmBuild = true;

    nativeBuildInputs = [pkgs.makeWrapper];

    # Rendering uses playwright-core with a system browser (Chrome, Edge,
    # Chromium, or Firefox); override it with EXCALIDRAW_BROWSER_PATH.
    # Updates are managed by Nix, so disable the npm update notifier.
    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/excalidraw-cli $out/bin
      cp -r node_modules $out/lib/excalidraw-cli/node_modules
      makeWrapper ${pkgs.nodejs}/bin/node $out/bin/excalidraw \
        --add-flags $out/lib/excalidraw-cli/node_modules/@excalidraw/cli/dist/main.js \
        --set-default EXCALIDRAW_NO_UPDATE_NOTIFIER 1
      runHook postInstall
    '';

    meta = {
      description = "Official Excalidraw CLI for humans and agents";
      homepage = "https://github.com/excalidraw/cli";
      license = pkgs.lib.licenses.mit;
      mainProgram = "excalidraw";
    };
  };
in {
  home.packages = [excalidraw-cli];
}
