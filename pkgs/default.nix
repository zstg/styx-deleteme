{ system ? builtins.currentSystem }:

let
  pkgs = import <nixpkgs> { inherit system; };
in
{
  limusic = pkgs.callPackage ./limusic/package.nix { };
  stig-plymouth = pkgs.callPackage ./stig-plymouth/package.nix { };
}   
