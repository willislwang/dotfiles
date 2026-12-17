# Drops trailing blank lines, so repeated rewrites do not grow the file.
length($0) {
  while (blank > 0) {
    print ""
    blank--
  }
  print
  next
}
{ blank++ }
