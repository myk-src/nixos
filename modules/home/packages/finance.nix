{ config, pkgs, inputs, ... }:
let
  mykPkgs = inputs.myk.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  home.packages = [
    mykPkgs.myk-tui
    mykPkgs.myk-vaultd
    mykPkgs.myk-collector
  ];

  home.sessionVariables = {
    MYK_IMAP_USER = "michaelyyim@gmail.com";
    MYK_IMAP_PASS_FILE = "${config.home.homeDirectory}/.local/share/myk/imap.secret";
  };
}
