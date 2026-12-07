{username, ...}: {
  imports = [./wsl-base.nix];

  users.users.${username}.linger = true;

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
