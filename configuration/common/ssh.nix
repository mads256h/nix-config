{
  pkgs,
  config,
  ...
}:
let
  strongModuli =
    pkgs.runCommand "moduli-strong"
      {
        nativeBuildInputs = [ pkgs.gawk ];
      }
      ''
        awk '$5 >= 3071' ${config.services.openssh.package}/etc/ssh/moduli > $out
      '';
in
{
  users.users.mads.openssh.authorizedKeys.keys = [
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQCeCSo+ztID41jlKZIy++UdhacKy0I4A/qqCWBBU1RP1NnoKdMcFqXyKJFLsltpuTuWKf9WnTgT+KCidMR8Foysdic5i7lGy4TMP8sa+RqNVUhLM93fM7YHrmGZHVbrg0rNVKnbFv/0lDZLiyp/l7B7vmuBtE3pCYW7nbFvoje+5pWDrpFL16qAFgIM5i3Ly9adkkObVw1Nz4tkjS5i6AJQc5ZYFzipVl5XU9NHdxg2SQrXokeX59AEN0UaUuUm/Ft0Mxyu01MyuHcqLK/b2netJrF/THj4bYu629IqDe+FT+APihhlvp40WI8Py9/dl6OSzB35XaQ1X60WBfqgLFgu6vM3NgItzVjRjb72paJ6YdVkhMJZezMdJxKfxrLXJPTLQELhETB0mFtM4tMb2Mh43Jp3oWPLg9ZtFEcKlafAWuHpbRHRsjD58UawrB3M/uq8+T+jmlh9CSRdcjIlf+Oz1AANk2rU/voUE8jhzeRLOwLNEahAb1d5mBLklOK9351gzRmYJxPuggdR0EiRchE59JiSUAmGxky0bHyOfOoqdLkd5cIxmv8FTqY2BXvHJhe8DpWaxYt/rR9ckTiNyJ+XgkvpGMDbwpoJBh1ELmZ2Iy3mg/r2Gmw83eK4w+q+Wzz3Nhm8flVikL+DAwPnfV8dObzyC62LNTWos1Gb+lY7Aw== mads@DESKTOP-MADS"
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC+dpaPAPx8PiwvhUSKmVf1IGWpFcGGNP3suSaxgy+Cxd0EuqpSZekFbO9RliGHt/yE9/u1MeNjntvwfO95bEIYkq9n12jiGKTdG+Qt6SI7IesE/UrPK/yHe2QogjAaUU6I5rAigCIM9Q7FYosU0nsWWQMjdkbyQ0OtquT3Me5NXOWhFWXRZr/molgO3EQKI4ElSUDlWgp9fJLALGE+3Jp88coPnp+yfxI2UqMY6VyranYBaiIbKv27YlaqMkhh21DNYh+smQCoz4DuSNEZiqrmLFGZoqBEO5qptu+HfIRsLwtBAKYu5s2ucZmjlF54BoRwfzDvAMuvZs6o2AB+TDBw+OANUBH4SLiD/9oBOyvCeNzFQuUViElCBI+QGbdgtXUWc6gwmMYX0lxfbIgcnmkeQL0GL4floawXWg48hvKMhuEvW8WimTHiZBi8f1ZxYaTs57BLmdEynvOSwi2ODhGMjT1au11bo5O2s9AtfQfgl57br7FSgsCzBMstcNsS3S/NcngYA5VXVwPBR1KyJVFicxcGbHRf0fbfdI1GQWgAV2fbxGmDDrqW7IH6w4SAR+6bYqNOEv51ijVvNXU9cBJQ5qlH7hj7TJpEWn5UR7LdTm96lCsaa5AICOlfkXppiOq8qRACkd1TqcT9Dq30fzuFND3Xghg8cuZ9P6zv700uyQ== mads@laptop-mads"
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAOINOebWUjmcOnV1awHbBXwim2wpXUzNKmRSkNeDdKoyYkbzSrVFtfNN/0vn4X7tvEvsWeDHos8vYO+SOT1EW3CzvzfQ5DSUMwXlSKVn+ZSlfukIrXUXcYpyUe+qS89ouUepX/3w3GyUMDM/SluPY71L7LFyoVmQGaBYg4qrnthhAK2/LcJtdMC25TvdYwcQvzvnXrXOts0Ojn7FX1/yjL88GwG3i8RlfDowHyiMDmZKRjb6z7atphwRBuy/D5rjqFB5gm3O2edJQtl2o2vNex9yL9O0/ozMtX9/6lGR9tV0F48I68yiICwMSBpCJolOUo7tsQc7BHK2KaG67di+TlDQXRARnl/TT/pOx87rsBfGcbYzx/JatVLHPWVS3muOVvE24EJjUZOvXWzU1tVGSdcZKeDPXBTtCNMLf8kgjYCu+H2edDvASZ+dMHx3TqPm17rujEBQesG4psBc3AAQQOBCcJlLyVZlzwZpPagDula4x1EnPAcoE6uXRW1SFa1cer77obto0daFX7b20bx6Hf+O+kdViKElNTeAI4H+TEYIHKwkOHz+Zi2y5NmPT9aQpz6+p96aj/l52tRD/MHw1TGgI3aQgKZH8TmPzyHOcahY2KWGUqRnONSMONnFKjitY3pPmy1zpOMji853nXTDuhAOwatUyGkVgn/of2km4d6vuRElaDfxt0PQBl/3XeT8B+14oVgyFuqwm+4i0Vo15HESLm94hSAkw2W1YnYwun5dpdN9R79jNAgr25oe9ZmE7FgmnbBYR9PoCLKr2RGLF+nz6+duS54PmaxywfQ9kUHbAhBOpqCybkCFa/aV5E3iN5+Bl1mOVOTJRjM/jelSYagYlIaGDESeXPd4jlM1hT914CciRKgdW79pPhuufYIWo5Wgn3b+yvJKCZ9TlLtVG+6+m2aNXwjNo2GhPN8th6yJcvecEiwPOqhs3FaNuI1b595e3sVKGHe3eJSAeEqjJCu2EMEmzwhBw3C6hDMoOWFtqEe4V1KyK5+gSXzWOUrRSEpJawkHAdmBGD5t4lzxsZHRMdoOkoPwkGUjwcpY3LLBohMkTA4b1mvtVSQCfi0eEOvp5nG3uWJBaFy6sNjGWVA5HhRjiPiCTIwhx46sqhIsSTirNfs1q5jhwPwuMNxkfzT0nk3HWIZZP9eFBJsqV3Da5VUoFdhoy8mYeZI1ND1Wt/yHHXGVNLTkgObjqmmY3j3c6H3NdIpk0IUYta3Yw9/Lm8/WHbUGXMrPsE+fHNZrP/U6PYcaAIkwRh1DtymoP8laxzp5hV9ie0nsJW6i1LAhjyh3plUDXJhujhwhWi5gN2PvYoXomfGYT5tzpauXKTfgxxI+Zi7wbK/OVYnD6Ew1SDcVSycxSHM3hSWdMS5y7vX96qvpOSA2dwA2qErHfGqBC3hIYgJ1E5DxeEyylGprFpC5KNBR/vaA090sjxMjtVZ0COtE1VBJBwqZnFHR7AHQI5oi+hBBLYFiSV9SLn+YJ56XaLgX7dbb7YAyOwVEZZLeObO6UjiMxXhXIXgImXhkJZidr3gY3A//MZLW7Y9D9tJRL2b3gytoGR/Z/o0gCLz1gNP5Ypaqic6fcXCEXMps+LU9sQ5Xf1JcIutWqHfFVrTQMzXeHjsH7OCqrBMwhn4GWSCkiC7GPRXGjll1ZS8ZkVgMqRjQ+e8VDy8hJWmplUR/UTBk7aj2pCJs1HeCfEQDIJnfansqXgGH73DFrvAHOCl+vIio0TtQODksBc7M+vaw6tboC3egGXIAwRAF16Zu0PjB6g5Ug3MxB0CPd mads@nixos"
  ];

  services.openssh = {
    enable = true;
    hostKeys = [
      {
        path = "/etc/ssh/ssh_host_mldsa44-ed25519_key";
        type = "mldsa44-ed25519";
      }
    ];
    settings = {
      # Hardening options
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;

      # Restrict algorithms to only very secure ones
      KexAlgorithms = [
        "mlkem768x25519-sha256"
        "sntrup761x25519-sha512"
      ];
      Ciphers = [
        "chacha20-poly1305@openssh.com"
        "aes256-gcm@openssh.com"
      ];
      Macs = [
        "hmac-sha2-512-etm@openssh.com"
      ];
      HostKeyAlgorithms = "ssh-mldsa44-ed25519";

      ModuliFile = "${strongModuli}";

      # Log user fingerprints for audit purposes
      LogLevel = "VERBOSE";
    };
  };
}
