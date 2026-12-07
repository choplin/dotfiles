-- Launch a self-contained picker so the Rex action returns before input begins.
local picker = require("quickselect_picker")
local TERMINAL = "com.superlogical.terminal.shell"

local READ_SELECTION = [=[
stty raw -echo || exit 0
screen=$1
length=$2
shift 2
draw() { printf '%s' "$screen"; }
trap draw WINCH
draw

typed=
while :; do
  IFS= read -r -n 1 key
  result=$?
  if (( result > 128 )); then continue; fi
  if (( result != 0 )); then break; fi
  case "$key" in
    $'\033'|$'\003') exit 0 ;;
    $'\010'|$'\177') typed=; continue ;;
  esac
  [[ $# != 0 ]] || exit 0
  case "$key" in
    [a-z]) typed="$typed$key" ;;
    *) continue ;;
  esac
  [[ ${#typed} == "$length" ]] || continue
  for (( index=1; index<=$#; index+=2 )); do
    [[ "${!index}" == "$typed" ]] || continue
    target_index=$((index+1))
    target=${!target_index}
    if [[ -z "$target" ]]; then
      message="Could not determine the source pane's working directory."
    elif message=$(/usr/bin/open "$target" 2>&1); then
      exit 0
    fi
    message=$(printf '%s' "${message:-Could not open $target}" | /usr/bin/tr '[:cntrl:]' ' ')
    screen=$'\033[0m\033[?7h\033[2J\033[HCould not open the selection\r\n\r\n'"$message"
    draw
    IFS= read -r -n 1 -t 3 _ || :
    exit 0
  done
  typed=
done
exit 0
]=]

rex.action({
  name = "open_visible_url",
  title = "Open Visible URL",
  keywords = "quickselect hint link browser html file",
  run = function(ctx)
    if not ctx.block_id then error("no focused pane", 0) end
    local snapshot = picker.snapshot(ctx.block_id)
    if not snapshot then return end

    local command = { "/bin/bash", "-c", READ_SELECTION, "quickselect", snapshot.screen,
      tostring(snapshot.length) }
    local cwd
    for hint, choice in pairs(snapshot.choices) do
      local target = choice.target
      if choice.is_path then
        if target:sub(1, 2) == "~/" then
          target = os.getenv("HOME") .. target:sub(2)
        elseif target:sub(1, 1) ~= "/" then
          if cwd == nil then cwd = picker.working_directory(ctx.block_id) or false end
          target = cwd and (cwd .. "/" .. target) or ""
        end
      end
      command[#command + 1] = hint
      command[#command + 1] = target
    end

    local layer, err = rex.session.new_layer({
      window_id = snapshot.window_id,
      bounds = snapshot.bounds,
      focus = true,
      layout = {
        block = {
          flavor = TERMINAL,
          label = "quickselect",
          options = { shell = "none", size = snapshot.size, command = command, exit = { on_completion = true } },
        },
      },
    })
    if not layer then error(err, 0) end
  end,
})
