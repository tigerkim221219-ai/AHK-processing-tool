# 대화형 모드 PowerShell 스크립트
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptPath = Join-Path $PSScriptRoot "process_ahk.ps1"
$content = [System.IO.File]::ReadAllText($scriptPath, [System.Text.Encoding]::UTF8)
$sb = [scriptblock]::Create($content)

while ($true) {
    Write-Host ''
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host '[대기 중] AHK 파일 경로를 입력하거나 드래그 앤 드롭하세요' -ForegroundColor Yellow
    Write-Host '종료하려면 빈 줄에서 Enter를 누르세요.' -ForegroundColor Gray
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host ''
    
    $file = Read-Host '파일 경로'
    
    if ([string]::IsNullOrWhiteSpace($file)) {
        Write-Host '종료합니다.' -ForegroundColor Yellow
        break
    }
    
    # 따옴표 제거
    $file = $file.Trim([char]34)  # 큰따옴표
    $file = $file.Trim([char]39)  # 작은따옴표
    
    if (Test-Path $file) {
        & $sb -Files @($file)
        Write-Host ''
        Write-Host '다음 파일을 기다리는 중...' -ForegroundColor Green
        Write-Host ''
    } else {
        $errorMsg = '[오류] 파일을 찾을 수 없습니다: ' + $file
        Write-Host $errorMsg -ForegroundColor Red
        Write-Host ''
    }
}
