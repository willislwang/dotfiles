# Prints config.toml without dotfiles handlers. Other handlers can share their matcher.
# It writes each dotfiles handler to ours_file as: event, group index, handler index, matcher,
# command, timeout, separated by sep. Values are raw TOML, so strings keep their quotes.
# If others_file is set, it gets the same records for every other handler.
# The parsing is line-based: it expects [[hooks.<Event>]] and [[hooks.<Event>.hooks]] tables, the form
# Codex, Isaac and this script write.
function trim(s) {
  sub(/^[ \t]+/, "", s)
  sub(/[ \t]+$/, "", s)
  return s
}
function value(line) {
  line = substr(line, index(line, "=") + 1)
  sub(/[ \t]+#[^"]*$/, "", line)
  return trim(line)
}
function end_handler(    record) {
  if (handler < 0) {
    kept = block
  } else {
    record = event sep groups[event] sep handler sep matcher sep command sep timeout "\n"
    if (index(command, "\"" prefix) == 1) {
      printf "%s", record > ours_file
    } else {
      if (others_file != "") printf "%s", record > others_file
      kept = kept block
      has_other = 1
    }
  }
  block = ""
  command = ""
  timeout = ""
}
function end_group() {
  if (!in_group) return
  end_handler()
  if (handler < 0 || has_other) printf "%s", kept
  in_group = 0
  has_other = 0
}
{
  squeezed = $0
  gsub(/[ \t]/, "", squeezed)
}
substr(squeezed, 1, 1) == "[" {
  if (in_group && squeezed ~ ("^\\[\\[hooks\\." event "\\.hooks\\]\\]")) {
    end_handler()
    handler++
    block = block $0 "\n"
    next
  }
  end_group()
  if (squeezed ~ /^\[\[hooks\.[A-Za-z]+\]\]/) {
    event = substr(squeezed, 9, index(squeezed, "]]") - 9)
    groups[event] = (event in groups) ? groups[event] + 1 : 0
    in_group = 1
    handler = -1
    matcher = ""
    block = $0 "\n"
    next
  }
  print
  next
}
!in_group {
  print
  next
}
{
  block = block $0 "\n"
  key = squeezed
  sub(/=.*/, "", key)
  if (handler < 0 && key == "matcher") matcher = value($0)
  if (handler >= 0 && key == "command") command = value($0)
  if (handler >= 0 && key == "timeout") timeout = value($0)
}
END { end_group() }
