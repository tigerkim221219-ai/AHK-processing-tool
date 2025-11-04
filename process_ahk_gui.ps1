# AHK 파일 자동 처리 GUI 응용프로그램
# PowerShell WinForms GUI

# ============================================
# USER RULES (사용자 규칙)
# ============================================
# 문제가 발생하면 해결될 때까지 반복 수정 및 검증을 진행합니다.
# - 수정 후 실제로 작동하는지 확인
# - 문제가 해결되지 않으면 다시 수정
# - 문제가 완전히 해결될 때까지 반복
# ============================================

# 출력 방지: 모든 반환값을 억제하여 숫자 출력 문제 해결
# PowerShell 출력 스트림 리다이렉션 (숫자 출력 완전 억제)
$global:PSDefaultParameterValues = @{'*:OutVariable' = 'null'; '*:ErrorVariable' = 'null'}
$ErrorActionPreference = 'SilentlyContinue'
$WarningPreference = 'SilentlyContinue'

# UTF-8 인코딩 설정 (출력 억제)
$null = [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$null = $OutputEncoding = [System.Text.Encoding]::UTF8
$PSDefaultParameterValues['*:Encoding'] = 'utf8'

# chcp 명령 출력 완전 억제 (숫자 출력 방지)
# cmd /c를 사용하여 출력을 완전히 억제
$null = cmd /c "chcp 65001 >nul 2>&1" 2>&1 | Out-Null

# Add-Type 출력 억제
$null = Add-Type -AssemblyName System.Windows.Forms 2>&1 | Out-Null
$null = Add-Type -AssemblyName System.Drawing 2>&1 | Out-Null

# 에러 액션 복원
$ErrorActionPreference = 'Continue'

# 한국어 폰트 설정
$koreanFont = New-Object System.Drawing.Font("Malgun Gothic", 9, [System.Drawing.FontStyle]::Regular)

# 설정 파일 경로
$settingsFile = Join-Path $PSScriptRoot "process_ahk_gui_settings.json"

# 창 설정 로드
function Load-WindowSettings {
    if (Test-Path $settingsFile) {
        try {
            $settings = Get-Content $settingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
            return $settings
        } catch {
            Write-Host "설정 파일 로드 실패: $_" -ForegroundColor Yellow
        }
    }
    return $null
}

# 창 설정 저장
function Save-WindowSettings {
    param(
        [System.Windows.Forms.Form]$Form
    )
    
    $settings = @{
        WindowState = $Form.WindowState.ToString()
        Location = @{
            X = $Form.Location.X
            Y = $Form.Location.Y
        }
        Size = @{
            Width = $Form.Size.Width
            Height = $Form.Size.Height
        }
    }
    
    try {
        $settings | ConvertTo-Json | Set-Content $settingsFile -Encoding UTF8 -Force
    } catch {
        Write-Host "설정 저장 실패: $_" -ForegroundColor Yellow
    }
}

# 메인 폼 생성
$form = New-Object System.Windows.Forms.Form
$form.Text = "AHK 파일 자동 처리 도구"
$form.Font = $koreanFont
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Font

# 창 설정 로드 및 적용
$savedSettings = Load-WindowSettings
if ($savedSettings) {
    if ($savedSettings.Size) {
        $form.Size = New-Object System.Drawing.Size($savedSettings.Size.Width, $savedSettings.Size.Height)
    } else {
        $form.Size = New-Object System.Drawing.Size(900, 700)
    }
    
    if ($savedSettings.Location) {
        $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
        $form.Location = New-Object System.Drawing.Point($savedSettings.Location.X, $savedSettings.Location.Y)
    } else {
        $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    }
    
    if ($savedSettings.WindowState) {
        try {
            $form.WindowState = [System.Windows.Forms.FormWindowState]::$($savedSettings.WindowState)
        } catch {
            $form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
        }
    }
} else {
    $form.Size = New-Object System.Drawing.Size(900, 700)
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
}

$form.MinimumSize = New-Object System.Drawing.Size(600, 400)

# 창 크기/위치 변경 이벤트
$form.Add_ResizeEnd({
    if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Normal) {
        Save-WindowSettings -Form $form
    }
})

$form.Add_LocationChanged({
    if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Normal) {
        Save-WindowSettings -Form $form
    }
})

$form.Add_FormClosing({
    Save-WindowSettings -Form $form
})

# 메인 패널 (TableLayoutPanel 사용)
$mainPanel = New-Object System.Windows.Forms.TableLayoutPanel
$mainPanel.Dock = [System.Windows.Forms.DockStyle]::Fill
$mainPanel.ColumnCount = 1
$mainPanel.RowCount = 4
$mainPanel.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$mainPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
$mainPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
$mainPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$mainPanel.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
$mainPanel.Padding = New-Object System.Windows.Forms.Padding(10)

# 파일 선택 패널
$filePanel = New-Object System.Windows.Forms.FlowLayoutPanel
$filePanel.AutoSize = $true
$filePanel.FlowDirection = [System.Windows.Forms.FlowDirection]::LeftToRight
$filePanel.Dock = [System.Windows.Forms.DockStyle]::Fill

$fileLabel = New-Object System.Windows.Forms.Label
$fileLabel.Text = "AHK 파일:"
$fileLabel.AutoSize = $true
$fileLabel.Font = New-Object System.Drawing.Font("Malgun Gothic", 9, [System.Drawing.FontStyle]::Bold)
$fileLabel.Margin = New-Object System.Windows.Forms.Padding(0, 5, 5, 5)

$fileTextBox = New-Object System.Windows.Forms.TextBox
$fileTextBox.Font = $koreanFont
$fileTextBox.Width = 400
$fileTextBox.Margin = New-Object System.Windows.Forms.Padding(0, 5, 5, 5)

$browseButton = New-Object System.Windows.Forms.Button
$browseButton.Text = "파일 선택"
$browseButton.Font = $koreanFont
$browseButton.AutoSize = $true
$browseButton.Margin = New-Object System.Windows.Forms.Padding(0, 5, 5, 5)

$processButton = New-Object System.Windows.Forms.Button
$processButton.Text = "처리 시작"
$processButton.Font = New-Object System.Drawing.Font("Malgun Gothic", 9, [System.Drawing.FontStyle]::Bold)
$processButton.AutoSize = $true
$processButton.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 215)
$processButton.ForeColor = [System.Drawing.Color]::White
$processButton.Margin = New-Object System.Windows.Forms.Padding(0, 5, 0, 5)

$filePanel.Controls.AddRange(@($fileLabel, $fileTextBox, $browseButton, $processButton))

# 진행 상태 레이블
$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = "대기 중..."
$statusLabel.AutoSize = $true
$statusLabel.Font = $koreanFont
$statusLabel.ForeColor = [System.Drawing.Color]::Gray
$statusLabel.Margin = New-Object System.Windows.Forms.Padding(0, 5, 0, 5)

# 로그 출력 영역 (RichTextBox with ScrollBar)
$logRichTextBox = New-Object System.Windows.Forms.RichTextBox
$logRichTextBox.Font = $koreanFont
$logRichTextBox.Dock = [System.Windows.Forms.DockStyle]::Fill
$logRichTextBox.ReadOnly = $true
$logRichTextBox.BackColor = [System.Drawing.Color]::Black
$logRichTextBox.ForeColor = [System.Drawing.Color]::White
$logRichTextBox.WordWrap = $true  # 자동 줄바꿈
$logRichTextBox.ScrollBars = [System.Windows.Forms.RichTextBoxScrollBars]::Vertical  # 세로 스크롤바

# 로그 출력 함수
function Write-Log {
    param(
        [string]$Message,
        [System.Drawing.Color]$Color = [System.Drawing.Color]::White
    )
    
    # 메시지가 null이거나 비어있으면 처리하지 않음 (숫자 출력 방지)
    if ([string]::IsNullOrWhiteSpace($Message)) {
        return
    }
    
    $logRichTextBox.SelectionStart = $logRichTextBox.TextLength
    $logRichTextBox.SelectionLength = 0
    $logRichTextBox.SelectionColor = $Color
    $logRichTextBox.AppendText($Message + "`r`n")
    $logRichTextBox.SelectionColor = $logRichTextBox.ForeColor
    $logRichTextBox.ScrollToCaret()
    $logRichTextBox.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
}

# 하단 패널 (닫기 버튼)
$bottomPanel = New-Object System.Windows.Forms.FlowLayoutPanel
$bottomPanel.AutoSize = $true
$bottomPanel.FlowDirection = [System.Windows.Forms.FlowDirection]::RightToLeft
$bottomPanel.Dock = [System.Windows.Forms.DockStyle]::Fill
$bottomPanel.Margin = New-Object System.Windows.Forms.Padding(0, 10, 0, 0)

$closeButton = New-Object System.Windows.Forms.Button
$closeButton.Text = "닫기"
$closeButton.Font = $koreanFont
$closeButton.AutoSize = $true
$closeButton.Margin = New-Object System.Windows.Forms.Padding(5, 0, 0, 0)

$bottomPanel.Controls.Add($closeButton)

# 메인 패널에 컨트롤 추가
$mainPanel.Controls.Add($filePanel, 0, 0)
$mainPanel.Controls.Add($statusLabel, 0, 1)
$mainPanel.Controls.Add($logRichTextBox, 0, 2)
$mainPanel.Controls.Add($bottomPanel, 0, 3)

$form.Controls.Add($mainPanel)

# 파일 선택 버튼 이벤트
$browseButton.Add_Click({
    $openFileDialog = New-Object System.Windows.Forms.OpenFileDialog
    $openFileDialog.Filter = "AHK 파일 (*.ahk)|*.ahk|모든 파일 (*.*)|*.*"
    $openFileDialog.Title = "AHK 파일 선택"
    $openFileDialog.CheckFileExists = $true
    
    $dialogResult = $openFileDialog.ShowDialog()
    $null = $dialogResult  # 반환값 출력 방지
    if ($dialogResult -eq [System.Windows.Forms.DialogResult]::OK) {
        $fileTextBox.Text = $openFileDialog.FileName
    }
})

# 드래그 앤 드롭 지원
$form.AllowDrop = $true
$fileTextBox.AllowDrop = $true

$form.Add_DragEnter({
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
    } else {
        $e.Effect = [System.Windows.Forms.DragDropEffects]::None
    }
})

$form.Add_DragDrop({
    param($sender, $e)
    $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($files -and $files.Length -gt 0) {
        $fileTextBox.Text = $files[0]
    }
})

$fileTextBox.Add_DragEnter({
    param($sender, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
    } else {
        $e.Effect = [System.Windows.Forms.DragDropEffects]::None
    }
})

$fileTextBox.Add_DragDrop({
    param($sender, $e)
    $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($files -and $files.Length -gt 0) {
        $fileTextBox.Text = $files[0]
    }
})

# 처리 시작 버튼 이벤트
$processButton.Add_Click({
    $filePath = $fileTextBox.Text.Trim()
    
    # 따옴표 제거
    $filePath = $filePath.Trim([char]34).Trim([char]39)
    
    if ([string]::IsNullOrWhiteSpace($filePath)) {
        [System.Windows.Forms.MessageBox]::Show("파일을 선택해주세요.", "알림", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Information)
        return
    }
    
    # 절대 경로로 변환
    try {
        $filePath = (Resolve-Path $filePath -ErrorAction Stop).Path
    } catch {
        [System.Windows.Forms.MessageBox]::Show("파일을 찾을 수 없습니다.`n`n$filePath", "오류", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Error)
        return
    }
    
    if (-not (Test-Path $filePath)) {
        [System.Windows.Forms.MessageBox]::Show("파일을 찾을 수 없습니다.`n`n$filePath", "오류", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Error)
        return
    }
    
    if ((Get-Item $filePath).Extension -ne '.ahk') {
        [System.Windows.Forms.MessageBox]::Show("AHK 파일만 처리할 수 있습니다.", "오류", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Error)
        return
    }
    
    # 버튼 비활성화
    $processButton.Enabled = $false
    $browseButton.Enabled = $false
    $fileTextBox.ReadOnly = $true
    
    # 로그 초기화
    $logRichTextBox.Clear()
    $statusLabel.Text = "처리 중..."
    $statusLabel.ForeColor = [System.Drawing.Color]::Blue
    
    # 파일 경로 정보 표시 (정규화된 경로)
    $fileDir = Split-Path $filePath -Parent
    $fileName = Split-Path $filePath -Leaf
    
    Write-Log "========================================" ([System.Drawing.Color]::Cyan)
    Write-Log "AHK 파일 자동 처리 시작" ([System.Drawing.Color]::Cyan)
    Write-Log "========================================" ([System.Drawing.Color]::Cyan)
    Write-Log "파일: $fileName" ([System.Drawing.Color]::White)
    Write-Log "경로: $fileDir" ([System.Drawing.Color]::Gray)
    Write-Log "전체 경로: $filePath" ([System.Drawing.Color]::Gray)
    
    # 출력 캡처를 위한 임시 파일
    $timestamp = Get-Date -Format 'yyyyMMddHHmmss'
    $outputFile = Join-Path $env:TEMP "process_ahk_output_$timestamp.txt"
    $errorFile = Join-Path $env:TEMP "process_ahk_error_$timestamp.txt"
    $psScriptFile = Join-Path $env:TEMP "process_ahk_run_$timestamp.ps1"
    
    # 스크립트 경로 준비 (절대 경로로 변환)
    $processAhkScript = Join-Path $PSScriptRoot "process_ahk.ps1"
    if (-not (Test-Path $processAhkScript)) {
        [System.Windows.Forms.MessageBox]::Show("스크립트 파일을 찾을 수 없습니다.`n`n$processAhkScript", "오류", 
            [System.Windows.Forms.MessageBoxButtons]::OK, 
            [System.Windows.Forms.MessageBoxIcon]::Error)
        $processButton.Enabled = $true
        $browseButton.Enabled = $true
        $fileTextBox.ReadOnly = $false
        return
    }
    $processAhkScript = (Resolve-Path $processAhkScript).Path
    
    # 경로 정보를 별도 파일로 저장 (한글 경로 문제 해결)
    $pathInfoFile = Join-Path $env:TEMP "process_ahk_paths_$timestamp.txt"
    $pathInfo = @{
        ScriptPath = $processAhkScript
        FilePath = $filePath
        OutputFile = $outputFile
        ErrorFile = $errorFile
    }
    $pathInfo | ConvertTo-Json -Depth 10 | Out-File $pathInfoFile -Encoding UTF8 -Force
    
    # PowerShell 프로세스로 실행 (경로 정보 파일 사용)
    # 경로 정보 파일 경로를 Base64로 인코딩하여 안전하게 전달
    $pathInfoFileBase64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($pathInfoFile))
    
    $psScript = @"
`$ErrorActionPreference = 'Continue'
`$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
`$scriptSuccess = `$true
`$exitCode = 0
try {
    # 경로 정보 파일 경로 복원 (Base64 디코딩)
    `$pathInfoFileBytes = [System.Convert]::FromBase64String('$pathInfoFileBase64')
    `$pathInfoFilePath = [System.Text.Encoding]::UTF8.GetString(`$pathInfoFileBytes)
    
    # 경로 정보 파일에서 읽기
    if (-not (Test-Path `$pathInfoFilePath)) {
        throw "경로 정보 파일을 찾을 수 없습니다: `$pathInfoFilePath"
    }
    
    `$pathInfoContent = Get-Content `$pathInfoFilePath -Raw -Encoding UTF8
    `$pathInfo = `$pathInfoContent | ConvertFrom-Json
    
    `$scriptPath = `$pathInfo.ScriptPath
    `$filePath = `$pathInfo.FilePath
    `$outputFile = `$pathInfo.OutputFile
    `$errorFile = `$pathInfo.ErrorFile
    
    # 경로 확인 및 절대 경로로 변환
    try {
        `$scriptPath = (Resolve-Path `$scriptPath -ErrorAction Stop).Path
    } catch {
        throw "스크립트 파일을 찾을 수 없습니다 (원본: `$(`$pathInfo.ScriptPath)): `$_"
    }
    
    try {
        `$filePath = (Resolve-Path `$filePath -ErrorAction Stop).Path
    } catch {
        throw "처리할 파일을 찾을 수 없습니다 (원본: `$(`$pathInfo.FilePath)): `$_"
    }
    
    # GUI 모드 환경 변수 설정 (Read-Host 건너뛰기)
    `$env:PROCESS_AHK_GUI_MODE = "1"
    
    # 스크립트 실행
    & `$scriptPath -Files @(`$filePath) *> `$outputFile
    if (-not `$?) {
        `$scriptSuccess = `$false
        `$exitCode = 1
    }
    
    # 환경 변수 정리
    Remove-Item Env:PROCESS_AHK_GUI_MODE -ErrorAction SilentlyContinue
} catch {
    `$errorMsg = "예외 발생: `$_"
    try {
        `$errorMsg | Out-File `$errorFile -Encoding UTF8 -Append
    } catch {
        # errorFile이 없을 수 있으므로 기본 경로 사용
        `$defaultErrorFile = [System.IO.Path]::Combine([System.Environment]::GetEnvironmentVariable('TEMP'), 'process_ahk_error_default.txt')
        `$errorMsg | Out-File `$defaultErrorFile -Encoding UTF8 -Append
    }
    `$scriptSuccess = `$false
    `$exitCode = 1
} finally {
    # 경로 정보 파일 삭제
    try {
        if (Test-Path `$pathInfoFilePath) {
            Remove-Item `$pathInfoFilePath -Force -ErrorAction SilentlyContinue
        }
    } catch {}
    # ExitCode 파일에 저장 (성공: 0, 실패: 1)
    try {
        if (`$errorFile) {
            "`$exitCode" | Out-File `$errorFile -Encoding UTF8 -Append
        }
    } catch {}
}
"@
    
    $psScript | Out-File $psScriptFile -Encoding UTF8 -Force
    
    # 프로세스 시작
    $processInfo = New-Object System.Diagnostics.ProcessStartInfo
    $processInfo.FileName = "powershell.exe"
    $processInfo.Arguments = "-ExecutionPolicy Bypass -NoProfile -File `"$psScriptFile`""
    $processInfo.CreateNoWindow = $true
    $processInfo.UseShellExecute = $false
    $processInfo.RedirectStandardOutput = $false
    $processInfo.RedirectStandardError = $false
    # GUI 모드 환경 변수 설정 (Read-Host 건너뛰기)
    $processInfo.EnvironmentVariables["PROCESS_AHK_GUI_MODE"] = "1"
    
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $processInfo
    $null = $process.Start()
    
    # 출력 파일 모니터링 타이머 (변수 캡처)
    $script:lastPosition = 0
    $script:monitorOutputFile = $outputFile
    $script:monitorErrorFile = $errorFile
    $script:monitorScriptFile = $psScriptFile
    $script:monitorPathInfoFile = $pathInfoFile
    $script:monitorProcess = $process
    $script:monitorStatusLabel = $statusLabel
    $script:monitorProcessButton = $processButton
    $script:monitorBrowseButton = $browseButton
    $script:monitorFileTextBox = $fileTextBox
    $script:monitorStartTime = Get-Date
    $script:monitorMaxDuration = New-TimeSpan -Minutes 10  # 최대 10분
    $script:monitorCompleted = $false
    
    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 300
    $script:monitorTimer = $timer
    
    $timer.Add_Tick({
        # 타이머가 이미 정리되었는지 확인 (즉시 리턴)
        if (-not $script:monitorTimer -or $script:monitorCompleted -or $null -eq $script:monitorProcess) {
            # 타이머가 이미 정리되었거나 완료되었으면 즉시 정지
            if ($script:monitorTimer) {
                try {
                    $script:monitorTimer.Stop()
                    $script:monitorTimer.Dispose()
                    $script:monitorTimer = $null
                } catch {}
            }
            return
        }
        
        # 타임아웃 확인
        $elapsed = (Get-Date) - $script:monitorStartTime
        if ($elapsed -gt $script:monitorMaxDuration) {
            $script:monitorCompleted = $true
            if ($script:monitorTimer) {
                $script:monitorTimer.Stop()
                $script:monitorTimer.Dispose()
                $script:monitorTimer = $null
            }
            
            # 프로세스 강제 종료
            try {
                if (-not $script:monitorProcess.HasExited) {
                    $script:monitorProcess.Kill()
                    Start-Sleep -Milliseconds 500
                }
            } catch {}
            
            $script:monitorStatusLabel.Text = "처리 시간 초과 (10분)"
            $script:monitorStatusLabel.ForeColor = [System.Drawing.Color]::Red
            Write-Log "처리 시간이 초과되었습니다 (10분). 프로세스를 강제 종료했습니다." ([System.Drawing.Color]::Red)
            
            # 버튼 활성화
            $script:monitorProcessButton.Enabled = $true
            $script:monitorBrowseButton.Enabled = $true
            $script:monitorFileTextBox.ReadOnly = $false
            try {
                if ($script:monitorProcess -and -not $script:monitorProcess.HasExited) {
                    try {
                        $script:monitorProcess.Kill()
                        Start-Sleep -Milliseconds 500
                    } catch {}
                }
                if ($script:monitorProcess) {
                    $script:monitorProcess.Dispose()
                    $script:monitorProcess = $null
                }
            } catch {
                if ($script:monitorProcess) {
                    try {
                        $script:monitorProcess.Dispose()
                    } catch {}
                    $script:monitorProcess = $null
                }
            }
            return
        }
        
        # 프로세스가 종료되었는지 확인 (null 체크 추가)
        if ($script:monitorProcess -and $script:monitorProcess.HasExited) {
            # 이미 처리 완료되었으면 즉시 리턴 (중복 처리 방지)
            if ($script:monitorCompleted) {
                return
            }
            
            # 즉시 완료 플래그 설정하고 타이머 정지 (중복 방지)
            $script:monitorCompleted = $true
            if ($script:monitorTimer) {
                try {
                    $script:monitorTimer.Stop()
                    $script:monitorTimer.Dispose()
                } catch {}
                $script:monitorTimer = $null
            }
            
            # 마지막 출력 읽기
            if ($script:monitorOutputFile -and (Test-Path $script:monitorOutputFile)) {
                try {
                    $content = Get-Content $script:monitorOutputFile -Raw -Encoding UTF8
                    if ($content) {
                        $lines = $content -split "`r?`n"
                        foreach ($line in $lines) {
                            if ([string]::IsNullOrWhiteSpace($line)) {
                                continue
                            }
                            
                            $color = [System.Drawing.Color]::White
                            if ($line -match '✓|완료|성공') {
                                $color = [System.Drawing.Color]::Green
                            } elseif ($line -match '⚠|경고') {
                                $color = [System.Drawing.Color]::Yellow
                            } elseif ($line -match '오류|에러|Error|실패') {
                                $color = [System.Drawing.Color]::Red
                            } elseif ($line -match '===|작업|파일|경로') {
                                $color = [System.Drawing.Color]::Cyan
                            }
                            
                            Write-Log $line $color
                        }
                    }
                } catch {
                    Write-Log "출력 파일 읽기 오류: $_" ([System.Drawing.Color]::Red)
                }
            }
            
            # 오류 파일 확인
            if ($script:monitorErrorFile -and (Test-Path $script:monitorErrorFile)) {
                try {
                    $errorLines = Get-Content $script:monitorErrorFile -Encoding UTF8
                    if ($errorLines) {
                        # 마지막 줄이 숫자(ExitCode)인 경우 제외하고 표시
                        $errorMessages = $errorLines | Where-Object { $_ -notmatch '^\d+$' -and -not [string]::IsNullOrWhiteSpace($_) }
                        if ($errorMessages) {
                            foreach ($errorMsg in $errorMessages) {
                                if ($errorMsg.Trim() -ne '') {
                                    Write-Log $errorMsg.Trim() ([System.Drawing.Color]::Red)
                                }
                            }
                        }
                    }
                } catch {}
            }
            
            # 임시 파일 정리
            try {
                if ($script:monitorOutputFile -and (Test-Path $script:monitorOutputFile)) { 
                    Remove-Item $script:monitorOutputFile -Force -ErrorAction SilentlyContinue
                }
                if ($script:monitorErrorFile -and (Test-Path $script:monitorErrorFile)) { 
                    Remove-Item $script:monitorErrorFile -Force -ErrorAction SilentlyContinue
                }
                if ($script:monitorScriptFile -and (Test-Path $script:monitorScriptFile)) { 
                    Remove-Item $script:monitorScriptFile -Force -ErrorAction SilentlyContinue
                }
                if ($script:monitorPathInfoFile -and (Test-Path $script:monitorPathInfoFile)) { 
                    Remove-Item $script:monitorPathInfoFile -Force -ErrorAction SilentlyContinue
                }
            } catch {}
            
            # 상태 업데이트 (ExitCode 확인)
            $exitCode = 0
            if ($script:monitorProcess) {
                try {
                    $exitCode = $script:monitorProcess.ExitCode
                } catch {
                    $exitCode = 1
                }
            }
            $hasError = $false
            
            # 오류 파일에서 ExitCode 확인
            if ($script:monitorErrorFile -and (Test-Path $script:monitorErrorFile)) {
                try {
                    $errorLines = Get-Content $script:monitorErrorFile -Encoding UTF8
                    if ($errorLines -and $errorLines.Count -gt 0) {
                        $lastLine = $errorLines[-1]
                        if ($lastLine -match '^\d+$') {
                            $exitCode = [int]$lastLine
                        }
                        if ($errorLines -match '오류|예외') {
                            $hasError = $true
                        }
                    }
                } catch {}
            }
            
            if ($exitCode -eq 0 -and -not $hasError) {
                $script:monitorStatusLabel.Text = "처리 완료!"
                $script:monitorStatusLabel.ForeColor = [System.Drawing.Color]::Green
                Write-Log "작업이 완료되었습니다." ([System.Drawing.Color]::Green)
            } else {
                $script:monitorStatusLabel.Text = "처리 완료 (일부 오류 발생 가능)"
                $script:monitorStatusLabel.ForeColor = [System.Drawing.Color]::Orange
                if ($exitCode -ne 0) {
                    Write-Log "ExitCode: $exitCode" ([System.Drawing.Color]::Yellow)
                }
            }
            
            # 버튼 활성화
            $script:monitorProcessButton.Enabled = $true
            $script:monitorBrowseButton.Enabled = $true
            $script:monitorFileTextBox.ReadOnly = $false
            
            # 프로세스 정리
            try {
                if ($script:monitorProcess -and -not $script:monitorProcess.HasExited) {
                    try {
                        $script:monitorProcess.Kill()
                        Start-Sleep -Milliseconds 100
                    } catch {}
                }
                if ($script:monitorProcess) {
                    $script:monitorProcess.Dispose()
                    $script:monitorProcess = $null
                }
            } catch {
                if ($script:monitorProcess) {
                    try {
                        $script:monitorProcess.Dispose()
                    } catch {}
                    $script:monitorProcess = $null
                }
            }
            
            # 모든 모니터링 변수 정리 (다시 실행 방지)
            $script:monitorOutputFile = $null
            $script:monitorErrorFile = $null
            $script:monitorScriptFile = $null
            $script:monitorPathInfoFile = $null
            $script:lastPosition = 0
            
            # 타이머 콜백 종료 (더 이상 실행되지 않음)
            return
        } 
        
        # 프로세스가 실행 중인 경우 실시간 출력 읽기
        if (-not $script:monitorCompleted -and $script:monitorProcess -and -not $script:monitorProcess.HasExited -and $script:monitorOutputFile -and (Test-Path $script:monitorOutputFile)) {
            try {
                $stream = New-Object System.IO.FileStream($script:monitorOutputFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
                $stream.Position = $script:lastPosition
                $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)
                
                $newLinesRead = 0
                while ($null -ne ($line = $reader.ReadLine())) {
                    if ([string]::IsNullOrWhiteSpace($line)) {
                        continue
                    }
                    
                    $newLinesRead++
                    $color = [System.Drawing.Color]::White
                    if ($line -match '✓|완료|성공') {
                        $color = [System.Drawing.Color]::Green
                    } elseif ($line -match '⚠|경고') {
                        $color = [System.Drawing.Color]::Yellow
                    } elseif ($line -match '오류|에러|Error|실패') {
                        $color = [System.Drawing.Color]::Red
                    } elseif ($line -match '===|작업|파일|경로') {
                        $color = [System.Drawing.Color]::Cyan
                    }
                    
                    Write-Log $line $color
                }
                
                $script:lastPosition = $stream.Position
                $reader.Close()
                $stream.Close()
            } catch {
                # 파일이 아직 완전히 쓰여지지 않았을 수 있음
            }
        }
    })
    
    $timer.Start()
})

# 닫기 버튼 이벤트
$closeButton.Add_Click({
    $form.Close()
})

# Enter 키로 처리 시작
$fileTextBox.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        $processButton.PerformClick()
    }
})

# 폼 표시
Write-Host "GUI 응용프로그램을 시작합니다..." -ForegroundColor Green
$null = [System.Windows.Forms.Application]::EnableVisualStyles()
$null = $form.ShowDialog()

