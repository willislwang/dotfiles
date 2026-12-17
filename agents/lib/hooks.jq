def ours($prefix): (.command // "") | startswith($prefix);
def without_ours($prefix):
  if any(.hooks[]?; ours($prefix)) then
    .hooks |= map(select(ours($prefix) | not)) | select(.hooks | length > 0)
  else . end;
def group: {matcher, hooks: [{type: "command", command, timeout}]};
