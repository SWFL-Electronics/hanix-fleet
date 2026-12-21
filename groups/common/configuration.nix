{ config, hanix, lib, pkgs, ... }:
{
  options.services.hanix.fleet = {
    role = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "master" "slave" ]);
      default = null;
    };
    address = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
    groups = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
    interface = lib.mkOption { type = lib.types.str; default = "eth0"; };
    vip = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
    vipPeers = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
    vipPriority = lib.mkOption { type = lib.types.ints.between 1 254; default = 100; };
    domain = lib.mkOption { type = lib.types.str; default = "example.invalid"; };
  };

  config = {
    system.stateVersion = "24.11";
    services.hanix.fleet.groups = [ "common" ];
    boot.supportedFilesystems = [ "zfs" ];
    boot.initrd.supportedFilesystems = [ "zfs" ];
    boot.initrd.kernelModules = [ "zfs" ];
    boot.zfs.forceImportRoot = true;
    boot.kernelParams = [ "root=ZFS=zroot/root" ];
    fileSystems."/nix" = { device = "zroot/nix"; fsType = "zfs"; };
    fileSystems."/home" = { device = "zroot/home"; fsType = "zfs"; };
    networking.useDHCP = false;
    services.openssh.enable = true;
    networking.firewall.allowedTCPPorts = [ 22 2379 2380 ];
    services.hanix.agent = {
      enable = true;
      command = [
        "${hanix.packages.${pkgs.system}.default}/bin/hanix-agent"
        "--node-id" config.networking.hostName
        "--hostname" config.networking.hostName
        "--role" config.services.hanix.fleet.role
        "--address" config.services.hanix.fleet.address
      ];
    };
    users.groups.hanix-agent = { };
    users.users.hanix-agent = {
      isSystemUser = true;
      group = "hanix-agent";
      shell = "/run/current-system/sw/bin/nologin";
    };
  };
}
