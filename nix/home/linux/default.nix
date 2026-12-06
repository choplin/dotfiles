{
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./pass.nix
  ];

  config = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
  };
}
