#!/bin/sh
printf '\033c\033]0;%s\a' TibiaLikeRPG
base_path="$(dirname "$(realpath "$0")")"
"$base_path/TibiaLikeRPG_v2.x86_64" "$@"
