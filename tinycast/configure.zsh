#!/bin/zsh -f
set -euo pipefail
domain=com.abueammar.tinycast
running() { /usr/bin/osascript -e "set appID to \"$domain\"" -e 'application id appID is running'; }
/usr/bin/osascript -e "set appID to \"$domain\"" -e 'if application id appID is running then tell application id appID to quit'
while (( SECONDS < 10 )) && [[ $(running) == true ]]; do
  /bin/sleep 1
done
[[ $(running) == false ]] || { print -u2 "Tinycast did not quit"; exit 1; }
preferences=$(/usr/bin/defaults export "$domain" -)
current='[]'
if /usr/bin/plutil -type customCommands - <<< "$preferences" >/dev/null 2>&1; then
  current=$(/usr/bin/plutil -extract customCommands raw -expect data -o - - <<< "$preferences" | /usr/bin/base64 -D)
fi
hex=$(/usr/bin/jq -esc '
  if length != 2 or any(.[]; type != "array") then error("Expected two command arrays") else add end
  | INDEX(.[]; .id | ascii_downcase) | [.[]]
  | if all(.[]; (.command | type) == "string") and (map(.name | ascii_downcase) | length == (unique | length)) then . else error("Invalid command or duplicate name") end
' - "${0:A:h}/custom-commands.json" <<< "$current" | /usr/bin/xxd -p | /usr/bin/tr -d '\n')
/usr/bin/defaults write "$domain" customCommands -data "$hex"
