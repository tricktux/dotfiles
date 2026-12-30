return require('plugin.snippets').templates({
  { 'pr', 'Write output', [[Write-Output "${1:message}"]] },
  { 'fn', 'PowerShell function', [[
    function ${1:Get-Example} {
        param([string]\$${2:Name})
        $0
    }]] },
  { 'join', 'Path relative to this script', [[Join-Path \$PSScriptRoot '${1:file.txt}']] },
})
