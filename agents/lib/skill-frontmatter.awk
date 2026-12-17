# Prints the frontmatter problems in one SKILL.md, then EXPLICIT_ONLY if it sets disable-model-invocation.
NR == 1 {
  if ($0 != "---") {
    print file " does not start with a --- frontmatter line"
    bad = 1
    exit
  }
  next
}
$0 == "---" {
  closed = 1
  exit
}
in_description && /^[ \t]+[^ \t]/ { described = 1 }
/^[^ \t]/ { in_description = 0 }
/^name:/ {
  name = $0
  sub(/^name:[ \t]*/, "", name)
  sub(/[ \t]+$/, "", name)
  if (substr(name, 1, 1) == "\"" || substr(name, 1, 1) == q) name = substr(name, 2, length(name) - 2)
  if (name != dir_name) print file " names the skill \"" name "\", not \"" dir_name "\" after its directory"
  if (length(name) > 64) print file " has a name longer than 64 characters"
}
/^description:/ {
  description = $0
  sub(/^description:[ \t]*/, "", description)
  if (description ~ /^[>|]/) in_description = 1
  else if (description != "") described = 1
  if (length(description) > 1024) print file " has a description longer than 1024 characters"
}
/^disable-model-invocation:[ \t]*true/ { explicit_only = 1 }
END {
  if (bad) exit
  if (!closed) print file " has no closing --- frontmatter line"
  if (!described) print file " has no description, which Codex requires"
  if (explicit_only) print "EXPLICIT_ONLY"
}
