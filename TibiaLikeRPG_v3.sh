#!/bin/sh
printf '\033c\033]0;%s\a' TibiaLikeRPG
base_path="$(dirname "$(realpath "$0")")"
"$base_path/TibiaLikeRPG_v3.x86_64" "$@"
