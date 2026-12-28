{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  fetchpatch,
  pkg-config,
  aws-lc,
  fuse3,
  openssl,
  versionCheckHook,
  nix-update-script,
  # FUSE support works on Darwin but requires macFUSE to be installed.
  fuseSupport ? !stdenv.hostPlatform.isDarwin,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "hf-mount";
  version = "0.15.0";

  src = fetchFromGitHub {
    owner = "huggingface";
    repo = "hf-mount";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vxZ1hu1aWrMKq5JhoDotjhZZ36ml0jyj5Hoi8JZtPL0=";
  };

  cargoHash = "sha256-vmIhEpU1Bl1pYQuhazMqRF21zS24aaQDh1ZGjEdTneo=";

  patches = [
    # Fix tests which invoke the hf-mount binaries with Cargo 1.100+:
    # https://github.com/huggingface/hf-mount/pull/286
    (fetchpatch {
      url = "https://github.com/al3xtjames/hf-mount/commit/eb88cb98f36e04ce22b36a4760761267ab37f216.patch";
      hash = "sha256-O1fTrG15+dckvsu9xuNyvWvOw0BfAH254Urdlz1eQwA=";
    })
  ];

  __structuredAttrs = true;

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    aws-lc
  ]
  ++ lib.optionals fuseSupport [
    # macfuse-stubs excludes `libfuse.pc` without this override.
    (if stdenv.hostPlatform.isDarwin then fuse3.override { isFuse3 = false; } else fuse3)
  ]
  ++ lib.optionals (!stdenv.hostPlatform.isDarwin) [
    openssl
  ];

  buildFeatures = [
    "nfs"
  ]
  ++ lib.optionals fuseSupport [
    "fuse"
  ];

  __darwinAllowLocalNetworking = true;

  sandboxProfile = lib.optionalString fuseSupport ''
    (allow file-read*
      (literal "/usr/local/lib/libfuse.2.dylib")
      (subpath "/Library/Filesystems/macfuse.fs"))
    (allow mach-lookup
      (global-name "com.apple.DiskArbitration.diskarbitrationd"))
  '';

  checkFlags = [
    # These tests require network access.
    "--skip=test_repo_fuse_read"
    "--skip=test_repo_overlay_local_persistence"
  ];

  doInstallCheck = true;

  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Mount Hugging Face Buckets and repos as local filesystems";
    homepage = "https://github.com/huggingface/hf-mount";
    downloadPage = "https://github.com/huggingface/hf-mount/releases/tag/${finalAttrs.src.tag}";
    changelog = "https://github.com/huggingface/hf-mount/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ al3xtjames ];
    mainProgram = "hf-mount";
  };
})
