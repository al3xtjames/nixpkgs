{
  lib,
  stdenv,
  buildGoModule,
  fetchFromGitHub,
  fetchpatch,
  buildPackages,
  installShellFiles,
  versionCheckHook,
  makeWrapper,
  enableCmount ? true,
  fuse3,
  librclone,
  nix-update-script,
}:

let
  cgofuseDarwinPatch = fetchpatch {
    url = "https://github.com/al3xtjames/cgofuse/commit/7d19abfe94d6ae68d54d994e133298ac37651a5e.patch";
    hash = "sha256-T+DIYzzD5pRqQCjmAkDRSH+FraXalrzOR7hwPRy5RTk=";
  };
in
buildGoModule (finalAttrs: {
  pname = "rclone";
  version = "1.76.1";

  __structuredAttrs = true;

  outputs = [
    "out"
    "man"
  ];

  src = fetchFromGitHub {
    owner = "rclone";
    repo = "rclone";
    tag = "v${finalAttrs.version}";
    hash = "sha256-M3owQfXqx9MOiEeKKQ/JpEThtvCXYdSF1JeaunUW9uQ=";
  };

  vendorHash = "sha256-GBPi4LdRKDlSYCYXhvXBZSrSJYDOmX9eQQthmdHWcpQ=";

  overrideModAttrs = _: {
    postBuild = ''
      patch -p1 -i ${cgofuseDarwinPatch} -d vendor/github.com/winfsp/cgofuse
      substituteInPlace vendor/github.com/winfsp/cgofuse/fuse/host_cgo.go \
        --replace-fail "fuse.h" "fuse3/fuse.h"
    '';
  };

  subPackages = [ "." ];

  nativeBuildInputs = [
    installShellFiles
    makeWrapper
  ];

  buildInputs = lib.optional enableCmount fuse3;

  tags = [
    "fuse3"
    "noselfupdate"
  ]
  ++ lib.optionals enableCmount [ "cmount" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/rclone/rclone/fs.Version=${finalAttrs.src.tag}"
  ];

  postInstall =
    let
      rcloneBin =
        if stdenv.buildPlatform.canExecute stdenv.hostPlatform then
          "$out"
        else
          lib.getBin buildPackages.rclone;
    in
    ''
      installManPage rclone.1
      for shell in bash zsh fish; do
        ${rcloneBin}/bin/rclone genautocomplete $shell rclone.$shell
        installShellCompletion rclone.$shell
      done

      # filesystem helpers
      ln -s $out/bin/rclone $out/bin/rclonefs
      ln -s $out/bin/rclone $out/bin/mount.rclone
    ''
    +
      lib.optionalString (enableCmount && !stdenv.hostPlatform.isDarwin)
        # use --suffix here to ensure we don't shadow /run/wrappers/bin/fusermount3,
        # as the setuid wrapper is required as non-root on NixOS.
        ''
          wrapProgram $out/bin/rclone \
            --suffix PATH : "${lib.makeBinPath [ fuse3 ]}"
        '';

  nativeInstallCheckInputs = [
    versionCheckHook
  ];
  doInstallCheck = true;
  versionCheckProgram = "${placeholder "out"}/bin/${finalAttrs.meta.mainProgram}";
  versionCheckProgramArg = "version";

  passthru = {
    tests = {
      inherit librclone;
    };
    updateScript = nix-update-script { };
  };

  meta = {
    description = "Command line program to sync files and directories to and from major cloud storage";
    homepage = "https://rclone.org";
    changelog = "https://github.com/rclone/rclone/blob/v${finalAttrs.version}/docs/content/changelog.md";
    license = lib.licenses.mit;
    mainProgram = "rclone";
    maintainers = with lib.maintainers; [
      SuperSandro2000
    ];
  };
})
