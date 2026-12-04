param([ValidateSet('Check','Start','Stop')][string]$Action = 'Check')
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
Set-Location -LiteralPath $PSScriptRoot
function Invoke-Docker {
    & docker @args
    if ($LASTEXITCODE -ne 0) { throw "Docker 命令执行失败，请检查上方提示。" }
}
try {
    if (-not (Test-Path -LiteralPath '.env' -PathType Leaf)) {
        Copy-Item -LiteralPath '.env.example' -Destination '.env'
    }
    $settings = @{}
    $keys = 'JELLYFIN_VERSION','JELLYFIN_PORT','MEDIA_MOVIES_DIR','MEDIA_SHOWS_DIR','TZ'
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PSScriptRoot '.env'))) {
        if (-not $line.Trim() -or $line.TrimStart().StartsWith('#')) { continue }
        if ($line -notmatch '^([A-Z_]+)=(.*)$' -or $Matches[1] -notin $keys) { throw '配置行格式错误，请参照 .env.example。' }
        $key = $Matches[1]
        if ($settings.ContainsKey($key)) { throw "配置项重复：$key" }
        $settings[$key] = $Matches[2].Trim()
    }
    foreach ($key in $keys) {
        if (-not $settings[$key]) { throw "缺少配置：$key" }
        # Compose 进程使用刚校验的值，避免同名环境变量覆盖。
        [Environment]::SetEnvironmentVariable($key, $settings[$key], 'Process')
    }
    $port = 0
    if ($settings.JELLYFIN_PORT -notmatch '^[1-9][0-9]{0,4}$' -or
        -not [int]::TryParse($settings.JELLYFIN_PORT, [ref]$port) -or $port -gt 65535) {
        throw '端口无效，请填写 1 到 65535 的十进制整数。'
    }
    if ($settings.JELLYFIN_VERSION -ne '10.11.11') { throw '本包固定版本为 10.11.11。' }
    if ($settings.TZ -notmatch '^[A-Za-z0-9_+/-]+$') { throw '时区格式错误，例如 Asia/Shanghai。' }
    foreach ($key in 'MEDIA_MOVIES_DIR','MEDIA_SHOWS_DIR') {
        $path = $settings[$key]
        if ($path.StartsWith('\\') -or $path.StartsWith('//')) { throw "$key 不支持 UNC 网络共享路径，请使用本机目录。" }
        if ($path.Contains('\')) { throw "$key 请把反斜杠换成正斜杠 /。" }
        if ($path -notmatch '^(?:\./|[A-Za-z]:/)[\p{L}\p{N} _()./-]+$' -or
            $path -match '(?:^|/)\.\.(?:/|$)|//') { throw "$key 路径无效，请使用 ./media/movies 或 D:/Movies。" }
        if ($Action -ne 'Stop') {
            if (-not $path.StartsWith('./') -and -not (Test-Path -LiteralPath $path -PathType Container)) {
                throw "$key 指向的本机媒体目录不存在。"
            }
            if ($path.StartsWith('./')) { [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot $path)) | Out-Null }
        }
    }
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw '未找到 Docker，请先安装并启动 Docker Desktop。' }
    $os = Invoke-Docker info --format '{{.OSType}}'
    if ($os -ne 'linux') { throw '请先在 Docker Desktop 启动 Linux 容器引擎。' }
    $compose = @('compose','-f','docker-compose.yml','--env-file','.env')
    if ($env:COMPOSE_PROJECT_NAME -notmatch '^[a-z0-9][a-z0-9_-]*$') {
        $env:COMPOSE_PROJECT_NAME = 'xichu_e113_cinema'
    }
    # 同名项目存在时核对工作目录，避免影响其他安装。
    $existing = @(Invoke-Docker ps -aq --filter "label=com.docker.compose.project=$env:COMPOSE_PROJECT_NAME")
    foreach ($id in $existing) {
        $labels = (Invoke-Docker inspect --format '{{json .Config.Labels}}' $id) | ConvertFrom-Json
        $dir = $labels.'com.docker.compose.project.working_dir'
        if ($dir.Replace('/','\').TrimEnd('\') -ine $PSScriptRoot.TrimEnd('\')) { throw '同名 Compose 项目属于其他目录，操作已停止。' }
    }
    Invoke-Docker @compose config --quiet
    if ($Action -eq 'Stop') {
        Invoke-Docker @compose down
        Write-Host '[完成] 已安全停止，配置和影片保存在原目录。' -ForegroundColor Green
        exit 0
    }
    foreach ($path in 'data/config','data/cache') { [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot $path)) | Out-Null }
    $mapped = @(Invoke-Docker @compose ps -q jellyfin)
    $ownPort = $false
    if ($mapped) { $ownPort = @(Invoke-Docker port $mapped[0] 8096/tcp | Where-Object { $_ -match ":$port$" }).Count -gt 0 }
    if (-not $ownPort) {
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any, $port)
        try { $listener.Server.ExclusiveAddressUse = $true; $listener.Start() }
        catch { throw "端口 $port 已被占用或不可绑定，请修改 .env 中的 JELLYFIN_PORT。" }
        finally { $listener.Stop() }
    }
    Write-Host "[通过] Docker、Compose、媒体路径、端口 $port 就绪。" -ForegroundColor Green
    if ($Action -eq 'Start') {
        Write-Host 'docker compose up -d --wait'
        Invoke-Docker @compose up -d --wait --wait-timeout 180
        Invoke-Docker @compose ps --format '{{.Service}}  {{.State}}  {{.Health}}'
        Write-Host "[就绪] http://localhost:$port" -ForegroundColor Green
    }
    exit 0
} catch { Write-Host "[失败] $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
