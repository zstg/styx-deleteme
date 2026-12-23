{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }: {
    packages.x86_64-linux = {
      limusic = nixpkgs.legacyPackages.x86_64-linux.callPackage (../pkgs/limusic/package.nix) { };
      stig-plymouth = nixpkgs.legacyPackages.x86_64-linux.callPackage (../pkgs/stig-plymouth/package.nix) {
          themeName = "stig-plymouth";
          primaryHex = "#77b6e1";
          secondaryHex = "#4d6fb7";
          bgHex = "#000000";
          frames = 36;
          size = 256;
          logoFile = null;
          logoHeight = 108;
          labelText = "";
          labelFont = null;
        };
    };
  };
}
