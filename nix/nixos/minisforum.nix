{
  imports = [./wsl-base.nix];

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Preserve the state version of the imported NixOS-WSL distribution.
  system.stateVersion = "26.05";
}
