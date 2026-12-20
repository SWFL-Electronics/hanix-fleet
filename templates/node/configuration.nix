{ ... }:
{
  imports = [
    ../../groups/common/configuration.nix
    ../../groups/slaves/configuration.nix
  ];
  networking.hostName = "replace-me";
  services.hanix.fleet.address = "192.0.2.10";
}
