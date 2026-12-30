# Throwaway SSH host key for the initrd in test VMs
{ runCommand, openssh }:
runCommand "test-initrd-host-key" { nativeBuildInputs = [ openssh ]; } ''
  mkdir $out
  ssh-keygen -q -t mldsa44-ed25519 -N "" -C test -f $out/key
''
