{
  config,
  pkgs,
  username,
  homeDirectory,
  rootDir,
  skillValidator,
  weeklyPkgs,
  ...
}: {
  nixpkgs.config.allowUnfree = true;

  imports = [
    ./agent-local-context.nix
    ./claude-sessions.nix
    ./darwin
    ./excalidraw-cli
    ./files.nix
    ./gh
    ./kimi-code
    ./linux
    ./llm-agents
    ./neovim.nix
    ./pen-cli
    ./programs.nix
    ./self-tools.nix
    ./zed.nix
    ./zed-agent-sessions.nix
  ];

  programs.home-manager.enable = true;

  xdg.enable = true;

  # Allow `home-manager switch` without --flake
  xdg.configFile."home-manager".source = config.lib.file.mkOutOfStoreSymlink rootDir;

  home = {
    inherit username homeDirectory;
    stateVersion = "25.11";

    # Whether to make programs use XDG directories whenever supported.
    preferXdgDirectories = true;

    packages = (with pkgs; [
      #ast-grep
      agent-browser
      bandwhich
      bat
      bottom
      broot
      bun
      delta
      devenv
      difftastic
      docker
      docker-credential-helpers
      dust
      fd
      ffmpeg
      fzf
      gcalcli
      (google-cloud-sdk.withExtraComponents (with google-cloud-sdk.components; [
        gke-gcloud-auth-plugin
        cloud-sql-proxy
        gcloud-crc32c
      ]))
      gdu
      gh
      ghq
      gibo
      git
      git-filter-repo
      glow
      gomi
      hwatch
      hexyl
      jira-cli-go
      jq
      k9s
      kaggle
      krew
      kubectl
      # kubernetes-helm  # FIXME: nixpkgs 4.2.0 build broken (checkPhase substitutes nonexistent cmd/helm/dependency_build_test.go); re-enable when fixed upstream
      lazydocker
      lazygit
      lsd
      marp-cli
      # minikube ships its own bin/kubectl, which collides with the standalone
      # kubectl in buildEnv. Lower its priority so kubectl wins.
      (lib.lowPrio minikube)
      mosh
      navi
      pgcli
      poppler-utils
      procs
      pueue
      ripgrep
      sheldon
      starship
      tig
      tmux
      tokei
      treemd
      tree-sitter
      # The latest nixpkgs revision fails to build this package. The weekly
      # snapshot carries the fixed pyworld dependency and builds successfully.
      weeklyPkgs.voicevox-engine
      watchexec
      wget
      # Build with nodejs_22: default nodejs_24 crashes wrangler's tsup build
      # with `EBADF: bad file descriptor, fstat`. Drop the override once upstream
      # nixpkgs builds cleanly on the default node.
      (wrangler.override {nodejs = nodejs_22;})
      yazi
      yq
      yt-dlp
      zellij
      zk
      zoxide
    ]) ++ [skillValidator];
  };
}
