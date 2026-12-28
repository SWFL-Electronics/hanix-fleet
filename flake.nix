{
  description = "Canonical HaNix fleet template";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    hanix.url = "github:SWFL-Electronics/hanix/42a43dc46b6feaa3dabd2faa0cddc0ec86f4ff5e";
    registry.url = "github:SWFL-Electronics/hanix-registry/98ea3c27dc240154c7a50b41915ab162cf49a16b";
    registry.inputs.nixpkgs.follows = "nixpkgs";
    registry.inputs.hanix.follows = "hanix";
    sops-nix.url = "github:Mic92/sops-nix/932e54d6ce2b7ed635f4d634562b69904553e78f";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, hanix, registry, sops-nix, ... }:
    let
      system = "x86_64-linux";
      nodeEntries = builtins.readDir ./nodes;
      nodeDirectories = builtins.filter (name: nodeEntries.${name} == "directory")
        (builtins.attrNames nodeEntries);
      nodeNames = builtins.filter
        (name: builtins.pathExists (./nodes + "/${name}/configuration.nix"))
        nodeDirectories;
      groupEntries = builtins.readDir ./groups;
      groupDirectories = builtins.filter (name: groupEntries.${name} == "directory")
        (builtins.attrNames groupEntries);
      groupNames = builtins.filter
        (name: builtins.pathExists (./groups + "/${name}/configuration.nix"))
        groupDirectories;
      validName = name: builtins.match "[a-z][a-z0-9-]*[a-z0-9]$|[a-z]" name != null;
      nodeConfiguration = name: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit hanix; };
        modules = [
          hanix.nixosModules.default
          registry.nixosModules.default
          sops-nix.nixosModules.sops
          (./nodes + "/${name}/configuration.nix")
          ({ config, ... }: {
            system.configurationRevision = revision;
            environment.etc."hanix/fleet-revision".text = revision;
            environment.etc."hanix/desired-manifest.json".text = builtins.toJSON manifest;
            assertions = [
              {
                assertion = config.services.hanix.fleet.role != null;
                message = "node ${name} must import exactly one master or slave role group";
              }
              {
                assertion = config.services.hanix.fleet.address != null;
                message = "node ${name} must declare its host address";
              }
              {
                assertion = builtins.elem "common" config.services.hanix.fleet.groups;
                message = "node ${name} must import groups/common";
              }
              {
                assertion = builtins.elem
                  (if config.services.hanix.fleet.role == "master" then "masters" else "slaves")
                  config.services.hanix.fleet.groups;
                message = "node ${name} role group does not match its role";
              }
              {
                assertion = builtins.all (group: builtins.elem group groupNames)
                  config.services.hanix.fleet.groups;
                message = "node ${name} declares an unknown group name";
              }
              {
                assertion = builtins.length config.services.hanix.fleet.groups
                  == builtins.length (nixpkgs.lib.unique config.services.hanix.fleet.groups);
                message = "node ${name} imports a group more than once";
              }
            ];
          })
        ];
      };
      configurations = builtins.listToAttrs (map (name: {
        inherit name;
        value = nodeConfiguration name;
      }) nodeNames);
      revision = self.sourceInfo.rev or self.rev or "dirty";
      nodeHostnames = map (name: (nodeConfig name).networking.hostName) nodeNames;
      nodeAddresses = map
        (name: (nodeConfig name).services.hanix.fleet.address)
        nodeNames;
      appNames = builtins.attrNames registry.hanixApps;
      nodeConfig = name: configurations.${name}.config;
      appSettings = node: app: (nodeConfig node).services.hanix.hanixapp.${app};
      enabledApps = builtins.filter
        (app: builtins.any (name: (appSettings name app).enabled) nodeNames)
        appNames;
      appManifest = app:
        let
          descriptor = registry.hanixApps.${app};
          enabledNode = builtins.head
            (builtins.filter (name: (appSettings name app).enabled) nodeNames);
          settings = appSettings enabledNode app;
          placement = settings.placement;
          eligibleNodes = builtins.filter
            (name:
              let node = nodeConfig name;
              in node.services.hanix.fleet.role == "slave"
                && (appSettings name app).enabled
                && (placement.nodes == [ ] || builtins.elem name placement.nodes)
                && (placement.groups == [ ] || builtins.any
                  (group: builtins.elem group node.services.hanix.fleet.groups)
                  placement.groups))
            nodeNames;
        in (registry.applicationManifest descriptor settings) // {
          inherit eligibleNodes;
        };
      manifest = {
        schemaVersion = 1;
        inherit revision;
        applications = map appManifest enabledApps;
        nodes = map (name: {
          hostname = name;
          role = (nodeConfig name).services.hanix.fleet.role;
          groups = (nodeConfig name).services.hanix.fleet.groups;
          applications = map (app: (appManifest app).instanceId) (builtins.filter
            (app: (appSettings name app).enabled)
            enabledApps);
        }) nodeNames;
      };
      sampleAppName = builtins.head appNames;
      sampleManifest = builtins.head manifest.applications;
      masterManifest = builtins.head
        (builtins.filter (node: node.role == "master") manifest.nodes);
      consistentApps = builtins.all (app:
        let
          descriptor = registry.hanixApps.${app};
          expected = (appManifest app).specDigest;
        in builtins.all (name:
          let settings = appSettings name app;
          in !settings.enabled
            || (registry.applicationManifest descriptor settings).specDigest == expected
        ) nodeNames
      ) enabledApps;
      pinnedSlave = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit hanix; };
        modules = [
          hanix.nixosModules.default
          registry.nixosModules.default
          sops-nix.nixosModules.sops
          ./nodes/sample-slave/configuration.nix
          { services.hanix.hanixapp.${sampleAppName}.placement.nodes = [ "sample-slave" ]; }
        ];
      };
      invalidNodes = builtins.filter
        (name: !(builtins.pathExists (./nodes + "/${name}/configuration.nix")))
        nodeDirectories;
      invalidGroups = builtins.filter
        (name: !(builtins.pathExists (./groups + "/${name}/configuration.nix")))
        groupDirectories;
    in
    assert nodeNames != [ ];
    assert invalidNodes == [ ];
    assert invalidGroups == [ ];
    assert builtins.all validName nodeNames;
    assert builtins.all validName groupNames;
    assert builtins.all
      (name: (nodeConfig name).networking.hostName == name)
      nodeNames;
    assert builtins.length nodeHostnames
      == builtins.length (nixpkgs.lib.unique nodeHostnames);
    assert builtins.length nodeAddresses
      == builtins.length (nixpkgs.lib.unique nodeAddresses);
    assert consistentApps;
    {
      nixosConfigurations = configurations;
      hanixManifest = manifest;
      templates.default = {
        description = "Canonical HaNix fleet with explicit group-based nodes";
        path = ./.;
      };
      packages.${system}.hanix = hanix.packages.${system}.default;
      checks.${system} = {
        nodeIdentity = nixpkgs.legacyPackages.${system}.runCommand
          "hanix-fleet-node-identity" { } ''
          test "${toString (builtins.length nodeHostnames)}" = \
            "${toString (builtins.length (nixpkgs.lib.unique nodeHostnames))}"
          test "${toString (builtins.length nodeAddresses)}" = \
            "${toString (builtins.length (nixpkgs.lib.unique nodeAddresses))}"
          touch $out
        '';
        templateLayout = nixpkgs.legacyPackages.${system}.runCommand "hanix-fleet-template-layout" { } ''
          test -f ${./groups/common/configuration.nix}
          test -f ${./groups/masters/configuration.nix}
          test -f ${./groups/slaves/configuration.nix}
          test -f ${./groups/workload/configuration.nix}
          test -f ${./templates/node/configuration.nix}
          test ! -e ${./.}/configuration.nix
          touch $out
        '';
        groupComposition = nixpkgs.legacyPackages.${system}.runCommand "hanix-fleet-group-composition" { } ''
          test "${configurations.sample-master.config.services.hanix.fleet.role}" = master
          test "${configurations.sample-slave.config.services.hanix.fleet.role}" = slave
          test "${if builtins.elem "workload" configurations.sample-slave.config.services.hanix.fleet.groups then "yes" else "no"}" = yes
          test "${if builtins.any (app: (appSettings "sample-slave" app).enabled) appNames then "yes" else "no"}" = yes
          test "${configurations.sample-master.config.fileSystems."/".fsType}" = zfs
          test "${configurations.sample-slave.config.fileSystems."/".fsType}" = zfs
          test "${if configurations.sample-master.config.services.hanix.agent.enable then "yes" else "no"}" = yes
          test "${if configurations.sample-slave.config.services.caddy.enable then "yes" else "no"}" = yes
          test "${toString configurations.sample-master.config.systemd.services.hanix-controller.serviceConfig.Restart}" = on-failure
          test "${builtins.head pinnedSlave.config.services.hanix.hanixapp.${sampleAppName}.placement.nodes}" = sample-slave
          touch $out
        '';
        manifest = nixpkgs.legacyPackages.${system}.runCommand "hanix-fleet-desired-manifest" { } ''
          test "${manifest.revision}" = ${revision}
          test "${builtins.head sampleManifest.eligibleNodes}" = sample-slave
          test "${toString (builtins.stringLength sampleManifest.specDigest)}" = 64
          test "${toString (builtins.length masterManifest.applications)}" = 0
          test -e ${configurations.sample-slave.config.environment.etc."hanix/apps/${sampleManifest.instanceId}.json".source}
          touch $out
        '';
      };
    };
}
