# Exits 0 if the [features] table sets omit_skill_descriptions = false.
{
  squeezed = $0
  gsub(/[ \t]/, "", squeezed)
}
substr(squeezed, 1, 1) == "[" {
  in_features = (squeezed ~ /^\[features\]/)
  next
}
in_features && squeezed ~ /^omit_skill_descriptions=false(#.*)?$/ { found = 1 }
END { exit !found }
