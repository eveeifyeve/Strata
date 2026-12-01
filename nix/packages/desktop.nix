{
  rustPlatform,
  cargo-tauri,
  buildNpmPackage,
  importNpmLock,
  nodejs,
  ...
}:
let
  # Required as the hosting of the application
  frontend = buildNpmPackage {
    pname = "strata-frontend";
    version = "0.2.14";
    src = ../apps/host;

    npmDeps = importNpmLock {
      src = ../apps/host;
      hash = "sha256-Y64w7UCnm3ZOhabqLkITsbC8n0HqzGZmY4cOkV67U+M=";
    };

    npmConfigHook = importNpmLock.npmConfigHook;

    installPhase = ''
      runHook preInstall

      cp -r dist $out

      runHook postInstall
    '';
  };
in
rustPlatform.buildRustPackage {
  pname = "strata-desktop";
  version = "0.2.14";
  src = ../apps/desktop;

  cargoLock.lockFile = ../apps/desktop/src-tauri/Cargo.lock;

  nativeBuildInputs = [
    cargo-tauri.hook
  ];

  patchPhase = ''
    runHook prePatch 

    cp ${nodejs}/bin/node resources/node/node

    # TODO(eveeifyeve): subsitute host directory for $src/dist, Reason: rushed
    cp -r ${frontend} ./dist/frontend
    cp -r ${../apps/host/server}/. ./dist/server/


    # TODO(eveeifyeve): remove and place the placeholders with nix. Reason: rushed
    mkdir -p resources/node resources/control resources/harness resources/engine-bundle

    # TODO(eveeifyeve): remove this example and replace it something better like subsituteInPlace hook. Reason: rushed
    # sed -i 's|"../../host/dist"|"../host/dist"|' tauri.conf.json
    # sed -i 's|"../../host/server"|"../host/server"|' tauri.conf.json
    # sed -i 's|"../../host/package.json"|"../host/package.json"|' tauri.conf.json

    runHook postPatch
  '';
}
