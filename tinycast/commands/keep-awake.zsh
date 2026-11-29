#!/bin/zsh -f

# @raycast.title Keep Awake
# @raycast.mode fullOutput
# @raycast.argument1 {"type":"text","placeholder":"8h・30m・status（0で終了）","optional":true}

unsetopt BG_NICE

duration=${1:-8h}

zmodload zsh/system || exit 1
lock_file="${TMPDIR:-/tmp}/dotfiles-keep-awake-$EUID.lock"
touch "$lock_file" || exit 1
zsystem flock -t 5 "$lock_file" || exit 1

awake_pids=$(/usr/bin/pgrep -u "$EUID" -f '^dotfiles-keep-awake -di -t [0-9]+$')
case $? in
  0|1) ;;
  *) exit 1 ;;
esac

if [[ ${duration:l} == status ]]; then
  remaining_seconds=0
  if [[ -n "$awake_pids" ]]; then
    assertions=$(LC_ALL=C /usr/bin/pmset -g assertions) || exit 1
    remaining_seconds=$(/usr/bin/awk -v pid="${awake_pids%%$'\n'*}" '
      $1 == "pid" {
        timer = ($2 == pid "(caffeinate):" && $5 == "PreventUserIdleSystemSleep")
      }
      timer && $1 == "Timeout" && $4 == "in" && $5 ~ /^[0-9]+$/ {
        print $5
        exit
      }
    ' <<< "$assertions")
  fi

  if (( remaining_seconds == 0 )); then
    print "スリープ防止タイマーは動作していません。"
  elif (( remaining_seconds < 60 )); then
    print "残り ${remaining_seconds}秒です。"
  elif (( remaining_seconds < 3600 )); then
    print "残り $(( remaining_seconds / 60 ))分です。"
  else
    print "残り $(( remaining_seconds / 3600 ))時間$(( remaining_seconds / 60 % 60 ))分です。"
  fi
  exit 0
fi

if ! [[ ${duration:l} =~ '^([0-9]{1,8})([hm]?)$' ]]; then
  print -u2 "時間は 8h、分は 30m または 30、残り時間の確認は status と入力してください。"
  exit 1
fi

seconds_per_unit=60
[[ ${match[2]} == h ]] && seconds_per_unit=3600
seconds=$(( 10#${match[1]} * seconds_per_unit ))
if (( seconds > 2147483647 )); then
  print -u2 "指定した時間が長すぎます。"
  exit 1
fi

[[ -z "$awake_pids" ]] || kill -- ${(f)awake_pids} 2>/dev/null

if (( seconds == 0 )); then
  print "スリープ防止を終了しました。"
  exit 0
fi

# Detach the timer so Tinycast can display the command's output immediately.
(exec -a dotfiles-keep-awake /usr/bin/caffeinate -di -t "$seconds") </dev/null >/dev/null 2>&1 &!
awake_pid=$!

# Keep the lock until the next invocation can find the new timer by its command line.
for attempt in {1..20}; do
  if [[ $(/bin/ps -p "$awake_pid" -o command=) == "dotfiles-keep-awake -di -t $seconds" ]]; then
    print "$(( seconds / 60 )) 分間、スリープを防止します。"
    exit 0
  fi
  /bin/sleep 0.05
done

print -u2 "スリープ防止を開始できませんでした。"
exit 1
