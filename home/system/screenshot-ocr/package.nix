{
  callPackage,
  coreutils,
  curl,
  libnotify,
  tesseract,
  wl-clipboard,
  writeShellApplication,
}:
writeShellApplication {
  name = "screenshot-ocr";
  runtimeInputs = [
    coreutils
    curl
    libnotify
    (tesseract.override {enableLanguages = ["eng" "ces"];})
    wl-clipboard
  ];
  text = ''
    exec ${callPackage ../../../nixos/packages/nixy-tools {}}/bin/screenshot-ocr "$@"
  '';
}
