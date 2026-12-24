{
  "Akihiros-MacBook" = {
    system = "aarch64-darwin";
    username = "aki";
    hostname = "Akihiros-MacBook";
    homeDirectory = "/Users/aki";
  };
  "PC-0085" = {
    system = "aarch64-darwin";
    username = "aki";
    hostname = "PC-0085";
    homeDirectory = "/Users/aki";
  };
  "H6-Flow" = {
    system = "x86_64-linux";
    username = "aki";
    hostname = "H6-Flow";
    homeDirectory = "/home/aki";
    homeModules = [
      ./nix/home/linux/herdr-core.nix
    ];
  };
  "minisforum" = {
    system = "x86_64-linux";
    username = "nixos";
    hostname = "minisforum";
    homeDirectory = "/home/nixos";
    nixosModule = ./nix/nixos/minisforum.nix;
    homeModules = [
      ./nix/home/linux/rex-server.nix
      ./nix/home/linux/herdr-core.nix
    ];
  };
}
