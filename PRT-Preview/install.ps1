<#
.SYNOPSIS
    PRT-Preview 一键安装（Windows / PowerShell 5.1+）。

.DESCRIPTION
    1. 复制程序到安装目录（默认 %LOCALAPPDATA%\PRT-Preview）
    2. 准备 OCP 运行环境（先探测复用本机已有的，没有才新建 venv 装）
    3. 写 config.json
    4. 注册 .prt 右键菜单
    5. 跑一次自检

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File install.ps1
    powershell -ExecutionPolicy Bypass -File install.ps1 -InstallDir "D:\Tools\PRT-Preview" -NxBase "D:\UGS\NX2.0"
    powershell -ExecutionPolicy Bypass -File install.ps1 -SkipOcp      # 不装 OCP（无智能分组）
    powershell -ExecutionPolicy Bypass -File install.ps1 -ForceOcp    # 强制重装 OCP（不复用已有）
#>
[CmdletBinding()]
param(
    [string]$InstallDir = "",
    [string]$NxBase = "",
    [string]$Mayo = "",
    [string]$LicenseServer = "",
    [switch]$SkipOcp,
    [switch]$SkipMenu,
    [switch]$ForceOcp,
    [switch]$IncludeStep,
    [string]$ConvertBackend = "",
    [string]$ConvertCommand = ""
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$Src = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $InstallDir) {
    $InstallDir = Join-Path $env:LOCALAPPDATA "PRT-Preview"
}

Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "  PRT-Preview 安装程序" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "源目录  : $Src"
Write-Host "安装到  : $InstallDir"
Write-Host ""

# ---------------------------------------------------------------- 1. 找 Python
function Find-Python {
    $cands = @()
    foreach ($n in @("python", "python3")) {
        $c = Get-Command $n -ErrorAction SilentlyContinue
        if ($c) { $cands += $c.Source }
    }
    $py = Get-Command "py" -ErrorAction SilentlyContinue
    if ($py) {
        try {
            $v = & $py.Source -3 -c "import sys;print(sys.executable)" 2>$null
            if ($v) { $cands += $v.Trim() }
        } catch { }
    }
    foreach ($p in $cands) {
        if (Test-Path $p) {
            try {
                $ver = & $p -c "import sys;print('%d.%d'%sys.version_info[:2])" 2>$null
                if ($ver -and [version]($ver.Trim()) -ge [version]"3.9") {
                    return @{ Exe = $p; Ver = $ver.Trim() }
                }
            } catch { }
        }
    }
    return $null
}

$py = Find-Python
if (-not $py) {
    Write-Host "[X] 未找到 Python 3.9+。" -ForegroundColor Red
    Write-Host "    请先安装 Python：https://www.python.org/downloads/" -ForegroundColor Yellow
    Write-Host "    安装时务必勾选 'Add python.exe to PATH'。" -ForegroundColor Yellow
    exit 1
}
Write-Host "[1/5] Python: $($py.Exe) (Python $($py.Ver))" -ForegroundColor Green

# ---------------------------------------------------------------- 2. 复制文件
Write-Host "[2/5] 复制程序文件..." -ForegroundColor Green
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$files = @(
    "prt2mayo.py", "prt_config.py", "semantic_group.py", "group_step.py",
    "reg_menu.py", "gen_test_part.py", "config.example.json",
    "README.md", "LICENSE", "requirements.txt",
    "uninstall.ps1", "prt-preview.bat"
)
# 注意：不复制 install.ps1 自身 —— 正在被执行的脚本无法覆盖自己，
# 在 $ErrorActionPreference='Stop' 下会静默中断整个复制循环。
$copied = 0
foreach ($f in $files) {
    # ⚠️ 变量名不能叫 $src —— PowerShell 变量名不区分大小写，
    # 会覆盖外层的 $Src（源码目录），导致第二轮起路径全错、只复制 1 个文件。
    $srcFile = Join-Path $Src $f
    if (-not (Test-Path $srcFile)) { continue }
    try {
        Copy-Item $srcFile (Join-Path $InstallDir $f) -Force
        $copied++
    } catch {
        Write-Host "      [!] 复制失败 $f : $($_.Exception.Message)" -ForegroundColor Yellow
    }
}
# 测试脚本单独放 tests/
if (Test-Path (Join-Path $Src "tests")) {
    try {
        Copy-Item (Join-Path $Src "tests") $InstallDir -Recurse -Force
        $copied++
    } catch { Write-Host "      [!] 复制 tests 失败" -ForegroundColor Yellow }
}
if (Test-Path (Join-Path $Src "docs")) {
    try {
        Copy-Item (Join-Path $Src "docs") $InstallDir -Recurse -Force
        $copied++
    } catch { Write-Host "      [!] 复制 docs 失败" -ForegroundColor Yellow }
}
Write-Host "      已复制 $copied 项到 $InstallDir" -ForegroundColor Gray

# ---------------------------------------------------------------- 3. OCP 环境
# 策略：**先探测、后安装**。
# 很多同事机器上已经有可用的 OCP 环境（自己建的 venv、NX 旁边的 ocpenv、
# 公司统一镜像的 Python 库），此时直接复用，省掉 200MB 下载和几分钟安装。
# 探测逻辑由 prt_config.discover_ocp_python() 统一实现（含 OCP.collections
# 版本兼容校验），这里只调用它，不重复实现。
$VenvPy = Join-Path $InstallDir ".venv\Scripts\python.exe"
$OcpPy = ""

function Test-OcpUsable {
    param([string]$Exe)
    if (-not $Exe) { return $false }
    if (-not (Test-Path $Exe)) { return $false }
    try {
        & $Exe -c "import OCP, OCP.collections; print('ok')" 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

if ($SkipOcp) {
    Write-Host "[3/5] 跳过 OCP 安装（-SkipOcp）" -ForegroundColor Yellow
} else {
    # 3a. 复用已有环境
    if (-not $ForceOcp) {
        Write-Host "[3/5] 探测本机已有的 OCP 环境..." -ForegroundColor Green
        $probe = Join-Path $InstallDir "prt_config.py"
        $found = ""
        if (Test-Path $probe) {
            try {
                $found = & $py.Exe $probe --print-ocp 2>$null
                if ($found) { $found = ([string]$found).Trim() }
            } catch { $found = "" }
        }
        if ($found -and (Test-OcpUsable $found)) {
            $OcpPy = $found
            Write-Host "      复用已有 OCP 环境: $OcpPy" -ForegroundColor Green
            Write-Host "      （如需强制重装，加 -ForceOcp）" -ForegroundColor Gray
        }
    }

    # 3b. 没有可复用的才建 venv 装
    if (-not $OcpPy) {
        Write-Host "[3/5] 建立虚拟环境并安装 cadquery-ocp（较大，约 200MB）..." -ForegroundColor Green
        if (-not (Test-Path $VenvPy)) {
            & $py.Exe -m venv (Join-Path $InstallDir ".venv")
        }
        $pipArgs = @("-m", "pip", "install", "--upgrade", "pip")
        & $VenvPy @pipArgs
        # 走代理（国内直连 PyPI 慢）
        $proxy = $env:HTTP_PROXY
        if (-not $proxy) { $proxy = $env:HTTPS_PROXY }
        if ($proxy) {
            Write-Host "      使用代理: $proxy" -ForegroundColor Gray
            & $VenvPy -m pip install --proxy $proxy "cadquery-ocp>=8.0,<9.0" numpy
        } else {
            & $VenvPy -m pip install "cadquery-ocp>=8.0,<9.0" numpy
        }
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[!] cadquery-ocp 安装失败。" -ForegroundColor Yellow
            Write-Host "    可稍后手动执行：" -ForegroundColor Yellow
            Write-Host "    $VenvPy -m pip install cadquery-ocp numpy" -ForegroundColor Yellow
            Write-Host "    （未装 OCP 时，智能分组不可用，其余功能正常）" -ForegroundColor Yellow
        } else {
            # 验证 OCP 是否**真的可用**（不只 import OCP，还要 OCP.collections）
            & $VenvPy -c "import OCP, OCP.collections; print('OCP OK')"
            if ($LASTEXITCODE -eq 0) {
                Write-Host "      OCP 安装完成且可用" -ForegroundColor Green
                $OcpPy = $VenvPy
            } else {
                Write-Host "[!] OCP 已安装但不可用（缺 OCP.collections，版本过旧）。" -ForegroundColor Yellow
                Write-Host "    升级： $VenvPy -m pip install --upgrade cadquery-ocp" -ForegroundColor Yellow
            }
        }
    }
}

# ---------------------------------------------------------------- 4. 配置
Write-Host "[4/5] 生成 config.json..." -ForegroundColor Green
$cfgPath = Join-Path $InstallDir "config.json"
$cfg = [ordered]@{
    nx_base            = $NxBase
    mayo               = $Mayo
    ocp_python         = $OcpPy
    disable_ocp        = $SkipOcp.IsPresent
    cache_dir          = ""
    license_server     = $(if ($LicenseServer) { $LicenseServer } else { "27000@localhost" })
    license_dir        = ""
    license_autostart  = $false
    register_menu      = $(-not $SkipMenu)
    convert_backend    = $(if ($ConvertBackend) { $ConvertBackend } else { "auto" })
    convert_command    = $ConvertCommand
    convert_timeout    = 600
}
$cfg | ConvertTo-Json -Depth 5 | Set-Content -Path $cfgPath -Encoding UTF8
Write-Host "      $cfgPath" -ForegroundColor Gray

# ---------------------------------------------------------------- 5. 右键菜单
if (-not $SkipMenu) {
    Write-Host "[5/5] 注册 .prt 右键菜单..." -ForegroundColor Green
    # 右键菜单必须使用**实际通过 OCP 兼容校验的解释器**，不能只用 PATH
    # 上的 Python（它可能没有 OCP，点「智能分组」会静默退化）。
    $regPy = $OcpPy
    if (-not (Test-Path $regPy)) { $regPy = $VenvPy }
    if (-not (Test-Path $regPy)) { $regPy = $py.Exe }
    # 右键菜单要用 pythonw（无控制台窗口）
    $regPyw = Join-Path (Split-Path -Parent $regPy) "pythonw.exe"
    if (-not (Test-Path $regPyw)) {
        $regPyw = Join-Path (Split-Path -Parent $py.Exe) "pythonw.exe"
    }
    if (-not (Test-Path $regPyw)) { $regPyw = $regPy }
    Push-Location $InstallDir
    try {
        $menuArgs = @("--python", $regPyw)
        if ($IncludeStep) { $menuArgs += "--include-step" }
        & $regPy (Join-Path $InstallDir "reg_menu.py") @menuArgs
    } finally {
        Pop-Location
    }
} else {
    Write-Host "[5/5] 跳过右键菜单注册（-SkipMenu）" -ForegroundColor Yellow
}

# ---------------------------------------------------------------- 自检
Write-Host ""
Write-Host "运行自检..." -ForegroundColor Cyan
$checkPy = $OcpPy
if (-not (Test-Path $checkPy)) { $checkPy = $VenvPy }
if (-not (Test-Path $checkPy)) { $checkPy = $py.Exe }
Push-Location $InstallDir
try {
    & $checkPy (Join-Path $InstallDir "prt_config.py")
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "==============================================" -ForegroundColor Green
Write-Host "  安装完成" -ForegroundColor Green
Write-Host "==============================================" -ForegroundColor Green
Write-Host "安装目录 : $InstallDir"
Write-Host "配置文件 : $cfgPath"
Write-Host "查看器   : $(Join-Path $InstallDir 'prt-preview.bat')"
Write-Host ""
Write-Host "下一步：" -ForegroundColor Cyan
Write-Host "  1) 看上面自检的三行能力矩阵（查看 / 转换 / 分组），哪行是 ❌ 按 README「没有 UG 怎么办」处理"
Write-Host "  2) 没装 NX：直接拖 .stp/.igs 就能用；要转 .prt 就在 config.json 配 convert_backend/convert_command"
Write-Host "  3) 想给 .stp/.igs/.stl 也加右键菜单：重跑 install.ps1 -IncludeStep（不抢默认打开方式）"
Write-Host "  4) 重启资源管理器（或按 F5）即可在文件上右键看到菜单"
Write-Host "  5) 卸载：powershell -ExecutionPolicy Bypass -File `"$InstallDir\uninstall.ps1`""
Write-Host ""
