{
  libsignal-ffi,
  fetchFromGitHub,
}:
libsignal-ffi.overrideAttrs {
  version = "0.109.1";
  src = fetchFromGitHub {
    owner = "signalapp";
    repo = "libsignal";
    rev = "10415b1cce9e96880e6c0161d0380ec133790efc";
    fetchSubmodules = true;
    hash = "sha256-dB7hegSf99fCsrjHM/7OdXthckTf7gm31vzic0vJqFo=";
  };
  cargoHash = "sha256-UU8RNwaikOgjoHbYIkFuYJgVMx6k7kpiTxdz1xaW/94=";
}
