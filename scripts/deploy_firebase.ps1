# Builds the web shop and the admin dashboard, then deploys them with the
# Firestore rules/indexes and auth settings to Firebase.
#   ./scripts/deploy_firebase.ps1            # everything
#   ./scripts/deploy_firebase.ps1 -Only admin  # just the dashboard
#   ./scripts/deploy_firebase.ps1 -Only rules  # just rules + indexes + auth
# Needs the Firebase CLI signed in to an account that owns the project.
param(
    [ValidateSet('all', 'shop', 'admin', 'rules')] [string]$Only = 'all',
    [string]$Firebase = 'firebase'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Push-Location $projectRoot
try {
    if ($Only -in 'all', 'shop') {
        flutter build web --release --no-wasm-dry-run
        if ($LASTEXITCODE) { throw 'Web shop build failed.' }
        # Privacy policy and account-deletion pages (the links Google Play
        # asks for), served at /legal/... from the pages in docs/.
        $legal = Join-Path $projectRoot 'build\web\legal'
        New-Item -ItemType Directory -Force $legal | Out-Null
        Copy-Item (Join-Path $projectRoot 'docs\*.html'), (Join-Path $projectRoot 'docs\style.css') $legal
    }
    if ($Only -in 'all', 'admin') {
        flutter build web --release --no-wasm-dry-run -t lib/admin/admin_main.dart -o build/admin
        if ($LASTEXITCODE) { throw 'Admin dashboard build failed.' }
        # The admin build reuses web/index.html; give it its own name and
        # keep it out of search engines.
        $index = Join-Path $projectRoot 'build\admin\index.html'
        $html = [IO.File]::ReadAllText($index)
        $html = $html.Replace('<title>feriWala</title>', '<title>feriWala Admin</title><meta name="robots" content="noindex, nofollow">')
        # The dashboard keeps the dark look from the first frame.
        $html = $html.Replace('<html>', '<html class="dark">').Replace('<meta name="theme-color" content="#F6EFE4">', '<meta name="theme-color" content="#090812">')
        $html = $html.Replace('content="feriWala"', 'content="feriWala Admin"').Replace('feriWala — premium e-commerce', 'feriWala shop dashboard')
        [IO.File]::WriteAllText($index, $html, (New-Object Text.UTF8Encoding $false))
        $manifest = Join-Path $projectRoot 'build\admin\manifest.json'
        $json = [IO.File]::ReadAllText($manifest).Replace('"feriWala"', '"feriWala Admin"')
        [IO.File]::WriteAllText($manifest, $json, (New-Object Text.UTF8Encoding $false))
        # The "get the app" page belongs to the shop site only.
        foreach ($page in 'get.html', 'get.css') {
            Remove-Item -LiteralPath (Join-Path $projectRoot "build\admin\$page") -ErrorAction SilentlyContinue
        }
    }
    $targets = switch ($Only) {
        'all' { 'firestore,auth,hosting' }
        'shop' { 'hosting:feriwala,hosting:feriwala-g10-shop' }
        'admin' { 'hosting:feriwala-admin' }
        'rules' { 'firestore,auth' }
    }
    & $Firebase deploy --only $targets --project feriwala-g10-shop --non-interactive
    if ($LASTEXITCODE) { throw 'Firebase deploy failed.' }
    Write-Host 'Shop:  https://feriwala.web.app  (get the app: /get)'
    Write-Host 'Admin: https://feriwala-admin.web.app'
}
finally { Pop-Location }
