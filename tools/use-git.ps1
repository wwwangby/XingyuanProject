# 将本项目的便携版 Git 加入当前会话 PATH；在 PowerShell 中：
#   . .\tools\use-git.ps1
# 然后直接使用 git 命令。
$gitCmd = Join-Path $PSScriptRoot 'PortableGit\cmd'
if (-not (Test-Path (Join-Path $gitCmd 'git.exe'))) {
  Write-Error "未找到便携版 Git：$gitCmd"
  return
}
if ($env:PATH -split ';' -notcontains $gitCmd) {
  $env:PATH = "$gitCmd;$env:PATH"
}
Write-Host ("便携版 Git 已就绪：" + (& (Join-Path $gitCmd 'git.exe') --version))