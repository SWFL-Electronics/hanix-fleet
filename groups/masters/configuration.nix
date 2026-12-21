{ config, hanix, lib, pkgs, ... }:
{
  services.hanix.fleet.role = "master";
  services.hanix.fleet.groups = [ "masters" ];
  environment.etc."hanix/role".text = "master";
  users.groups.hanix-controller = { };
  users.users.hanix-controller = {
    isSystemUser = true;
    group = "hanix-controller";
    shell = "/run/current-system/sw/bin/nologin";
  };
  systemd.services.hanix-controller = {
    description = "HaNix fleet controller";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" "hanix-etcd.service" ];
    requires = [ "hanix-etcd.service" ];
    serviceConfig = {
      ExecStart = "${hanix.packages.${pkgs.system}.default}/bin/hanix-controller --controller-id ${config.networking.hostName} --session-id ${config.networking.hostName}-session";
      User = "hanix-controller";
      Group = "hanix-controller";
      Restart = "on-failure";
      RestartSec = "5s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
    };
  };
}
