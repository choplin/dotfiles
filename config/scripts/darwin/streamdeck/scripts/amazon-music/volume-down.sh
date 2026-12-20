#!/usr/bin/env bash

set -eux

/opt/homebrew/bin/sendkeys send -a "Amazon Prime Music" --targeted --no-activate --initial-delay 0 -c "<c:down:option,shift>"
