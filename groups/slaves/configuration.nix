{ ... }:
{
  services.hanix.fleet.role = "slave";
  services.hanix.fleet.groups = [ "slaves" ];
  environment.etc."hanix/role".text = "slave";
}
