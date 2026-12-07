{inputs, machines, ...}: let

  mkHome = name: machine: let
    rootDir = "${machine.homeDirectory}/.dotfiles";
    system = machine.system;
    pkgs = import inputs.nixpkgs {
      inherit system;
      overlays = [
        inputs.neovim-nightly-overlay.overlays.default
      ];
    };
    weeklyPkgs = import inputs.nixpkgs-weekly {
      inherit system;
      config.allowUnfree = true;
    };
    selfTools = import ../self-tools {
      inherit inputs system;
    };
  in
    inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      extraSpecialArgs = {
        inherit inputs rootDir selfTools weeklyPkgs;
        inherit (machine) username homeDirectory;
        # Prebuilt AI-agent CLIs (claude-code, codex, cursor-agent) from
        # numtide/llm-agents.nix, served via cache.numtide.com.
        llm-agents = inputs.llm-agents.packages.${system};
        skillValidator = inputs.skill-validator.packages.${system}.default;
      };
      modules = [../home] ++ (machine.homeModules or []);
    };

  # Rekeyed machines with "username@hostname" for homeConfigurations
  homeMachines = builtins.listToAttrs (
    builtins.map (name: {
      name = "${machines.${name}.username}@${machines.${name}.hostname}";
      value = machines.${name};
    }) (builtins.attrNames machines)
  );
in {
  flake.homeConfigurations = builtins.mapAttrs mkHome homeMachines;
}
