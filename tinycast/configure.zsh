#!/bin/zsh -f
set -euo pipefail

directory=${0:A:h}
domain=com.abueammar.tinycast
if ! [[ "$HOME/.config/tinycast/settings.json" -ef "$directory/settings.json" ]]; then
  print -u2 "Tinycast settings.json must be linked before applying settings."
  exit 1
fi

zmodload zsh/system
lock="${TMPDIR:-/tmp}/dotfiles-tinycast-$EUID.lock"
touch "$lock"
zsystem flock -t 5 "$lock"

preferences=$(/usr/bin/defaults export "$domain" -)
current='[]'
if /usr/bin/plutil -type customCommands - <<< "$preferences" >/dev/null 2>&1; then
  current=$(/usr/bin/plutil -extract customCommands raw -expect data -o - - <<< "$preferences" |
    /usr/bin/base64 -D | /usr/bin/jq -cS .)
fi

desired=$(/usr/bin/jq -ecS --slurpfile managed "$directory/custom-commands.json" '
  def unique_by_field(field):
    map(field | ascii_downcase) | length == (unique | length);

  def valid_commands:
    type == "array"
    and all(.[]; type == "object" and (.id | type == "string"
      and test("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$"; "i"))
      and (.name | type == "string" and test("\\S"))
      and (.command | type == "string" and test("\\S"))
      and all(.arguments? | select(. != null); type == "array"
        and length <= 3 and all(.[]; (.name | type == "string" and test("\\S")) and (.isOptional | type == "boolean")))
      and all(.isEnabled?, .showsInRootSearch?, .loadsShellEnvironment?, .requiresConfirmation?,
        .showsConfirmation?, .showsOutput? | select(. != null); type == "boolean")
      and all(.workingDirectory?, .iconSymbol? | select(. != null); type == "string"))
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

sync=false
if /usr/bin/plutil -type settingsFileEnabled - <<< "$preferences" >/dev/null 2>&1; then
  sync=$(/usr/bin/plutil -extract settingsFileEnabled raw -expect bool -o - - <<< "$preferences")
fi
if [[ "$current" == "$desired" && "$sync" == true ]]; then
  exit 0
fi

if /usr/bin/pgrep -u "$EUID" -fx '/Applications/Tinycast\.app/Contents/MacOS/Tinycast( --role=settings)?$' >/dev/null; then
  print -u2 "Quit Tinycast, then rerun mise bootstrap to apply changes."
  exit 1
elif [[ $? != 1 ]]; then
  print -u2 "Could not check whether Tinycast is running."
  exit 1
fi

if [[ "$current" != "$desired" ]]; then
  hex=$(print -rn -- "$desired" | /usr/bin/xxd -p | /usr/bin/tr -d '\n')
  /usr/bin/defaults write "$domain" customCommands -data "$hex"
fi
if [[ "$sync" != true ]]; then
  /usr/bin/defaults write "$domain" settingsFileEnabled -bool true
fi
