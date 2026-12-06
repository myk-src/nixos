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

  services.tailscale = {
    enable = true;
    openFirewall = true;
  };
  services.resolved.enable = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
}
