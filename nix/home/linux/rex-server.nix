{inputs, ...}: {
  imports = [inputs.rex.homeManagerModules.default];

  services.rex.enable = true;
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };
}
