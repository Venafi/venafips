class CmObject {

    [string] $Path
    [string] $TypeName
    [guid] $Guid
    [string] $Name
    [string] $ParentPath

    # Construct from all values.  Use Get-CmObject to look up an object by path or guid.
    # Class methods must not call module functions which use the session, eg. Invoke-TrustRestMethod.
    # In Windows PowerShell, after the module is removed and imported again, class methods still run in the
    # first module instance where $script:TrustClient is not set.
    CmObject([string] $Path, [guid] $Guid, [string] $TypeName) {
        $this._init($Path, $Guid, $TypeName)
    }

    hidden [void] _init([string] $path, [object] $guid, [string] $typeName) {
        $this.Path = $path.Replace('\\', '\')
        $this.Guid = [guid] $guid
        $this.TypeName = $typeName
        $this.Name = $this.Path.TrimEnd('\').Split('\')[-1]
        $this.ParentPath = $this.Path.Substring(0, $this.Path.LastIndexOf("\$($this.Name)"))
    }

    [string] ToString() {
        return $this.Path
    }
}
