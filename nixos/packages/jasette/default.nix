{
  lib,
  buildGoModule,
  fetchzip,
  sourceInfo ? builtins.fromJSON (builtins.readFile ./source.json),
}:
buildGoModule {
  pname = "jasette-server";
  inherit (sourceInfo) version;
  src = fetchzip {
    url = "https://codeload.github.com/jguernon/jasette/tar.gz/${sourceInfo.rev}";
    extension = "tar.gz";
    inherit (sourceInfo) hash;
  };
  modRoot = "serveur";
  inherit (sourceInfo) vendorHash;
  env.CGO_ENABLED = "0";
  patches = [./local-client.patch ./desktop-notifications.patch];
  postPatch = ''
    cp ${./local-client.go} serveur/local_client.go
    cp ${./local-client-test.go} serveur/local_client_test.go
    cp ${./desktop-notifications.go} serveur/desktop_notifications.go
    cp ${./desktop-notifications-test.go} serveur/desktop_notifications_test.go
  '';
  subPackages = ["."];
  ldflags = ["-s" "-w"];
  postInstall = ''
    mv $out/bin/serveur $out/bin/jasette-serveur
  '';
  meta = {
    description = "Local Jasette messaging server";
    homepage = "https://github.com/jguernon/jasette";
    license = lib.licenses.agpl3Plus;
    mainProgram = "jasette-serveur";
    platforms = lib.platforms.linux;
  };
}
