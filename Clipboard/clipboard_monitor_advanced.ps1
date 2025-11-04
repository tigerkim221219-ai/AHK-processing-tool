# 클립보드 모니터링 스크립트 (고급 버전)
# 어떤 프로그램이 어떤 텍스트를 클립보드에 복사했는지 정확히 추적합니다.

# 인코딩 설정
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$PSDefaultParameterValues['*:Encoding'] = 'utf8'
chcp 65001 | Out-Null

Write-Host "클립보드 모니터 초기화 중..." -ForegroundColor Cyan
Write-Host ""

# C# 타입 로드 (Win32 API 사용)
$typeLoaded = $false
try {
    if (-not ([System.Management.Automation.PSTypeName]'ClipboardTracker').Type) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using System.Text;

public class ClipboardTracker {
    [DllImport("user32.dll")]
    public static extern IntPtr GetClipboardOwner();
    
    [DllImport("user32.dll")]
    public static extern IntPtr GetOpenClipboardWindow();
    
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    
    [DllImport("user32.dll")]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
    
    [DllImport("user32.dll")]
    public static extern IntPtr GetWindow(IntPtr hWnd, uint uCmd);
    
    private const uint GW_OWNER = 4;
    
    public static ClipboardInfo GetClipboardInfo() {
        ClipboardInfo info = new ClipboardInfo();
        try {
            // 클립보드를 연 프로세스 찾기
            IntPtr hwnd = GetOpenClipboardWindow();
            if (hwnd == IntPtr.Zero) {
                hwnd = GetClipboardOwner();
            }
            
            if (hwnd == IntPtr.Zero) {
                hwnd = GetForegroundWindow();
            }
            
            if (hwnd != IntPtr.Zero) {
                uint processId = 0;
                GetWindowThreadProcessId(hwnd, out processId);
                
                if (processId != 0) {
                    System.Diagnostics.Process process = System.Diagnostics.Process.GetProcessById((int)processId);
                    info.ProcessName = process.ProcessName;
                    info.ProcessId = process.Id;
                    try {
                        info.ProcessPath = process.MainModule.FileName;
                    } catch {
                        info.ProcessPath = "Access Denied";
                    }
                    
                    // 창 제목 가져오기
                    StringBuilder sb = new StringBuilder(256);
                    GetWindowText(hwnd, sb, 256);
                    info.WindowTitle = sb.ToString();
                    
                    // 창 소유자 찾기
                    IntPtr owner = GetWindow(hwnd, GW_OWNER);
                    if (owner != IntPtr.Zero) {
                        StringBuilder ownerSb = new StringBuilder(256);
                        GetWindowText(owner, ownerSb, 256);
                        if (ownerSb.Length > 0) {
                            info.WindowTitle = ownerSb.ToString() + " > " + info.WindowTitle;
                        }
                    }
                }
            }
        } catch (Exception ex) {
            info.ProcessName = "Unknown";
            info.Error = ex.Message;
        }
        return info;
    }
}

public class ClipboardInfo {
    public string ProcessName { get; set; }
    public int ProcessId { get; set; }
    public string ProcessPath { get; set; }
    public string WindowTitle { get; set; }
    public string Error { get; set; }
    
    public ClipboardInfo() {
        ProcessName = "Unknown";
        ProcessId = 0;
        ProcessPath = "Unknown";
        WindowTitle = "Unknown";
        Error = "";
    }
}
"@ -ErrorAction Stop
        $typeLoaded = $true
        Write-Host "  [OK] Win32 API 타입 로드 완료" -ForegroundColor Green
    } else {
        $typeLoaded = $true
        Write-Host "  [OK] Win32 API 타입 이미 로드됨" -ForegroundColor Green
    }
} catch {
    Write-Host "  [WARN] Win32 API 타입 로드 실패: $($_.Exception.Message)" -ForegroundColor Yellow
    Write-Host "  대체 방법을 사용합니다..." -ForegroundColor Yellow
    $typeLoaded = $false
}
Write-Host ""

# 대체 방법용 Win32 Helper 타입 로드
$helperTypeLoaded = $false
try {
    if (-not ([System.Management.Automation.PSTypeName]'Win32Helper').Type) {
        $helperTypeCode = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public class Win32Helper {
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    
    [DllImport("user32.dll")]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
}
'@
        Add-Type -TypeDefinition $helperTypeCode -ErrorAction Stop
        $helperTypeLoaded = $true
    } else {
        $helperTypeLoaded = $true
    }
} catch {
    $helperTypeLoaded = $false
}

# 대체 방법: PowerShell 네이티브 함수
function Get-ClipboardInfoNative {
    $info = @{
        ProcessName = "Unknown"
        ProcessId = 0
        ProcessPath = "Unknown"
        WindowTitle = "Unknown"
        Error = ""
    }
    
    try {
        if ($helperTypeLoaded) {
            try {
                $hwnd = [Win32Helper]::GetForegroundWindow()
                if ($hwnd -ne [IntPtr]::Zero) {
                    $processId = 0
                    [Win32Helper]::GetWindowThreadProcessId($hwnd, [ref]$processId)
                    
                    if ($processId -ne 0) {
                        $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
                        if ($process) {
                            $info.ProcessName = $process.ProcessName
                            $info.ProcessId = $process.Id
                            
                            try {
                                $info.ProcessPath = $process.Path
                            } catch {
                                $info.ProcessPath = "Access Denied"
                            }
                            
                            try {
                                $sb = New-Object System.Text.StringBuilder 256
                                [Win32Helper]::GetWindowText($hwnd, $sb, 256)
                                $info.WindowTitle = $sb.ToString()
                            } catch {
                                # 창 제목 가져오기 실패
                            }
                        }
                    }
                }
            } catch {
                $info.Error = $_.Exception.Message
            }
        } else {
            # Win32Helper를 사용할 수 없으면 현재 포그라운드 프로세스 추정
            try {
                Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
                $processes = Get-Process | Where-Object { $_.MainWindowTitle -ne "" } | Sort-Object WorkingSet -Descending | Select-Object -First 1
                if ($processes) {
                    $info.ProcessName = $processes.ProcessName
                    $info.ProcessId = $processes.Id
                    try {
                        $info.ProcessPath = $processes.Path
                    } catch {
                        $info.ProcessPath = "Access Denied"
                    }
                    $info.WindowTitle = $processes.MainWindowTitle
                }
            } catch {
                $info.Error = $_.Exception.Message
            }
        }
    } catch {
        $info.Error = $_.Exception.Message
    }
    
    return $info
}

# 로그 파일 경로
$logDir = Join-Path $env:USERPROFILE "Desktop\AHK_처리_도구\ClipboardLogs"
$logFile = Join-Path $logDir "clipboard_log_$(Get-Date -Format 'yyyyMMdd').txt"
$logFileFull = Join-Path $logDir "clipboard_full_$(Get-Date -Format 'yyyyMMdd').txt"

# 로그 디렉토리 생성
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

# 통계 변수
$stats = @{
    TotalCopies = 0
    Processes = @{}
    StartTime = Get-Date
}

# 클립보드 내용 분석 함수
function Get-TextStatistics {
    param([string]$Text)
    
    $stats = @{
        TotalLength = $Text.Length
        CharCount = $Text.Length
        LineCount = 0
        WordCount = 0
        FirstLine = ""
        LastLine = ""
        HasUrls = $false
        HasEmails = $false
        HasSpecialChars = $false
        Encoding = "UTF-8"
        Preview = ""
        FullPreview = ""
    }
    
    if ([string]::IsNullOrEmpty($Text)) {
        return $stats
    }
    
    # 줄 수 계산
    $lines = $Text -split "`r?`n"
    $stats.LineCount = $lines.Count
    
    # 첫 줄과 마지막 줄
    if ($lines.Count -gt 0) {
        $stats.FirstLine = $lines[0].Trim()
        if ($stats.FirstLine.Length -gt 100) {
            $stats.FirstLine = $stats.FirstLine.Substring(0, 100) + "..."
        }
        $stats.LastLine = $lines[-1].Trim()
        if ($stats.LastLine.Length -gt 100) {
            $stats.LastLine = $stats.LastLine.Substring(0, 100) + "..."
        }
    }
    
    # 단어 수 계산 (공백으로 분리)
    $words = $Text -split '\s+' | Where-Object { $_.Length -gt 0 }
    $stats.WordCount = $words.Count
    
    # URL 감지
    $urlPattern = '(https?://[^\s]+|www\.[^\s]+)'
    if ($Text -match $urlPattern) {
        $stats.HasUrls = $true
    }
    
    # 이메일 감지
    $emailPattern = '\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b'
    if ($Text -match $emailPattern) {
        $stats.HasEmails = $true
    }
    
    # 특수 문자 감지 (일반 텍스트가 아닌 문자)
    $specialCharPattern = '[^\w\s\uAC00-\uD7A3]'
    if ($Text -match $specialCharPattern) {
        $stats.HasSpecialChars = $true
    }
    
    # 미리보기 생성 (300자)
    $stats.Preview = if ($Text.Length -gt 300) { 
        $Text.Substring(0, 300) + "..." 
    } else { 
        $Text 
    }
    
    # 전체 미리보기 (줄바꿈 유지, 500자)
    $stats.FullPreview = if ($Text.Length -gt 500) { 
        $Text.Substring(0, 500) + "`n...[생략됨]..." 
    } else { 
        $Text 
    }
    
    return $stats
}

# 클립보드 형식 감지
function Get-ClipboardFormats {
    $formats = @()
    
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
        
        # 다양한 클립보드 형식 확인
        if ([System.Windows.Forms.Clipboard]::ContainsText()) {
            $formats += "Text"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsText([System.Windows.Forms.TextDataFormat]::UnicodeText)) {
            $formats += "UnicodeText"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsText([System.Windows.Forms.TextDataFormat]::Html)) {
            $formats += "HTML"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsText([System.Windows.Forms.TextDataFormat]::Rtf)) {
            $formats += "RTF"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsImage()) {
            $formats += "Image"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
            $formats += "FileList"
        }
        if ([System.Windows.Forms.Clipboard]::ContainsAudio()) {
            $formats += "Audio"
        }
    } catch {
        # 오류 발생 시 무시
    }
    
    return $formats -join ", "
}

# 로그 함수
function Write-ClipboardLog {
    param(
        [Parameter(Mandatory=$true)]
        $ClipboardInfo,
        [Parameter(Mandatory=$true)]
        [string]$Text
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
    
    # 텍스트 통계 분석
    $textStats = Get-TextStatistics -Text $Text
    
    # 클립보드 형식 확인
    $clipboardFormats = Get-ClipboardFormats
    
    # ClipboardInfo 객체 또는 hashtable 처리
    $procName = if ($ClipboardInfo.ProcessName) { $ClipboardInfo.ProcessName } else { "Unknown" }
    $procId = if ($ClipboardInfo.ProcessId) { $ClipboardInfo.ProcessId } else { 0 }
    $procPath = if ($ClipboardInfo.ProcessPath) { $ClipboardInfo.ProcessPath } else { "Unknown" }
    $windowTitle = if ($ClipboardInfo.WindowTitle) { $ClipboardInfo.WindowTitle } else { "Unknown" }
    
    # 통계 업데이트
    $stats.TotalCopies++
    if (-not $stats.Processes.ContainsKey($procName)) {
        $stats.Processes[$procName] = 0
    }
    $stats.Processes[$procName]++
    
    # 요약 로그 (더 상세한 정보)
    $previewSingleLine = $textStats.Preview -replace "`r`n", " | " -replace "`n", " | " -replace "`r", " | "
    $logEntry = "[$timestamp] | PID: $procId | Process: $procName | Window: $windowTitle | Format: $clipboardFormats | Length: $($textStats.TotalLength) chars ($($textStats.LineCount) lines, $($textStats.WordCount) words) | Preview: $previewSingleLine"
    
    # 콘솔 출력 (더 상세한 정보)
    Write-Host "[$timestamp]" -ForegroundColor Green -NoNewline
    Write-Host " | " -NoNewline
    Write-Host "PID: $procId" -ForegroundColor Cyan -NoNewline
    Write-Host " | " -NoNewline
    Write-Host "$procName" -ForegroundColor Yellow -NoNewline
    Write-Host " | " -NoNewline
    Write-Host "$windowTitle" -ForegroundColor White
    Write-Host "  Format: $clipboardFormats" -ForegroundColor Magenta
    Write-Host "  Length: $($textStats.TotalLength) chars | Lines: $($textStats.LineCount) | Words: $($textStats.WordCount)" -ForegroundColor Cyan
    if ($textStats.HasUrls) {
        Write-Host "  [URL 포함]" -ForegroundColor Green
    }
    if ($textStats.HasEmails) {
        Write-Host "  [이메일 포함]" -ForegroundColor Green
    }
    if ($textStats.FirstLine) {
        Write-Host "  첫 줄: $($textStats.FirstLine)" -ForegroundColor Gray
    }
    Write-Host "  Preview: $($textStats.Preview)" -ForegroundColor Gray
    Write-Host ""
    
    # 요약 파일에 저장
    Add-Content -Path $logFile -Value $logEntry -Encoding UTF8
    
    # 상세 파일에 저장 (더 많은 정보 포함)
    $fullEntry = @"
========================================
[$timestamp]
========================================
프로세스 정보:
  Process ID: $procId
  Process Name: $procName
  Process Path: $procPath
  Window Title: $windowTitle
========================================
클립보드 형식: $clipboardFormats
========================================
텍스트 통계:
  총 문자 수: $($textStats.TotalLength) chars
  줄 수: $($textStats.LineCount) lines
  단어 수: $($textStats.WordCount) words
  URL 포함: $(if ($textStats.HasUrls) { "Yes" } else { "No" })
  이메일 포함: $(if ($textStats.HasEmails) { "Yes" } else { "No" })
  특수 문자 포함: $(if ($textStats.HasSpecialChars) { "Yes" } else { "No" })
========================================
첫 줄:
$($textStats.FirstLine)
========================================
마지막 줄:
$($textStats.LastLine)
========================================
전체 내용:
$($textStats.FullPreview)
========================================
전체 텍스트 (원본):
$Text
========================================

"@
    Add-Content -Path $logFileFull -Value $fullEntry -Encoding UTF8
}

# 통계 출력
function Show-Statistics {
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "통계 정보" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "실행 시간: $((Get-Date) - $stats.StartTime)" -ForegroundColor White
    Write-Host "총 복사 횟수: $($stats.TotalCopies)" -ForegroundColor White
    Write-Host ""
    Write-Host "프로세스별 복사 횟수:" -ForegroundColor Yellow
    
    $sortedProcesses = $stats.Processes.GetEnumerator() | Sort-Object Value -Descending
    foreach ($proc in $sortedProcesses) {
        $percentage = [Math]::Round(($proc.Value / $stats.TotalCopies) * 100, 2)
        Write-Host "  $($proc.Key): $($proc.Value)회 ($percentage%)" -ForegroundColor Cyan
    }
    Write-Host ""
}

# 클립보드 변경 감지
function Start-ClipboardMonitor {
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "클립보드 모니터링 시작 (고급 버전)" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host ""
    
    # 타입 로드 상태 표시
    if ($typeLoaded) {
        Write-Host "모드: Win32 API (고급 추적)" -ForegroundColor Green
    } else {
        Write-Host "모드: 네이티브 방법 (기본 추적)" -ForegroundColor Yellow
    }
    Write-Host ""
    
    Write-Host "요약 로그: $logFile" -ForegroundColor Yellow
    Write-Host "상세 로그: $logFileFull" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "모니터링 중... (종료하려면 Ctrl+C를 누르세요)" -ForegroundColor Yellow
    Write-Host "통계 보기: 주기적으로 자동 표시됩니다" -ForegroundColor Gray
    Write-Host ""
    
    $lastClipboardText = ""
    $lastClipboardTime = [DateTime]::MinValue
    $lastClipboardHash = ""
    $lastStatsTime = Get-Date
    
    while ($true) {
        try {
            $currentTime = Get-Date
            $clipboardChanged = $false
            $currentText = ""
            $clipboardContent = ""
            
            # 클립보드 형식 확인 및 내용 가져오기
            if ([System.Windows.Forms.Clipboard]::ContainsText()) {
                $currentText = [System.Windows.Forms.Clipboard]::GetText()
                $currentHash = $currentText.GetHashCode()
                
                # 이전과 다른 텍스트이고, 최소 200ms 이상 경과한 경우 (중복 방지)
                if ($currentText -ne $lastClipboardText -and $currentHash -ne $lastClipboardHash -and ($currentTime - $lastClipboardTime).TotalMilliseconds -gt 200) {
                    $clipboardChanged = $true
                    $clipboardContent = $currentText
                }
            } elseif ([System.Windows.Forms.Clipboard]::ContainsImage()) {
                # 이미지가 복사된 경우
                try {
                    $image = [System.Windows.Forms.Clipboard]::GetImage()
                    if ($image) {
                        $imageHash = $image.GetHashCode().ToString()
                        if ($imageHash -ne $lastClipboardHash -and ($currentTime - $lastClipboardTime).TotalMilliseconds -gt 200) {
                            $clipboardChanged = $true
                            $clipboardContent = "[이미지] 크기: $($image.Width)x$($image.Height) pixels, 포맷: $($image.PixelFormat)"
                            $currentText = "[이미지 클립보드]"
                        }
                    }
                } catch {
                    # 이미지 가져오기 실패
                }
            } elseif ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
                # 파일이 복사된 경우
                try {
                    $files = [System.Windows.Forms.Clipboard]::GetFileDropList()
                    if ($files.Count -gt 0) {
                        $fileList = $files -join "; "
                        $fileHash = $fileList.GetHashCode()
                        if ($fileHash -ne $lastClipboardHash -and ($currentTime - $lastClipboardTime).TotalMilliseconds -gt 200) {
                            $clipboardChanged = $true
                            $clipboardContent = "[파일 목록] $($files.Count)개 파일: $fileList"
                            $currentText = "[파일 클립보드]"
                        }
                    }
                } catch {
                    # 파일 목록 가져오기 실패
                }
            }
            
            # 클립보드 변경 감지 시 로그 기록
            if ($clipboardChanged) {
                try {
                    # 클립보드 정보 가져오기
                    $clipInfo = $null
                    
                    if ($typeLoaded) {
                        try {
                            $clipInfo = [ClipboardTracker]::GetClipboardInfo()
                        } catch {
                            # Win32 API 실패 시 대체 방법 사용
                            $clipInfo = Get-ClipboardInfoNative
                        }
                    } else {
                        # 대체 방법 사용
                        $clipInfo = Get-ClipboardInfoNative
                    }
                    
                    # 로그 기록
                    Write-ClipboardLog -ClipboardInfo $clipInfo -Text $clipboardContent
                    
                    $lastClipboardText = $currentText
                    $lastClipboardHash = if ($clipboardContent) { $clipboardContent.GetHashCode() } else { "" }
                    $lastClipboardTime = $currentTime
                } catch {
                    # 오류 발생 시에도 기본 정보 기록
                    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
                    $contentPreview = if ($clipboardContent.Length -gt 100) { $clipboardContent.Substring(0, 100) } else { $clipboardContent }
                    $errorEntry = "[$timestamp] | Error: $($_.Exception.Message) | Content: $contentPreview"
                    Write-Host $errorEntry -ForegroundColor Red
                    Add-Content -Path $logFile -Value $errorEntry -Encoding UTF8
                }
            }
            
            # 5분마다 통계 표시
            if (($currentTime - $lastStatsTime).TotalMinutes -ge 5) {
                Show-Statistics
                $lastStatsTime = $currentTime
            }
            
            # 100ms 대기 (CPU 사용량 최소화)
            Start-Sleep -Milliseconds 100
            
        } catch {
            # 클립보드 접근 오류 시 잠시 대기
            Start-Sleep -Milliseconds 500
        }
    }
}

# 종료 처리
function Stop-ClipboardMonitor {
    Write-Host ""
    Show-Statistics
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Yellow
    Write-Host "클립보드 모니터링 종료" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Yellow
    Write-Host "요약 로그: $logFile" -ForegroundColor Green
    Write-Host "상세 로그: $logFileFull" -ForegroundColor Green
}

# Ctrl+C 핸들러
$null = Register-ObjectEvent -InputObject ([System.Console]) -EventName "CancelKeyPress" -Action {
    Stop-ClipboardMonitor
    exit
}

# 메인 실행
try {
    # Windows Forms 로드 (클립보드 접근용)
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    
    Start-ClipboardMonitor
} catch {
    Write-Host "오류 발생: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "스택 추적: $($_.ScriptStackTrace)" -ForegroundColor Red
} finally {
    Stop-ClipboardMonitor
}

