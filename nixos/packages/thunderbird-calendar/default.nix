{pkgs}: let
  python = pkgs.python3.withPackages (p: [p.icalendar p.recurring-ical-events]);
in
  pkgs.stdenvNoCC.mkDerivation {
    pname = "thunderbird-calendar";
    version = "1";
    src = ./.;
    nativeBuildInputs = [python pkgs.makeWrapper];
    doCheck = true;
    checkPhase = ''
      python3 events-test.py
    '';
    installPhase = ''
      install -Dm644 events.py $out/libexec/events.py
      makeWrapper ${python}/bin/python3 $out/bin/thunderbird-calendar \
        --add-flags $out/libexec/events.py
    '';
    meta.mainProgram = "thunderbird-calendar";
  }
