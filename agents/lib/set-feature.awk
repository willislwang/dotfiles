# Sets omit_skill_descriptions = false in the [features] table, adding the table if it is missing.
{
  squeezed = $0
  gsub(/[ \t]/, "", squeezed)
}
substr(squeezed, 1, 1) == "[" {
  in_features = (squeezed ~ /^\[features\]/)
  print
  if (in_features) {
    print "omit_skill_descriptions = false"
    done = 1
  }
  next
}
in_features && squeezed ~ /^omit_skill_descriptions=/ { next }
{ print }
END {
  if (!done) {
    if (NR > 0) print ""
    print "[features]"
    print "omit_skill_descriptions = false"
  }
}
