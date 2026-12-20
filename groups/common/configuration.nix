{ lib, ... }:
{
  options.services.hanix.fleet = {
    role = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "master" "slave" ]);
      default = null;
    };
    address = lib.mkOption { type = lib.types.nullOr lib.types.str; default = null; };
    groups = lib.mkOption { type = lib.types.listOf lib.types.str; default = [ ]; };
  };

  config = {
    system.stateVersion = "24.11";
    services.hanix.fleet.groups = [ "common" ];
    users.groups.hanix-agent = { };
    users.groups.hanix-controller = { };
    users.users.hanix-agent = {
      isSystemUser = true;
      group = "hanix-agent";
      shell = "/run/current-system/sw/bin/nologin";
    };
    users.users.hanix-controller = {
      isSystemUser = true;
      group = "hanix-controller";
      shell = "/run/current-system/sw/bin/nologin";
    };
  };
}
