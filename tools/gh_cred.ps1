Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class CredMan {
  [DllImport("advapi32.dll", EntryPoint="CredReadW", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern bool CredRead(string target, uint type, uint flags, out IntPtr credPtr);
  [DllImport("advapi32.dll")]
  public static extern void CredFree(IntPtr cred);
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  public struct CREDENTIAL {
    public int Flags; public int Type; public string TargetName; public string Comment;
    public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
    public int CredentialBlobSize; public IntPtr CredentialBlob; public int Persist;
    public int AttributeCount; public IntPtr Attributes; public string TargetAlias; public string UserName;
  }
}
"@

$target = "GitHub - https://api.github.com/gphucthereal"
$ptr = [IntPtr]::Zero
if (-not [CredMan]::CredRead($target, 1, 0, [ref]$ptr)) {
    Write-Output "READ_FAIL"
    exit 1
}
$cred = [Runtime.InteropServices.Marshal]::PtrToStructure($ptr, [type][CredMan+CREDENTIAL])
$blob = New-Object byte[] $cred.CredentialBlobSize
[Runtime.InteropServices.Marshal]::Copy($cred.CredentialBlob, $blob, 0, $cred.CredentialBlobSize)
[CredMan]::CredFree($ptr)
$token = [Text.Encoding]::UTF8.GetString($blob).Trim()
if (-not $token) { Write-Output "EMPTY_TOKEN"; exit 1 }

$tokenFile = Join-Path $env:TEMP "brianvn_gh_token.txt"
[IO.File]::WriteAllText($tokenFile, $token)

$headers = @{ Authorization = "token $token"; "User-Agent" = "brianvn-recovery" }
try {
    $user = Invoke-RestMethod -Uri "https://api.github.com/user" -Headers $headers -TimeoutSec 20
    Write-Output ("LOGIN=" + $user.login)
} catch {
    Write-Output ("API_FAIL=" + $_.Exception.Message)
    exit 1
}
$resp = Invoke-WebRequest -Uri "https://api.github.com/user" -Headers $headers -TimeoutSec 20 -Method GET
Write-Output ("SCOPES=" + $resp.Headers["X-OAuth-Scopes"])