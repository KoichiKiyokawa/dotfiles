#!/bin/zsh -f
set -euo pipefail

directory=${0:A:h}
domain=com.abueammar.tinycast

/usr/bin/osascript - "$domain" >/dev/null <<'APPLESCRIPT'
on run argv
  set targetApp to application id (item 1 of argv)
  if targetApp is not running then return
  tell targetApp to quit
  repeat 10 times
    if targetApp is not running then return
    delay 1
  end repeat
  if targetApp is running then error "Tinycast did not quit"
end run
APPLESCRIPT

preferences=$(/usr/bin/defaults export "$domain" -)
current='[]'
if /usr/bin/plutil -type customCommands - <<< "$preferences" >/dev/null 2>&1; then
  current=$(/usr/bin/plutil -extract customCommands raw -expect data -o - - <<< "$preferences" |
    /usr/bin/base64 -D)
fi

merged=$(/usr/bin/jq -ec --slurpfile managed "$directory/custom-commands.json" '
  def unique_by_field(field):
    map(field | ascii_downcase) | length == (unique | length);

  def valid_commands:
    type == "array"
    and all(.[]; (.id | test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$"; "i"))
      and (.name | type == "string") and (.command | type == "string"))
    and unique_by_field(.id);

  if ($managed | length) != 1 or ($managed[0] | valid_commands | not) then
    error("Invalid tinycast/custom-commands.json")
  elif (valid_commands | not) then
    error("Unrecognized Tinycast command data")
  else
    reduce $managed[0][] as $command (.;
      ($command.id | ascii_downcase) as $id
      | if any(.[]; (.id | ascii_downcase) == $id) then
          map(if (.id | ascii_downcase) == $id then . + ($command | del(.id)) else . end)
        else . + [$command]
        end)
    | if unique_by_field(.name) then . else error("Duplicate Tinycast command name") end
  end
' <<< "$current")

hex=$(print -rn -- "$merged" | /usr/bin/xxd -p | /usr/bin/tr -d '\n')
/usr/bin/defaults write "$domain" customCommands -data "$hex"
/usr/bin/open -g -a /Applications/Tinycast.app
