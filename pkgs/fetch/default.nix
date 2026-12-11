{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation {
  pname = "fetch";
  version = "2.3.0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "areofyl";
    repo = "fetch";
    rev = "3430aa9";
    hash = "sha256-arKQo5aGeSx3EbDr7fj90CeZxShsqwF36WRXw4TYWyc=";
  };

  patches = [ ./fix-dmi-board-fallback.patch ];

  makeFlags = [
    "CC=${stdenv.cc.targetPrefix}cc"
    "PREFIX=$(out)"
  ];

  meta = with lib; {
    description = "Animated 3D spinning distro logo fetch tool for the terminal";
    homepage = "https://github.com/areofyl/fetch";
    license = licenses.isc;
    platforms = platforms.unix;
    mainProgram = "fetch";
  };
}
