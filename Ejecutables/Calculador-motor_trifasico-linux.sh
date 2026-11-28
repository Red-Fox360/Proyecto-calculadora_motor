#!/bin/sh
printf '\033c\033]0;%s\a' Caclculadora-de-motor_trifasico
base_path="$(dirname "$(realpath "$0")")"
"$base_path/Calculador-motor_trifasico-linux.x86_64" "$@"
