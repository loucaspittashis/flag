# =====================================================================
#  Bagwise hourly prices helper
#  Downloads the latest Auction House prices for YOUR auction house from
#  the Bagwise GitHub repository into AddOns\Bagwise\MarketTrends.lua.
#  It only downloads one public file - nothing is sent anywhere.
#  Which house: Bagwise finds it in game and saves it (lastHouse); this
#  script reads it from your saved data.
# =====================================================================
param(
    [string]$WowDir = "",       # e.g. C:\Program Files (x86)\World of Warcraft\_forever_
    [switch]$Setup,             # used by install.cmd: find the game folder and remember it
    [string]$DataUrl = "https://raw.githubusercontent.com/loucaspittashis/bagwise/data",
    [string]$HomeDir = ""       # where the helper keeps its settings + log (default %LOCALAPPDATA%\Bagwise)
)
$ErrorActionPreference = "Stop"
$Home_ = if ($HomeDir) { $HomeDir } else { Join-Path $env:LOCALAPPDATA "Bagwise" }
$ConfigFile = Join-Path $Home_ "wowdir.txt"
$LogFile = Join-Path $Home_ "update.log"
New-Item -ItemType Directory -Force -Path $Home_ | Out-Null

function Log($msg) {
    $line = "{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm"), $msg
    Add-Content -Path $LogFile -Value $line
    Write-Host $msg
}

function Find-WowDir {
    $candidates = @(
        "${env:ProgramFiles(x86)}\World of Warcraft\_forever_",
        "$env:ProgramFiles\World of Warcraft\_forever_",
        "C:\World of Warcraft\_forever_",
        "D:\World of Warcraft\_forever_",
        "D:\Games\World of Warcraft\_forever_",
        "E:\World of Warcraft\_forever_"
    )
    foreach ($c in $candidates) { if (Test-Path (Join-Path $c "Interface\AddOns")) { return $c } }
    return ""
}

if ($WowDir -eq "" -and (Test-Path $ConfigFile)) { $WowDir = (Get-Content $ConfigFile -Raw).Trim() }
if ($WowDir -eq "") { $WowDir = Find-WowDir }
if ($WowDir -eq "" -or -not (Test-Path (Join-Path $WowDir "Interface\AddOns"))) {
    if ($Setup) {
        $WowDir = Read-Host "WoW: Forever folder not found. Paste the path of your _forever_ folder"
    }
    if ($WowDir -eq "" -or -not (Test-Path (Join-Path $WowDir "Interface\AddOns"))) {
        Log "Game folder not found. Run install.cmd again."
        exit 1
    }
}
Set-Content -Path $ConfigFile -Value $WowDir
$AddonDir = Join-Path $WowDir "Interface\AddOns\Bagwise"
if (-not (Test-Path $AddonDir)) { Log "Bagwise is not installed in $WowDir"; exit 1 }

# Which house? The most recently saved one in any account's Bagwise saved data
$house = ""
$newest = [datetime]::MinValue
Get-ChildItem -Path (Join-Path $WowDir "WTF\Account") -Recurse -Filter "Bagwise.lua" -ErrorAction SilentlyContinue |
    Where-Object { $_.DirectoryName -like "*SavedVariables" } | ForEach-Object {
        $m = Select-String -Path $_.FullName -Pattern '\["lastHouse"\]\s*=\s*"(eu|us):(\d+)"' | Select-Object -First 1
        if ($m -and $_.LastWriteTime -gt $newest) {
            $newest = $_.LastWriteTime
            $house = "{0}/{1}" -f $m.Matches[0].Groups[1].Value, $m.Matches[0].Groups[2].Value
        }
    }
if ($house -eq "") {
    Log "No auction house saved yet. Log in with Bagwise enabled (and open the AH once), then it will update."
    exit 0
}

# Download to a temp file first; only replace the old file when it's complete
$tmp = Join-Path $Home_ "MarketTrends.tmp"
try {
    Invoke-WebRequest -Uri "$DataUrl/$house.lua" -OutFile $tmp -UseBasicParsing -TimeoutSec 60
    if ((Get-Item $tmp).Length -lt 1000 -or -not (Select-String -Path $tmp -Pattern "ForeverGoldRouter_MarketData" -Quiet)) {
        throw "downloaded file doesn't look like Bagwise price data"
    }
    Move-Item -Force $tmp (Join-Path $AddonDir "MarketTrends.lua")
    Log "Updated prices for $house (type /reload in game to load them)."
} catch {
    Log ("Update failed: " + $_.Exception.Message)
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
    exit 1
}
