{callPackage, ...} @ args:
# Forwards override arguments (pname, channel, commandLineArgs, ...) used by
# the channel variants (canary/development/ptb/stable).
callPackage ./package.nix (builtins.removeAttrs args ["callPackage"])
