{ ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./../../modules/core
  ];

  powerManagement.cpuFreqGovernor = "performance";

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = true;
  };
}
