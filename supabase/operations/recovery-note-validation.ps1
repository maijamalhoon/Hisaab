# Pure validation: callers retain the private text; only a fixed result escapes.
function Test-RecoveryNoteText([string]$Text, [Collections.IDictionary]$Expected) {
  if ([Text.Encoding]::UTF8.GetByteCount($Text) -gt 16384) { return 'too-large' }
  $candidate=$Text.Trim().TrimStart([char]0xFEFF)
  $begin='----- BEGIN PRIVATE RECOVERY NOTE -----'
  $end='----- END PRIVATE RECOVERY NOTE -----'
  if ($candidate.StartsWith($begin,[StringComparison]::Ordinal) -and
      $candidate.EndsWith($end,[StringComparison]::Ordinal)) {
    $candidate=$candidate.Substring($begin.Length,$candidate.Length-$begin.Length-$end.Length).Trim()
  }
  # The note has fixed identifiers and hex keys, never multiline string values.
  # Joining presentation line wraps also permits pretty JSON copied from notes.
  $candidate=$candidate.Replace("`r",'').Replace("`n",'')
  try {$parsed=ConvertFrom-Json -InputObject $candidate -AsHashtable -NoEnumerate -ErrorAction Stop}
  catch {return 'invalid-json'}
  if ($parsed -isnot [Collections.IDictionary]) {return 'invalid-json'}
  $names=@($Expected.Keys | Sort-Object)
  if ((@($parsed.Keys | Sort-Object) -join '|') -cne ($names -join '|')) {return 'wrong-fields'}
  foreach($name in $names) {
    if ($parsed[$name] -isnot [string] -or $parsed[$name] -cne $Expected[$name]) {return 'different-note'}
  }
  return 'match'
}
