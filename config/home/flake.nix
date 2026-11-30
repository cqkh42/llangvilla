{
  # The user layer (config/README.md, "User layer"): home-manager owns $HOME.
  # Ansible's home_manager role applies it with:
  #   nix run path:config/home#home-manager -- switch -b backup --flake path:config/home#<user>
  # Inputs are fetched with git (shallow) and pinned by flake.lock. nixpkgs and
  # home-manager follow a release branch: a lock update brings fixes only, and the
  # move to the next release (May and November) is a deliberate edit here.
  # plasma-manager has no releases, so it is pinned to a commit; bump the rev by
  # hand. Test any bump in the VM (docs/maintenance.md, "Dependency bumps").
  description = "llangvilla user layer: home-manager on Arch";

  inputs = {
    nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?ref=nixos-26.11&shallow=1";
    home-manager = {
      url = "git+https://github.com/nix-community/home-manager?ref=release-26.11&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "git+https://github.com/nix-community/plasma-manager?ref=trunk&rev=a19a2a029fa180911bd89c554dca1616e10f4c1d&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      plasma-manager,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      # The machine's facts (login user, keyboard), shared with Ansible (site.yml).
      host = builtins.fromJSON (builtins.readFile ./host.json);
      mkHome =
        username:
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = { inherit username; };
          modules = [
            plasma-manager.homeModules.plasma-manager
            ./home.nix
          ];
        };
    in
    {
      # The login user from host.json, which Ansible's user_name also comes from.
      homeConfigurations.${host.user} = mkHome host.user;

      # `nix flake check` builds the home configuration (make lint-nix, CI).
      checks.${system}.home = self.homeConfigurations.${host.user}.activationPackage;

      # The home-manager CLI from the same pinned input, so it matches the modules.
      packages.${system}.home-manager = home-manager.packages.${system}.home-manager;

      formatter.${system} = pkgs.nixfmt;
    };
}
