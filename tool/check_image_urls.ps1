# Reachability probe for the image URLs the app can actually request.
# Pulls live payloads from the API, extracts every image-bearing string,
# resolves them exactly like lib/core/utils/image_url.dart does, then HEADs
# each one. Also probes the app's hardcoded fallback URLs. No UI, no downloads.
#
#   powershell -ExecutionPolicy Bypass -File tool\check_image_urls.ps1

$ErrorActionPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$apiOrigin = 'https://api.itstore.alrehmaneyehospital.com'
$apiBase   = "$apiOrigin/api"

# Hardcoded fallback URLs currently in lib/ (removed by the Unsplash task).
$fallbacks = @(
    'https://images.unsplash.com/photo-1594035910387-fea47794261f?auto=format&fit=crop&w=1200&q=80',
    'https://images.unsplash.com/photo-1541643600914-78b084683601?auto=format&fit=crop&w=2200&q=90',
    'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?auto=format&fit=crop&w=2200&q=90',
    'https://images.unsplash.com/photo-1496181133206-80ce9b88a853?auto=format&fit=crop&w=1200&q=85',
    'https://images.unsplash.com/photo-1592945403244-b3fbafd7f539?auto=format&fit=crop&w=1200&q=85'
)

$imageExt = '\.(jpe?g|png|webp|gif|svg|avif|bmp)(\?|$)'

function Resolve-ImageUrl([string]$raw) {
    $t = $raw.Trim()
    if ($t -match '^https?://') {
        # Same rule as resolveImageUrl(): upgrade API-host http to https,
        # leave every other absolute URL untouched.
        $u = [Uri]$t
        if ($u.Scheme -eq 'http' -and $u.Host -eq ([Uri]$apiOrigin).Host) {
            return $t -replace '^http://', 'https://'
        }
        return $t
    }
    if (-not $t.StartsWith('/')) { $t = "/$t" }
    return "$apiOrigin$t"
}

function Collect-ImageStrings($node, [System.Collections.Generic.List[string]]$out) {
    if ($null -eq $node) { return }
    if ($node -is [string]) {
        # Image-bearing strings only: an image file extension (query allowed).
        if ($node -match $imageExt) { $out.Add($node) }
        return
    }
    if ($node -is [System.Collections.IEnumerable] -and $node -isnot [string]) {
        foreach ($child in $node) { Collect-ImageStrings $child $out }
        return
    }
    if ($node -is [System.Management.Automation.PSCustomObject]) {
        foreach ($p in $node.PSObject.Properties) { Collect-ImageStrings $p.Value $out }
    }
}

function Probe($url) {
    try {
        $r = Invoke-WebRequest -Uri $url -Method Head -TimeoutSec 20 -UseBasicParsing
        return @{ ok = $true; code = [int]$r.StatusCode; via = 'HEAD' }
    } catch {
        $code = 0
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 405 -or $code -eq 403 -or $code -eq 0) {
            try {
                $r = Invoke-WebRequest -Uri $url -Method Get -TimeoutSec 20 -UseBasicParsing -Headers @{ Range = 'bytes=0-0' }
                return @{ ok = $true; code = [int]$r.StatusCode; via = 'GET' }
            } catch {
                $c2 = 0
                if ($_.Exception.Response) { $c2 = [int]$_.Exception.Response.StatusCode }
                return @{ ok = $false; code = $c2; via = 'GET' }
            }
        }
        return @{ ok = $false; code = $code; via = 'HEAD' }
    }
}

# ---- 1. Harvest image strings from live API payloads -----------------------
$raw = New-Object System.Collections.Generic.List[string]
foreach ($endpoint in @('/products', '/cms/pages', '/categories', '/admin/settings/public')) {
    $url = "$apiBase$endpoint"
    try {
        $r = Invoke-WebRequest -Uri $url -Method Get -TimeoutSec 30 -UseBasicParsing
        $json = $r.Content | ConvertFrom-Json
        Collect-ImageStrings $json $raw
        Write-Output ("harvested {0,3} strings from {1}" -f $raw.Count, $url)
    } catch {
        Write-Output ("harvest FAILED: {0} ({1})" -f $url, $_.Exception.Message)
    }
}

$urls = New-Object System.Collections.Generic.HashSet[string]
foreach ($s in $raw) {
    # Some CMS fields pack several URLs into one comma-separated string.
    foreach ($part in ($s -split ',')) {
        if ($part.Trim().Length -gt 0) { [void]$urls.Add((Resolve-ImageUrl $part)) }
    }
}
foreach ($f in $fallbacks) { [void]$urls.Add($f) }

# ---- 2. Probe every resolved URL over https --------------------------------
Write-Output ''
Write-Output "probing $($urls.Count) unique image URLs"
$hostState = @{}
$httpOnly  = New-Object System.Collections.Generic.HashSet[string]

foreach ($u in ($urls | Sort-Object)) {
    $r = Probe $u
    $status = if ($r.ok) { 'OK  ' } else { 'FAIL' }
    Write-Output ("[{0}] {1} {2,-4} {3}" -f $status, $r.via, $r.code, $u)
    $h = ([Uri]$u).Host
    if (-not $hostState.ContainsKey($h)) { $hostState[$h] = $r.ok }
    else { $hostState[$h] = $hostState[$h] -and $r.ok }

    if (-not $r.ok -and ([Uri]$u).Scheme -eq 'https') {
        $httpUrl = $u -replace '^https://', 'http://'
        $r2 = Probe $httpUrl
        if ($r2.ok) {
            [void]$httpOnly.Add($h)
            Write-Output ("       http twin OK -> http-only host: {0}" -f $h)
        }
    }
}

Write-Output ''
Write-Output '=== Summary per host (https) ==='
$hostState.GetEnumerator() | Sort-Object Name | ForEach-Object {
    $state = if ($_.Value) { 'all reachable' } else { 'SOME FAILED' }
    Write-Output ("{0,-45} {1}" -f $_.Name, $state)
}
Write-Output ''
if ($httpOnly.Count -eq 0) {
    Write-Output 'http-only hosts: none'
} else {
    Write-Output ("http-only hosts: {0}" -f ($httpOnly -join ', '))
}
