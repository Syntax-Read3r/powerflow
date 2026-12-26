# Windows file identity includes the volume and file index. Reject aliases through hard links.
function Get-PFEntryIdentity {
    param([string]$Path)
    if (!$IsWindows) { throw 'Windows file identity unavailable.' }
    if (!('PowerFlow.FileIdentity' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace PowerFlow {
    public static class FileIdentity {
        [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
        static extern SafeFileHandle CreateFile(string name,uint access,uint share,IntPtr sa,uint mode,uint flags,IntPtr template);
        [DllImport("kernel32.dll",SetLastError=true)]
        static extern bool GetFileInformationByHandle(SafeFileHandle h, [Out] uint[] data);
        public static string Read(string path) {
            using (var h=CreateFile(path,0,7,IntPtr.Zero,3,0x02200000,IntPtr.Zero)) {
                var data=new uint[13];
                if(h.IsInvalid || !GetFileInformationByHandle(h,data)) throw new Win32Exception();
                if ((data[0] & 0x400) != 0 || data[10]!=1) throw new System.IO.IOException("Links and junctions are unsupported.");
                return data[7]+":"+data[11]+":"+data[12];
            }
        }
    }
}
'@ -ErrorAction Stop
    }
    [PowerFlow.FileIdentity]::Read($Path)
}

function Publish-PFFile {
    param([string]$Candidate,[string]$Target,[string]$Backup)
    if ([IO.Directory]::Exists($Candidate)) { [IO.Directory]::Move($Candidate,$Target); return }
    if ($Backup) { [IO.File]::Replace($Candidate,$Target,$Backup) }
    else { [IO.File]::Move($Candidate,$Target) }
}

function Copy-PFStage {
    param([string]$Source,[string]$Target)
    [IO.File]::Copy($Source,$Target,$false)
    # Do not broaden access while staging a private document.
    Set-Acl -LiteralPath $Target -AclObject (Get-Acl -LiteralPath $Source -ErrorAction Stop) -ErrorAction Stop
}
function New-PFTransferDirectory {
    param([string]$Path)
    $acl = [Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true,$false)
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        [Security.Principal.WindowsIdentity]::GetCurrent().User,'FullControl','ContainerInherit, ObjectInherit','None','Allow'))
    [IO.FileSystemAclExtensions]::Create([IO.DirectoryInfo]::new($Path),$acl)
}
