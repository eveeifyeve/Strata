{
  lib,
  cmake,
  ninja,
  stdenv,
  #pyproject-nix,
  python3,

  cudaSupport ? false,
  cudaPackages ? { },

  rocmSupport ? false,
  rocmPackages ? { },
  rocmGpuTargets ? (rocmPackages.clr.localGpuTargets or rocmPackages.clr.gpuTargets or [ ]),
}:
let
  inherit (lib)
    cmakeBool
    cmakeFeature
    optionals
    ;

  #serve-project = pyproject-nix.lib.project.loadPyproject { projectRoot = ./serve; };
  effectiveStdenv = if cudaSupport then cudaPackages.backendStdenv else stdenv;

  cudaBuildInputs = with cudaPackages; [
    cudatoolkit
    libcublas
  ];

  rocmBuildInputs = with rocmPackages; [
    rocblas
    miopen
    rocm-runtime
    clr
  ];
in
effectiveStdenv.mkDerivation {
  pname = "strata-engine";
  version =
    let
      m = builtins.match ".*project\\([^)]*VERSION[[:space:]]+([0-9]+\\.[0-9]+(\\.[0-9]+)?).*" (
        builtins.readFile ../../engine/CMakeLists.txt
      );
    in
    if m != null then builtins.elemAt m 0 else "unknown";

  src = lib.cleanSource ../../.;
  sourceRoot = "engine";

  outputs = [
    "out"
    "dev"
  ];

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ optionals cudaSupport [
    cudaPackages.cuda_nvcc
    cudaPackages.setupCudaHook
  ];

  buildInputs = optionals cudaSupport cudaBuildInputs ++ optionals rocmSupport rocmBuildInputs;

  cmakeFlags =
    [
      (cmakeBool "STRATA_BUILD_TESTS" false)
      (cmakeBool "STRATA_ENABLE_SYCL" false)
      (cmakeBool "STRATA_BUILD_SPLIT" false)
    ]
    ++ optionals [
      (cmakeFeature "CMAKE_CUDA_ARCHITECTURES" cudaPackages.flags.cmakeCudaArchitecturesString)
      (cmakeBool "STRATA_ENABLE_CUDA" true)

      # Pascal/Volta (sm_60/70, e.g. Tesla P100) is refused by the CUDA backend
      # unless this is set; see cmake/backends/cuda.cmake.
      (cmakeBool "STRATA_EXPERIMENTAL_SM60" true)
    ]
    + optionals rocmSupport [
      (cmakeBool "STRATA_ENABLE_HIP" true)
      (cmakeFeature "CMAKE_HIP_ARCHITECTURES" (builtins.concatStringsSep ";" rocmGpuTargets))
    ];

  # Environment variables the build scripts expect
  env = lib.optionalAttrs cudaSupport {
    CUDA_HOME = "${cudaPackages.cudatoolkit}";
    CUDA_PATH = "${cudaPackages.cudatoolkit}";
  };

  installPhase = ''
    mkdir -p $out/bin

    # GPU engine (strata) — only built when a backend is on
    ${lib.optionalString (rocmSupport || cudaSupport) ''
      cp strata $out/bin/
      cp libstrata_kq.so $out/bin/
    ''}

    # Wrapper for server for developer environments. 
    mkdir -p $dev/bin
    makeWrapper ${python3}/bin/python3 $dev/bin/serve \
      --add-flags "$src/serve/server.py" \
      --prefix PYTHONPATH : "$src/serve" 

    # CPU-only CLI tools (built in every configuration)
    cp strata-gguf $out/bin/
    cp strata-dequant $out/bin/
    cp strata-plan $out/bin/
  '';

  meta = {
    description =
      "Inference of Qwen models in pure C/C++"
      + lib.optionalString cudaSupport ", with CUDA support"
      + lib.optionalString rocmSupport ", with ROCm support";
    homepage = "https://github.com/niko1221/strata";
    badPlatforms = optionals (cudaSupport || rocmSupport) lib.platforms.darwin; # Not supported on Darwin Platforms.
    platforms = lib.platforms.unix;
  };
}
