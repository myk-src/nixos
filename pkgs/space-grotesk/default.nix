{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

stdenvNoCC.mkDerivation {
  pname = "space-grotesk";
  version = "2.0.0";

  src = fetchurl {
    url = "https://github.com/floriankarsten/space-grotesk/releases/download/2.0.0/SpaceGrotesk-2.0.0.zip";
    hash = "sha256-U7QVV31BOSSFVTAHEL6g0mjHpb5nuT3lO3FqlzbKv/0=";
  };

  nativeBuildInputs = [ unzip ];

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  unpackPhase = ''
    runHook preUnpack
    unzip -q "$src"
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 SpaceGrotesk-2.0.0/ttf/static/*.ttf -t "$out/share/fonts/truetype"
    runHook postInstall
  '';

  meta = with lib; {
    description = "Proportional geometric sans-serif variant of Space Mono by Florian Karsten";
    homepage = "https://github.com/floriankarsten/space-grotesk";
    license = licenses.ofl;
    platforms = platforms.all;
  };
}
