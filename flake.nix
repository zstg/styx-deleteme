{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixcache.url = "github:cmspam/nixcache-oci";
  };

  outputs = { self, nixpkgs, nixcache }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nixcache.nixosModules.default
        {
          services.nixcache-proxy = {
            enable = true;
            repo = "zstg/styx";
            # With signing:
            publicKey = "styx-cache:HmPViDPq3YwE+znad4CWugaZYEhN9uCjKurAtmOwrZo=";
            # Without signing (personal use only):
            # requireSignatures = false;
          };
        }
        {
          environment.systemPackages = [
            (nixpkgs.legacyPackages.x86_64-linux.callPackage
              (./pkgs/limusic/package.nix) { })
          ];
        }
      ];
    };
  };
}   
