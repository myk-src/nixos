
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    ## KiCAD
    kicad
    verilator
    pkgsCross.riscv64-embedded.buildPackages.gcc
    surfer
    gtkwave
  ];
}
