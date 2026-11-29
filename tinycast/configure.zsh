#!/bin/zsh -f
set -euo pipefail

domain=com.abueammar.tinycast
preferences=$(/usr/bin/defaults export "$domain" -)
current='[]'
if /usr/bin/plutil -type customCommands - <<< "$preferences" >/dev/null 2>&1; then
  current=$(/usr/bin/plutil -extract customCommands raw -expect data -o - - <<< "$preferences" |
    /usr/bin/base64 -D)
fi

merged=$(/usr/bin/jq -esc '
  if length != 2 or any(.[]; type != "array") then error("Expected two command arrays") else add end
  | INDEX(.[]; .id | ascii_downcase) | [.[]]
  | if all(.[]; (.command | type) == "string")
      and length == (unique_by(.name | ascii_downcase) | length)
    then . else error("Invalid command or duplicate name") end
' - "${0:A:h}/custom-commands.json" <<< "$current")
hex=$(print -rn -- "$merged" | /usr/bin/xxd -p | /usr/bin/tr -d '\n')
/usr/bin/defaults write "$domain" customCommands -data "$hex"
