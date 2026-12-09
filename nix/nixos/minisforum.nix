{username, ...}: {
  imports = [./wsl-base.nix ./nanobot.nix];

  users.users.${username}.linger = true;

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      Macs = [
        "hmac-sha2-512-etm@openssh.com"
        "hmac-sha2-256-etm@openssh.com"
        "umac-128-etm@openssh.com"
        "hmac-sha2-256"
      ];
    };
  };

  # Preserve the state version of the imported NixOS-WSL distribution.
  system.stateVersion = "26.05";
}
