{}:

stdenv.mkDerivation (rec {
    pname = "strata";
    version = "0.1.59.1";
    src = ../.;
    mainProgram = "${pname}";

    nativeBuildInputs = [
      appPythonEnv
      pkgs.makeWrapper
      pkgs.cudaPackages_12_9.cudatoolkit # headers + libs for engine build
      pkgs.cudaPackages_12_9.cuda_nvcc # nvcc compiler
      pkgs.gcc14 # host compiler (nvcc rejects GCC > 14)
      
    ];

    # CUDA environment for setup.py engine compilation
    # The Nix CUDA split: nvcc is in cuda_nvcc, headers/libs in cudatoolkit
    env = {
      STRATA_NVCC = "${pkgs.cudaPackages_12_9.cuda_nvcc}/bin/nvcc";
      CUDA_PATH = "${pkgs.cudaPackages_12_9.cudatoolkit}";
      CUDA_HOME = "${pkgs.cudaPackages_12_9.cudatoolkit}";
    };

    installPhase = ''
      export HOME=$TMPDIR

      mkdir -p $out/bin
      mkdir -p $out/share/${pname}

      mkdir -p $out/bin/${pname}-env
      for f in ${appPythonEnv}/bin/*; do
        ln -s "$f" "$out/bin/${pname}-env/"
      done

      mkdir -p $out/share/${pname}
      tar -cf - -C ${../serve} . | tar -xf - -C $out/share/${pname}/
      chmod -R u+w $out/share/${pname}

      # Copy setup.py and requirements files for setup command
      cp -f ${../setup.py} $out/share/${pname}/setup.py
      cp -f ${./requirements.bak.txt} $out/share/${pname}/requirements.bak.txt

      cat > $out/bin/${pname} <<'LAUNCHER'
      #!@BASH@
      exec @OUT@/bin/@NAME@-env/python3 @OUT@/share/@NAME@/server.py "$@"
      LAUNCHER
      sed -i 's|@BASH@|@BASHVAL@|' $out/bin/${pname}
      sed -i "s|@BASHVAL@|${pkgs.bash}/bin/bash|" $out/bin/${pname}
      sed -i "s|@OUT@|$out|g" $out/bin/${pname}
      sed -i "s|@NAME@|${pname}|g" $out/bin/${pname}
      chmod +x $out/bin/${pname}
    '';

    meta = with lib; {
      description = "Strata - Python server environment (uv2nix locked)";
      platforms = platforms.all;
    };
  });

