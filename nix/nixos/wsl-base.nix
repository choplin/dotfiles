{pkgs, username, hostname, homeDirectory, rootDir, ...}: {
  wsl.enable = true;
  wsl.defaultUser = username;

  nixpkgs.config.allowUnfree = true;

  programs.zsh.enable = true;
  users.users.${username} = {
    home = homeDirectory;
    shell = pkgs.zsh;
    extraGroups = ["docker"];
  };

  networking.hostName = hostname;
  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    extra-substituters = ["https://cache.numtide.com"];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

  # Point /etc/nixos at the host user's dotfiles checkout.
  environment.etc."nixos".source = rootDir;

  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };
}
