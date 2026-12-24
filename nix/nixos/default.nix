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

  system.stateVersion = "25.05";
}
