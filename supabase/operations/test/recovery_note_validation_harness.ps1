param([string]$Validator)
$ErrorActionPreference='Stop'
. $Validator
$expected=[ordered]@{format='hisaab-owner-recovery-note-v1';projectId='synthetic-project';
  archiveKey=('a'*64);revocationKey=('b'*64);controlOperatorToken=('c'*64);databaseCheckpointKey=('d'*64)}
$compact=$expected | ConvertTo-Json -Compress
$pretty=$expected | ConvertTo-Json
$wrapped=$compact.Replace(('a'*64),(('a'*32) + "`r`n" + ('a'*32)))
foreach($text in @($compact,$pretty,$wrapped,('----- BEGIN PRIVATE RECOVERY NOTE -----' + "`n" + $pretty + "`n" + '----- END PRIVATE RECOVERY NOTE -----'))) {
  if((Test-RecoveryNoteText $text $expected) -ne 'match'){throw 'Full note presentation was rejected.'}
}
foreach($text in @('secret recovery',('a'*64),'{"archiveKey":"partial"}','{}')) {
  if((Test-RecoveryNoteText $text $expected) -eq 'match'){throw 'Incomplete note accepted.'}
}
if((Test-RecoveryNoteText ('[' + $compact + ']') $expected) -ne 'invalid-json'){throw 'Array accepted as a note.'}
if((Test-RecoveryNoteText ($compact.Replace(('a'*64),('e'*64))) $expected) -ne 'different-note'){throw 'Wrong key accepted.'}
if((Test-RecoveryNoteText ($compact.Replace('synthetic-project','foreign-project')) $expected) -ne 'different-note'){throw 'Wrong project accepted.'}
if((Test-RecoveryNoteText ($compact.TrimEnd('}') + ',"extra":"private"}') $expected) -ne 'wrong-fields'){throw 'Unexpected field accepted.'}
if((Test-RecoveryNoteText ('x'*16385) $expected) -ne 'too-large'){throw 'Unbounded note accepted.'}
'PASS full-note formatting, partial-copy refusal and redacted mismatch results'
