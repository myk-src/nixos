{
  inputs,
  pkgs,
  system,
  ...
}:
{
  _2048 = pkgs.callPackage ./2048 { stdenv = pkgs.gcc14Stdenv; };
  fetch = pkgs.callPackage ./fetch { };
  maple-mono-custom = pkgs.callPackage ./maple-mono { inherit inputs; };
  pomo = pkgs.callPackage ./pomo { };
  space-grotesk = pkgs.callPackage ./space-grotesk { };
}
