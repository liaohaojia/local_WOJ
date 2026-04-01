param(
    [int]$Port = 8093
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $scriptRoot

& (Join-Path $scriptRoot "start_oj.ps1") -Port $Port
Start-Sleep -Seconds 2

try {
    $problems = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/problems"
    $detail = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/problems/1"
    $code = @'
#include <iostream>
#include <vector>
#include <algorithm>
using namespace std;
int main(){ios::sync_with_stdio(false);cin.tie(nullptr);int n,x; if(!(cin>>n>>x)) return 0; vector<int>a(n); for(int i=0;i<n;i++) cin>>a[i]; auto it = lower_bound(a.begin(), a.end(), x); a.insert(it, x); for(size_t i=0;i<a.size(); ++i){ if(i) cout << ' '; cout << a[i]; } return 0;}
'@
    $body = @{ problemId = 1; language = "cpp"; code = $code } | ConvertTo-Json
    $judge = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/judge" -Method Post -ContentType "application/json" -Body $body

    Write-Host "自检通过"
    Write-Host "题目数量: $($problems.Count)"
    Write-Host "首题标题: $($detail.title)"
    Write-Host "提交结果: $($judge.headline)"
    Write-Host "判题模式: $($judge.mode)"
    Write-Host "测试点数: $($judge.tests.Count)"
}
finally {
    & (Join-Path $scriptRoot "stop_oj.ps1")
}



