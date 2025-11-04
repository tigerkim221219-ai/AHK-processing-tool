# AHK 파일 자동 처리 PowerShell 스크립트
param(
    [Parameter(Mandatory=$false)]
    [string[]]$Files
)

$ErrorActionPreference = 'Stop'

# UTF-8 인코딩 설정
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$PSDefaultParameterValues['*:Encoding'] = 'utf8'

# 한글 문자열 변수 정의 (유니코드 바이트 배열 사용)
$logStartKor = [System.Text.Encoding]::UTF8.GetString([byte[]](0xec,0x9d,0xb4,0xeb,0xaf,0xb8,0xec,0xa7,0x80,0x20,0xea,0xb2,0x80,0xea,0xb3,0xa0,0x20,0xec,0x8b,0x9c,0xea,0xb1,0xb8,0x3a))
$logSuccessKor = [System.Text.Encoding]::UTF8.GetString([byte[]](0xec,0x9d,0xb4,0xeb,0xaf,0xb8,0xec,0xa7,0x80,0x20,0xea,0xb2,0x80,0xea,0xb3,0xa0,0x20,0xec,0x84,0xb1,0xea,0xb3,0xb5,0x3a))
$foundKor = [System.Text.Encoding]::UTF8.GetString([byte[]](0x20,0xeb,0xb0,0x9c,0xed,0x97,0xac))

# 드래그 앤 드롭 지원: 인자가 없으면 입력 요청
if ($null -eq $Files) {
    $Files = @()
}
if ($Files.Count -eq 0) {
    if ($args.Count -gt 0) {
        $Files = $args
    } else {
        Write-Host '[오류] AHK 파일을 이 PowerShell 스크립트에 드래그 앤 드롭하세요.' -ForegroundColor Red
        Write-Host ''
        Read-Host '아무 키나 누르면 종료됩니다'
        exit 1
    }
}

foreach ($AhkFile in $Files) {
    if (-not (Test-Path $AhkFile)) {
        Write-Host "[오류] 파일을 찾을 수 없습니다: $AhkFile" -ForegroundColor Red
        Write-Host ''
        continue
    }
    
    $AhkFile = (Resolve-Path $AhkFile).Path
    $AhkDir = Split-Path $AhkFile -Parent
    $AhkFileName = Split-Path $AhkFile -Leaf
    $AhkFileFullPath = $AhkFile
    
    if ((Get-Item $AhkFile).Extension -ne '.ahk') {
        Write-Host "[오류] AHK 파일이 아닙니다: $AhkFileName" -ForegroundColor Red
        Write-Host "파일 위치: $AhkFileFullPath" -ForegroundColor Yellow
        Write-Host ''
        continue
    }
    
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host 'AHK 파일 자동 처리 시작' -ForegroundColor Cyan
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host "📄 파일명: $AhkFileName" -ForegroundColor White
    Write-Host "📁 위치: $AhkDir" -ForegroundColor Gray
    Write-Host "📂 전체 경로: $AhkFileFullPath" -ForegroundColor Gray
    Write-Host ''
    
    $screenshotsFolder = 'C:\Users\lhs32\Pictures\Screenshots'
    $backupFile = $AhkFile + '.bak'
    
    Write-Host '[1/16] 원본 파일 백업 중...' -ForegroundColor Cyan
    Copy-Item $AhkFile $backupFile -Force
    Write-Host "  ✓ 백업 완료: $(Split-Path $backupFile -Leaf)" -ForegroundColor Green
    
    Write-Host '[2/16] AHK 파일 읽기 중...' -ForegroundColor Cyan
    $content = Get-Content $AhkFile -Raw -Encoding UTF8
    $lines = $content -split "`r?`n"
    
    Write-Host '[3/16] ImageSearch 이미지 파일명 추출 중...' -ForegroundColor Cyan
    # ImageSearch 패턴: ImageSearch, 변수들, *숫자 이미지경로
    $imagePattern = 'ImageSearch\s*,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*\*?\d+\s+(.+?\.(?:png|jpg|jpeg|bmp|gif))'
    $imageMatches = [regex]::Matches($content, $imagePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $imageFiles = @()
    foreach ($match in $imageMatches) {
        $imgPath = $match.Groups[1].Value.Trim()
        $imgName = Split-Path $imgPath -Leaf
        if ($imgName) {
            $imageFiles += @{Path=$imgPath; Name=$imgName; Match=$match}
        }
    }
    Write-Host "  ✓ $($imageFiles.Count)개의 이미지 파일명 추출됨" -ForegroundColor Green
    
    Write-Host '[4/16] Screenshots 폴더에서 이미지 파일 이동 중...' -ForegroundColor Cyan
    $movedCount = 0
    foreach ($img in $imageFiles) {
        $srcPath = Join-Path $screenshotsFolder $img.Name
        $dstPath = Join-Path $AhkDir $img.Name
        if (Test-Path $srcPath) {
            if (-not (Test-Path $dstPath)) {
                Move-Item $srcPath $dstPath -Force
                Write-Host "  ✓ 이동: $($img.Name)" -ForegroundColor Green
                $movedCount++
            } else {
                Write-Host "  - 이미 존재: $($img.Name)" -ForegroundColor Yellow
            }
        }
    }
    Write-Host "  ✓ $movedCount 개의 파일 이동 완료" -ForegroundColor Green
    
    Write-Host '[5/16] ImageSearch 패턴 표준화 중 (Python 삽입 형식)...' -ForegroundColor Cyan
    $standardizedCount = 0
    $tooltipStandardizedCount = 0
    $coordinateAdjustedCount = 0
    $standardizationUpdates = @()
    
    # Python 삽입 형식으로 표준화
    # 표준 형식: ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2, *숫자 경로
    # 주석: ; ImageSearch 영역: SearchX1, SearchY1, SearchX2, SearchY2 (오른쪽 절반)
    
    # ImageSearch 패턴 매칭 (변수명, 영역 좌표 포함) - 주석, LogActivity 포함
    $imagesearchBlockPattern = '(?s)(?<comment>;.*?ImageSearch.*?영역[^\r\n]*\r?\n)?\s*(?<log>LogActivity\([^\r\n]*\)\r?\n)?\s*ImageSearch\s*,\s*(?<var1>[^,\s]+)\s*,\s*(?<var2>[^,\s]+)\s*,\s*(?<x1>[^,\s]+)\s*,\s*(?<y1>[^,\s]+)\s*,\s*(?<x2>[^,\s]+)\s*,\s*(?<y2>[^,\s]+)\s*,\s*(?<variation>\*?\d+)\s+(?<path>[^\r\n]+\.(?:png|jpg|jpeg|bmp|gif))'
    
    $imagesearchMatches = [regex]::Matches($content, $imagesearchBlockPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    # 역순으로 처리
    for ($i = $imagesearchMatches.Count - 1; $i -ge 0; $i--) {
        $match = $imagesearchMatches[$i]
        $existingComment = $match.Groups['comment'].Value
        $existingLog = $match.Groups['log'].Value
        $var1 = $match.Groups['var1'].Value
        $var2 = $match.Groups['var2'].Value
        $x1 = $match.Groups['x1'].Value
        $y1 = $match.Groups['y1'].Value
        $x2 = $match.Groups['x2'].Value
        $y2 = $match.Groups['y2'].Value
        $variation = $match.Groups['variation'].Value
        $path = $match.Groups['path'].Value.Trim()
        $imgName = Split-Path $path -Leaf
        
        $needsStandardization = $false
        $standardizedVars = @{}
        
        # 변수명 표준화 확인 (vX, vY)
        if ($var1 -ne 'vX') {
            $needsStandardization = $true
            $standardizedVars['var1'] = 'vX'
        } else {
            $standardizedVars['var1'] = 'vX'
        }
        
        if ($var2 -ne 'vY') {
            $needsStandardization = $true
            $standardizedVars['var2'] = 'vY'
        } else {
            $standardizedVars['var2'] = 'vY'
        }
        
        # 영역 변수 표준화 확인 (SearchX1, SearchY1, SearchX2, SearchY2)
        $standardizedArea = @{}
        if ($x1 -ne 'SearchX1') {
            if ($x1 -eq '0' -or $x1 -match '^0\s*$') {
                $needsStandardization = $true
                $standardizedArea['x1'] = 'SearchX1'
            } else {
                $standardizedArea['x1'] = $x1
            }
        } else {
            $standardizedArea['x1'] = 'SearchX1'
        }
        
        if ($y1 -ne 'SearchY1') {
            if ($y1 -eq '0' -or $y1 -match '^0\s*$') {
                $needsStandardization = $true
                $standardizedArea['y1'] = 'SearchY1'
            } else {
                $standardizedArea['y1'] = $y1
            }
        } else {
            $standardizedArea['y1'] = 'SearchY1'
        }
        
        if ($x2 -ne 'SearchX2') {
            if ($x2 -eq 'A_ScreenWidth' -or $x2 -match '^A_ScreenWidth\s*$') {
                $needsStandardization = $true
                $standardizedArea['x2'] = 'SearchX2'
            } else {
                $standardizedArea['x2'] = $x2
            }
        } else {
            $standardizedArea['x2'] = 'SearchX2'
        }
        
        if ($y2 -ne 'SearchY2') {
            if ($y2 -eq 'A_ScreenHeight' -or $y2 -match '^A_ScreenHeight\s*$') {
                $needsStandardization = $true
                $standardizedArea['y2'] = 'SearchY2'
            } else {
                $standardizedArea['y2'] = $y2
            }
        } else {
            $standardizedArea['y2'] = 'SearchY2'
        }
        
        # 주석 확인 및 추가 필요 여부
        $needsComment = -not $existingComment -or $existingComment -notmatch 'ImageSearch.*영역.*SearchX1.*SearchY1.*SearchX2.*SearchY2'
        
        # LogActivity 확인 및 추가 필요 여부
        $needsLog = -not $existingLog -or $existingLog -notmatch [regex]::Escape($imgName)
        
        # 표준화가 필요한 경우 (변수명, 영역, 주석, LogActivity)
        if ($needsStandardization -or $needsComment -or $needsLog) {
            # 경로를 실제 AHK 파일 디렉토리 경로로 변환
            $normalizedPath = $path -replace '/', '\'
            $actualPath = $path
            if ($normalizedPath -match '^%A_ScriptDir%[\\]') {
                # %A_ScriptDir% 형식이면 실제 경로로 변환
                $actualPath = Join-Path $AhkDir $imgName
            } elseif (-not $normalizedPath.StartsWith($AhkDir)) {
                # 다른 경로면 실제 경로로 변환
                $actualPath = Join-Path $AhkDir $imgName
            }
            
            # 새로운 표준 형식 구성
            $newComment = "; ImageSearch 영역: SearchX1, SearchY1, SearchX2, SearchY2 (오른쪽 절반)`r`n"
            $newLogLine = "LogActivity(`"$imgName`")`r`n"
            $newImageSearchLine = "ImageSearch, $($standardizedVars['var1']), $($standardizedVars['var2']), $($standardizedArea['x1']), $($standardizedArea['y1']), $($standardizedArea['x2']), $($standardizedArea['y2']), $variation $actualPath"
            
            # 전체 ImageSearch 블록 교체 (경로는 그대로 유지, 나중에 별도로 수정)
            $oldFullMatch = $match.Value
            $newFullMatch = $newComment + $newLogLine + $newImageSearchLine
            
            # 교체 전 로그
            $changes = @()
            if ($needsStandardization) {
                $changes += "$var1,$var2 → vX,vY, 영역: $x1,$y1,$x2,$y2 → $($standardizedArea['x1']),$($standardizedArea['y1']),$($standardizedArea['x2']),$($standardizedArea['y2'])"
            }
            if ($needsComment) {
                $changes += "주석 추가"
            }
            if ($needsLog) {
                $changes += "LogActivity 추가/수정"
            }
            Write-Host "    → ImageSearch 표준화: $($changes -join ', ')" -ForegroundColor Yellow
            
            # 교체 실행
            $content = $content.Substring(0, $match.Index) + $newFullMatch + $content.Substring($match.Index + $match.Length)
            
            $standardizedCount++
            $standardizationUpdates += @{
                Old = $oldFullMatch
                New = $newFullMatch
            }
        }
    }
    
    Write-Host "  ✓ $standardizedCount 개의 ImageSearch 표준화 완료" -ForegroundColor Green
    
    Write-Host '[5-1/16] 이미지 경로 업데이트 중...' -ForegroundColor Cyan
    Write-Host "  📁 AHK 파일 위치: $AhkDir" -ForegroundColor Cyan
    $updatedCount = 0
    $pathUpdates = @()
    
    # 표준화 후 경로만 수정 (표준 형식의 ImageSearch만 대상)
    # 표준 형식: ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2, *숫자 경로
    # 모든 ImageSearch 찾기 (표준 형식 여부와 관계없이)
    $allImageSearchPattern = 'ImageSearch\s*,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*\*?\d+\s+([^\r\n]+?\.(?:png|jpg|jpeg|bmp|gif))'
    
    # 모든 매칭을 먼저 수집하고 역순으로 처리
    $matchesToProcess = @()
    $allMatches = [regex]::Matches($content, $allImageSearchPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    foreach ($match in $allMatches) {
        $oldPath = $match.Groups[1].Value.Trim()
        $imgName = Split-Path $oldPath -Leaf
        $normalizedOldPath = $oldPath -replace '/', '\'
        $newPath = Join-Path $AhkDir $imgName
        
        # 수정 필요 여부 확인
        $shouldUpdate = $false
        
        if ($normalizedOldPath -eq $newPath) {
            continue  # 이미 올바른 경로
        }
        
        if ($normalizedOldPath -match '^%A_ScriptDir%[\\]' -and ($normalizedOldPath -eq "%A_ScriptDir%\$imgName")) {
            $shouldUpdate = $true
        }
        elseif ($normalizedOldPath -match '^[A-Z]:\\' -and -not $normalizedOldPath.StartsWith($AhkDir)) {
            $shouldUpdate = $true
        }
        elseif (-not $normalizedOldPath.StartsWith($AhkDir) -and -not $normalizedOldPath.StartsWith('%A_ScriptDir%') -and -not ($normalizedOldPath -match '^[A-Z]:\\')) {
            $shouldUpdate = $true
        }
        
        if ($shouldUpdate) {
            $matchesToProcess += @{
                Match = $match
                OldPath = $oldPath
                NewPath = $newPath
                ImgName = $imgName
                PathIndex = $match.Groups[1].Index
                PathLength = $match.Groups[1].Length
            }
        }
    }
    
    # 역순으로 처리하여 인덱스 변경 문제 방지
    for ($i = $matchesToProcess.Count - 1; $i -ge 0; $i--) {
        $item = $matchesToProcess[$i]
        $oldPath = $item.OldPath
        $newPath = $item.NewPath
        $pathIndex = $item.PathIndex
        $pathLength = $item.PathLength
        
        Write-Host "    → 경로 업데이트: $oldPath → $newPath" -ForegroundColor Green
        
        # 직접 인덱스 기반 교체
        $beforePath = $content.Substring(0, $pathIndex)
        $afterPath = $content.Substring($pathIndex + $pathLength)
        $content = $beforePath + $newPath + $afterPath
        
        # 교체 확인
        $checkContent = $content.Substring([Math]::Max(0, $pathIndex - 50), [Math]::Min(200, $newPath.Length + 100))
        if ($checkContent -match [regex]::Escape($newPath)) {
            $updatedCount++
            $pathUpdates += @{
                Old = $oldPath
                New = $newPath
        }
            Write-Host "    ✓ 교체 완료" -ForegroundColor Green
        } else {
            Write-Host "    ⚠ 경고: 교체 실패" -ForegroundColor Red
    }
    }
    
    Write-Host "  ✓ $updatedCount 개의 경로 업데이트 완료" -ForegroundColor Green
    
    Write-Host '[5-1-1/16] C:로 시작하는 모든 절대 경로 수정 중...' -ForegroundColor Cyan
    $absolutePathUpdatedCount = 0
    $absolutePathUpdates = @()
    
    # C:로 시작하는 모든 절대 경로 찾기 (ImageSearch 경로는 이미 처리됨, ScreenshotsFolder 제외)
    # 패턴: C:\로 시작하는 경로 (변수 할당, 파일 경로 등)
    # 제외: ScreenshotsFolder, ImageSearch 이미 처리된 경로
    
    # 다양한 패턴: 변수 할당, 파일 경로, Run 명령 등
    $absolutePathPatterns = @(
        # 변수 할당: Path := "C:\..."
        '(?<prefix>[A-Za-z_][A-Za-z0-9_]*\s*:=\s*["'']?)(C:\\[^"'']+)',
        # 파일 경로 문자열: "C:\..." 또는 'C:\...'
        '(["''])(C:\\[^"'']+)\1',
        # Run 명령: Run, ..., "C:\..."
        '(Run\s*,\s*[^,]*,\s*[^,]*,\s*)(C:\\[^"'']+)',
        # 일반 경로 (따옴표 없이): C:\... (공백이나 줄바꿈 전까지)
        '(?<![\w\\])(C:\\[^\s\r\n"'';,]+)'
    )
    
    $processedPaths = @{}  # 이미 처리된 경로 추적
    
    foreach ($pattern in $absolutePathPatterns) {
        $pathMatches = [regex]::Matches($content, $pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        
        # 역순으로 처리
        for ($i = $pathMatches.Count - 1; $i -ge 0; $i--) {
            $match = $pathMatches[$i]
            $fullPath = $null
            
            # 그룹에서 경로 추출
            if ($match.Groups.Count -gt 1) {
                # 마지막 그룹이 경로일 가능성이 높음
                for ($g = $match.Groups.Count - 1; $g -ge 1; $g--) {
                    $groupValue = $match.Groups[$g].Value
                    if ($groupValue -match '^C:\\') {
                        $fullPath = $groupValue.Trim()
                        break
                    }
                }
            }
            
            if (-not $fullPath) {
                continue
            }
            
            # ScreenshotsFolder 관련 경로 제외
            if ($fullPath -match 'Screenshots') {
                continue
            }
            
            # 🔥 수정된 부분: AHK 파일 디렉토리 경로인지 더 정확하게 확인
            $normalizedFullPath = $fullPath -replace '/', '\'
            $isInAhkDir = $normalizedFullPath.StartsWith($AhkDir)
            
            # 이미 AHK 파일 디렉토리 경로인 경우 건너뛰기
            if ($isInAhkDir) {
                Write-Host "    → 건너뛰기 (이미 AHK 디렉토리 내): $fullPath" -ForegroundColor Gray
                continue
            }
            
            # 이미 처리된 경로인지 확인
            $pathKey = $fullPath.ToLower()
            if ($processedPaths.ContainsKey($pathKey)) {
                continue
            }
            
            # 파일명 추출
            $imgName = Split-Path $fullPath -Leaf
            if (-not $imgName -or $imgName -eq $fullPath) {
                # 디렉토리 경로인 경우 건너뛰기 (파일 경로만 처리)
                continue
            }
            
            # 이미지 파일 확장자 확인
            if ($imgName -match '\.(png|jpg|jpeg|bmp|gif)$') {
                # 이미지 파일인 경우 AHK 파일의 실제 디렉토리 경로 사용
                $newPath = Join-Path $AhkDir $imgName
                
                # 경로 교체
                $oldFullMatch = $match.Value
                $newFullMatch = $oldFullMatch -replace [regex]::Escape($fullPath), $newPath
                
                # 내용 교체
                $content = $content.Substring(0, $match.Index) + $newFullMatch + $content.Substring($match.Index + $match.Length)
                
                $absolutePathUpdatedCount++
                $processedPaths[$pathKey] = $true
                $absolutePathUpdates += @{
                    Old = $fullPath
                    New = $newPath
                    Line = ($content.Substring(0, $match.Index) -split "`r?`n").Count
                }
                
                Write-Host "    → 절대 경로 수정: $fullPath → $newPath" -ForegroundColor Yellow
            }
        }
    }
    
    Write-Host "  ✓ $absolutePathUpdatedCount 개의 절대 경로 수정 완료" -ForegroundColor Green
    
    Write-Host '[5-2/16] ImageSearch 성공 블록 표준화 중 (ToolTip, 좌표 보정)...' -ForegroundColor Cyan
    
    # ImageSearch 성공 블록 표준화
    # 표준 형식:
    # if ErrorLevel = 0
    # {
    #     ToolTip, 이미지 찾음 : 파일명, %A_ScreenWidth% - 200, 10
    #     Sleep, 500
    #     vX := vX + 10
    #     vY := vY + 10
    #     MouseClick, Left, %vX%, %vY%
    #     sleep, 1000
    #     ToolTip
    #     return
    # }
    
    # if ErrorLevel = 0 블록 패턴 찾기 ({{ 또는 { 모두 처리)
    $errorLevelBlockPattern = '(?s)if\s+ErrorLevel\s*=\s*0\s*\{+\s*[^}]*ToolTip[^}]*\}+'
    $errorLevelMatches = [regex]::Matches($content, $errorLevelBlockPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    # 역순으로 처리
    for ($i = $errorLevelMatches.Count - 1; $i -ge 0; $i--) {
        $match = $errorLevelMatches[$i]
        $blockContent = $match.Value
        
        # 해당 ImageSearch 줄 찾기 (이전 줄들 확인)
        $startPos = $match.Index
        $beforeBlock = $content.Substring([Math]::Max(0, $startPos - 200), [Math]::Min(200, $startPos))
        
        # ImageSearch 줄에서 파일명 추출
        if ($beforeBlock -match 'ImageSearch[^\r\n]*?([^\s\\/]+\.(?:png|jpg|jpeg|bmp|gif))') {
            $imgNameInBlock = $matches[1]
            
            # ToolTip 형식 확인 및 표준화
            $standardToolTip = "ToolTip, 이미지 찾음 : $imgNameInBlock, %A_ScreenWidth% - 200, 10"
            $needsToolTipUpdate = $false
            
            if ($blockContent -notmatch 'ToolTip,\s*이미지 찾음\s*:\s*' + [regex]::Escape($imgNameInBlock)) {
                $needsToolTipUpdate = $true
            }
            
            # 좌표 보정 코드 확인
            $needsCoordinateAdjustment = $false
            if ($blockContent -notmatch 'vX\s*:=\s*vX\s*\+\s*10' -or $blockContent -notmatch 'vY\s*:=\s*vY\s*\+\s*10') {
                $needsCoordinateAdjustment = $true
            }
            
            if ($needsToolTipUpdate -or $needsCoordinateAdjustment) {
                # 원본 블록에서 중괄호 패턴 확인 ({{ 또는 {)
                $originalBlock = $match.Value
                $openingBraces = ""
                $closingBraces = ""
                
                if ($originalBlock -match 'if\s+ErrorLevel\s*=\s*0\s*(\{+)') {
                    $openingBraces = $matches[1]
                }
                if ($originalBlock -match '(\}+)\s*$') {
                    $closingBraces = $matches[1]
                }
                
                # 원본과 동일한 중괄호 개수 유지 (기본값은 { 와 } 하나씩)
                if (-not $openingBraces) { $openingBraces = "{" }
                if (-not $closingBraces) { $closingBraces = "}" }
                
                # 표준 블록 생성 (원본 중괄호 패턴 유지)
                $standardBlock = "if ErrorLevel = 0`r`n$openingBraces`r`n    $standardToolTip`r`n    Sleep, 500`r`n    vX := vX + 10`r`n    vY := vY + 10`r`n    MouseClick, Left, %vX%, %vY%`r`n    sleep, 1000`r`n    ToolTip`r`n    return`r`n$closingBraces"
                
                # 기존 블록 교체
                $content = $content.Substring(0, $match.Index) + $standardBlock + $content.Substring($match.Index + $match.Length)
                
                if ($needsToolTipUpdate) {
                    $tooltipStandardizedCount++
                    Write-Host "    → ToolTip 표준화: $imgNameInBlock" -ForegroundColor Yellow
                }
                if ($needsCoordinateAdjustment) {
                    $coordinateAdjustedCount++
                    Write-Host "    → 좌표 보정 코드 추가: $imgNameInBlock" -ForegroundColor Yellow
                }
            }
        }
    }
    
    Write-Host "  ✓ $tooltipStandardizedCount 개의 ToolTip 표준화 완료" -ForegroundColor Green
    Write-Host "  ✓ $coordinateAdjustedCount 개의 좌표 보정 코드 추가 완료" -ForegroundColor Green
    
    # 검증: 표준화된 ImageSearch 패턴 확인
    Write-Host '[5-3/16] 표준화 검증 중...' -ForegroundColor Cyan
    $verificationPassed = $true
    $verificationErrors = @()
    
    # 표준 형식 검증: ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2
    $standardPattern = 'ImageSearch\s*,\s*vX\s*,\s*vY\s*,\s*SearchX1\s*,\s*SearchY1\s*,\s*SearchX2\s*,\s*SearchY2'
    $standardMatches = [regex]::Matches($content, $standardPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $nonStandardPattern = 'ImageSearch\s*,\s*(?!vX\s*,\s*vY\s*,\s*SearchX1\s*,\s*SearchY1\s*,\s*SearchX2\s*,\s*SearchY2)'
    $nonStandardMatches = [regex]::Matches($content, $nonStandardPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    if ($nonStandardMatches.Count -gt 0) {
        Write-Host "  ⚠ 경고: $($nonStandardMatches.Count) 개의 비표준 ImageSearch 패턴 발견" -ForegroundColor Yellow
        $verificationPassed = $false
        foreach ($nonStdMatch in $nonStandardMatches) {
            $lineStart = $content.Substring(0, $nonStdMatch.Index)
            $lineNum = ($lineStart -split "`r?`n").Count
            $verificationErrors += "줄 $lineNum : 비표준 ImageSearch 패턴"
        }
    } else {
        Write-Host "  ✓ 모든 ImageSearch가 표준 형식입니다 ($($standardMatches.Count) 개)" -ForegroundColor Green
    }
    
    # 경로 형식 검증: %A_ScriptDir%\파일명.png
    $pathPattern = '%A_ScriptDir%\\[^\s]+\.(?:png|jpg|jpeg|bmp|gif)'
    $standardPathMatches = [regex]::Matches($content, $pathPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $absolutePathPattern = '[A-Z]:\\[^%]+\.(?:png|jpg|jpeg|bmp|gif)'
    $absolutePathMatches = [regex]::Matches($content, $absolutePathPattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    if ($absolutePathMatches.Count -gt 0) {
        Write-Host "  ⚠ 경고: $($absolutePathMatches.Count) 개의 절대 경로가 남아있습니다" -ForegroundColor Yellow
        $verificationPassed = $false
        foreach ($absPathMatch in $absolutePathMatches) {
            $lineStart = $content.Substring(0, $absPathMatch.Index)
            $lineNum = ($lineStart -split "`r?`n").Count
            $verificationErrors += "줄 $lineNum : 절대 경로 사용 - $($absPathMatch.Value)"
        }
    } else {
        Write-Host "  ✓ 모든 경로가 표준 형식입니다 ($($standardPathMatches.Count) 개)" -ForegroundColor Green
    }
    
    if ($verificationPassed) {
        Write-Host "  ✓ 검증 통과" -ForegroundColor Green
    } else {
        Write-Host "  ⚠ 검증 실패 항목:" -ForegroundColor Red
        foreach ($errMsg in $verificationErrors) {
            Write-Host "    - $errMsg" -ForegroundColor Red
        }
    }
    
    Write-Host '[6/16] LogActivity 추가 및 수정 중...' -ForegroundColor Cyan
    # 경로 수정 후 content가 변경되었으므로 lines를 다시 분할
    $lines = $content -split "`r?`n"
    $logAddedCount = 0
    $logFixedCount = 0
    $logRemovedCount = 0
    $newLines = @()
    $processedLines = @{}  # 처리된 줄 인덱스 추적
    $allChanges = @{}  # 모든 변경 사항 추적 (카테고리별)
    for ($i = 0; $i -lt $lines.Count; $i++) {
        # 이미 처리된 줄은 건너뛰기
        if ($processedLines.ContainsKey($i)) {
            continue
        }
        $line = $lines[$i]
        # ImageSearch 줄 찾기 (7개의 콤마 뒤에 이미지 경로)
        if ($line -match 'ImageSearch\s*,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*\*?\d+\s+(.+?\.(?:png|jpg|jpeg|bmp|gif))') {
            $imgName = Split-Path $matches[1] -Leaf
            $imgName = $imgName.Trim()
            
            # ImageSearch 전의 연속된 LogActivity 줄들 찾기
            $logActivityLines = @()
            $logActivityIndices = @()  # LogActivity 줄의 인덱스 저장
            $logStartIndex = $i - 1
            
            # 뒤에서 앞으로 가면서 연속된 LogActivity 찾기
            while ($logStartIndex -ge 0) {
                $checkLine = $lines[$logStartIndex].Trim()
                # LogActivity 줄인지 확인 (시작 로그 패턴 또는 일반 LogActivity 패턴)
                if ($checkLine -match 'LogActivity\(') {
                    $logActivityIndices = @($logStartIndex) + $logActivityIndices
                    $logActivityLines = @($checkLine) + $logActivityLines
                    $logStartIndex--
                } else {
                    # 빈 줄이나 주석은 건너뛰기
                    if ($checkLine -eq '' -or $checkLine -match '^\s*;') {
                        $logStartIndex--
                        continue
                    }
                    break
                }
            }
            
            # LogActivity가 여러 개 있으면 하나만 남기고 나머지 삭제
            if ($logActivityLines.Count -gt 1) {
                $logRemovedCount += ($logActivityLines.Count - 1)
                Write-Host "    → ImageSearch 전 LogActivity $($logActivityLines.Count)개 중 1개만 유지 (나머지 $($logActivityLines.Count - 1)개 삭제)" -ForegroundColor Yellow
                
                # 첫 번째 LogActivity를 사용하되 파일명 수정
                $firstLogLine = $logActivityLines[0]
                if ($firstLogLine -match 'LogActivity\(".*?([^"]+\.(?:png|jpg|jpeg|bmp|gif))"\)') {
                    $logImgName = $matches[1].Trim()
                    if ($logImgName -ne $imgName) {
                        $correctLogLine = $firstLogLine -replace '([^"]+\.(?:png|jpg|jpeg|bmp|gif))', $imgName
                        $newLines += $correctLogLine
                        $logFixedCount++
                        Write-Host "      → 파일명 수정: $logImgName → $imgName" -ForegroundColor Yellow
                        
                        # 변경 사항 추적
                        if (-not $allChanges.ContainsKey('LogActivity파일명수정')) {
                            $allChanges['LogActivity파일명수정'] = @()
                        }
                        $allChanges['LogActivity파일명수정'] += @{
                            Before = $firstLogLine
                            After = $correctLogLine
                            Line = $logActivityIndices[0] + 1
                        }
                    } else {
                        $newLines += $firstLogLine
                    }
                } else {
                    # 파일명이 없는 경우 새로 생성
                    $correctLogLine = "LogActivity(`"" + $logStartKor + " " + $imgName + "`")"
                    $newLines += $correctLogLine
                    $logFixedCount++
                }
                # 처리한 모든 LogActivity 줄 인덱스를 추적 (건너뛰기 위해)
                foreach ($logIdx in $logActivityIndices) {
                    $processedLines[$logIdx] = $true
                }
            }
            elseif ($logActivityLines.Count -eq 1) {
                # LogActivity가 하나만 있으면 파일명만 확인 및 수정
                $firstLogLine = $logActivityLines[0]
                if ($firstLogLine -match 'LogActivity\(".*?([^"]+\.(?:png|jpg|jpeg|bmp|gif))"\)') {
                    $logImgName = $matches[1].Trim()
                    if ($logImgName -ne $imgName) {
                        $correctLogLine = $firstLogLine -replace '([^"]+\.(?:png|jpg|jpeg|bmp|gif))', $imgName
                        $newLines += $correctLogLine
                        $logFixedCount++
                        Write-Host "    → LogActivity 파일명 수정: $logImgName → $imgName" -ForegroundColor Yellow
                        
                        # 변경 사항 추적
                        if (-not $allChanges.ContainsKey('LogActivity파일명수정')) {
                            $allChanges['LogActivity파일명수정'] = @()
                        }
                        $allChanges['LogActivity파일명수정'] += @{
                            Before = $firstLogLine
                            After = $correctLogLine
                            Line = $logActivityIndices[0] + 1
                        }
                    } else {
                        $newLines += $firstLogLine
                    }
                } else {
                    $newLines += $firstLogLine
                }
                # 처리한 LogActivity 줄 인덱스를 추적
                if ($logActivityIndices.Count -gt 0) {
                    $processedLines[$logActivityIndices[0]] = $true
                }
            }
            else {
                # LogActivity가 없으면 추가
                $logStartText = "LogActivity(`"" + $logStartKor + " " + $imgName + "`")"
                $newLines += $logStartText
                $logAddedCount++
                
                # 추가된 내용 추적
                if (-not $allChanges.ContainsKey('LogActivity추가')) {
                    $allChanges['LogActivity추가'] = @()
                }
                $allChanges['LogActivity추가'] += @{
                    After = $logStartText
                    Line = $i
                    Context = "ImageSearch 전"
                }
            }
            
            # ImageSearch 줄 추가
            $newLines += $line
            $processedLines[$i] = $true  # ImageSearch 줄도 처리됨으로 표시
            
            $nextIdx = $i + 1
            if ($nextIdx -lt $lines.Count -and $lines[$nextIdx] -match 'if\s+ErrorLevel\s*=\s*0') {
                $newLines += $lines[$nextIdx]
                $processedLines[$nextIdx] = $true
                $i++
                
                $braceIdx = $i + 1
                if ($braceIdx -lt $lines.Count) {
                    $newLines += $lines[$braceIdx]
                    $processedLines[$braceIdx] = $true
                    $i++
                    
                    # ImageSearch 후의 모든 LogActivity 찾기 및 수정 (성공 로그 포함)
                    $foundSuccessLog = $false
                    $maxSearchLines = [Math]::Min($i + 20, $lines.Count)
                    $lastProcessedIdx = $i
                    $foundLogActivityCount = 0
                    
                    # 중간 줄들을 순차적으로 처리하면서 LogActivity 찾기
                    for ($j = $i + 1; $j -lt $maxSearchLines; $j++) {
                        $currentLine = $lines[$j]
                        
                        # ImageSearch나 다른 핵심 패턴이 나오면 중단
                        if ($currentLine -match 'ImageSearch|^[A-Za-z]+::|^return\s*$') {
                            # 마지막으로 처리한 줄까지의 나머지 줄들 추가
                            for ($k = $lastProcessedIdx + 1; $k -lt $j; $k++) {
                                if (-not $processedLines.ContainsKey($k)) {
                                    $newLines += $lines[$k]
                                    $processedLines[$k] = $true
                                }
                            }
                            $i = $j - 1
                            break
                        }
                        
                        # LogActivity 줄인지 확인
                        if ($currentLine -match 'LogActivity\(') {
                            $foundLogActivityCount++
                            # 이전 줄들 추가
                            for ($k = $lastProcessedIdx + 1; $k -lt $j; $k++) {
                                if (-not $processedLines.ContainsKey($k)) {
                                    $newLines += $lines[$k]
                                    $processedLines[$k] = $true
                                }
                            }
                            
                            # LogActivity에서 파일명 확인 및 수정
                            # 다양한 패턴 지원: "이미지 검고 성공: 파일명 발견", "파일명", "이미지 검고 시걸: 파일명" 등
                            $filePattern = '([^"]+\.(?:png|jpg|jpeg|bmp|gif))'
                            if ($currentLine -match "LogActivity\(""([^""]*)""\)") {
                                $logContent = $matches[1]
                                # 파일명 패턴 찾기
                                if ($logContent -match $filePattern) {
                                    $logImgName = $matches[1].Trim()
                                    if ($logImgName -ne $imgName) {
                                        # 실제 이미지 파일명으로 수정 (전체 내용에서 파일명만 교체)
                                        $correctLogContent = $logContent -replace [regex]::Escape($logImgName), $imgName
                                        $correctLogLine = $currentLine -replace [regex]::Escape($logContent), $correctLogContent
                                        $newLines += $correctLogLine
                                        $logFixedCount++
                                        if ($foundLogActivityCount -eq 1) {
                                            Write-Host "    → ImageSearch 후 LogActivity 파일명 수정: $logImgName → $imgName" -ForegroundColor Yellow
                                        }
                                        
                                        # 변경 사항 추적
                                        if (-not $allChanges.ContainsKey('LogActivity파일명수정')) {
                                            $allChanges['LogActivity파일명수정'] = @()
                                        }
                                        $allChanges['LogActivity파일명수정'] += @{
                                            Before = $currentLine
                                            After = $correctLogLine
                                            Line = $j + 1
                                        }
                                    } else {
                                        # 파일명이 올바르면 그대로 추가
                                        $newLines += $currentLine
                                    }
                                } else {
                                    # 파일명 패턴을 찾을 수 없으면 그대로 추가
                                    $newLines += $currentLine
                                }
                            } else {
                                # LogActivity 패턴이 맞지 않으면 그대로 추가
                                $newLines += $currentLine
                            }
                            
                            # 성공 로그 패턴인지 확인
                            if ($currentLine -match $logSuccessPattern) {
                                $foundSuccessLog = $true
                            }
                            
                            $processedLines[$j] = $true
                            $lastProcessedIdx = $j
                        }
                    }
                    
                    # 마지막으로 처리한 줄 이후의 나머지 줄들 추가
                    if ($lastProcessedIdx -lt $maxSearchLines - 1) {
                        $endIdx = [Math]::Min($lastProcessedIdx + 10, $lines.Count)
                        for ($j = $lastProcessedIdx + 1; $j -lt $endIdx; $j++) {
                            # ImageSearch나 다른 핵심 패턴이 나오면 중단
                            if ($lines[$j] -match 'ImageSearch|^[A-Za-z]+::|^return\s*$') {
                                break
                            }
                            if (-not $processedLines.ContainsKey($j)) {
                                $newLines += $lines[$j]
                                $processedLines[$j] = $true
                                $i = $j
                            }
                        }
                    } else {
                        $i = $maxSearchLines - 1
                    }
                    
                    # 성공 로그가 없으면 추가
                    if (-not $foundSuccessLog) {
                        # 성공 로그 추가
                        $logSuccessText = "    LogActivity(`"" + $logSuccessKor + " " + $imgName + $foundKor + "`")"
                        $newLines += $logSuccessText
                        $logAddedCount++
                        
                        # 추가된 내용 추적
                        if (-not $allChanges.ContainsKey('LogActivity추가')) {
                            $allChanges['LogActivity추가'] = @()
                        }
                        $allChanges['LogActivity추가'] += @{
                            After = $logSuccessText
                            Line = $i + 1
                            Context = "ImageSearch 후 (성공 로그)"
                        }
                    }
                }
            }
        } else {
            # ImageSearch가 아닌 일반 줄 처리
            # LogActivity 줄이고 다음에 ImageSearch가 있으면 건너뛰기
            if ($line -match 'LogActivity\(') {
                # 앞으로 가면서 ImageSearch가 있는지 확인
                $foundImageSearch = $false
                $checkIdx = $i + 1
                $maxCheck = [Math]::Min($i + 10, $lines.Count)
                while ($checkIdx -lt $maxCheck) {
                    $checkLine = $lines[$checkIdx]
                    if ($checkLine -match 'ImageSearch\s*,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*[^,]+,\s*\*?\d+\s+(.+?\.(?:png|jpg|jpeg|bmp|gif))') {
                        $foundImageSearch = $true
                        break
                    }
                    # LogActivity가 아닌 다른 줄이 나오면 중단
                    if ($checkLine -notmatch 'LogActivity\(' -and $checkLine.Trim() -ne '' -and $checkLine -notmatch '^\s*;') {
                        break
                    }
                    $checkIdx++
                }
                
                # ImageSearch가 있으면 건너뛰기 (ImageSearch 처리 시 함께 처리됨)
                if ($foundImageSearch) {
                    continue
                }
            }
            
            # 이미 처리된 줄은 건너뛰기
            if (-not $processedLines.ContainsKey($i)) {
            $newLines += $line
                $processedLines[$i] = $true
            }
        }
    }
    $content = $newLines -join "`r`n"
    Write-Host "  ✓ $logAddedCount 개의 LogActivity 추가 완료" -ForegroundColor Green
    Write-Host "  ✓ $logFixedCount 개의 LogActivity 파일명 수정 완료" -ForegroundColor Green
    Write-Host "  ✓ $logRemovedCount 개의 중복 LogActivity 삭제 완료" -ForegroundColor Green
    
    Write-Host '[15-1/16] 중괄호 불일치 수정 중...' -ForegroundColor Cyan
    $braceFixCount = 0
    
    # 중괄호 불일치 수정: { } 패턴을 {{ }} 패턴과 일치시키기
    # {{ 로 시작한 블록은 }} 로 닫아야 하고, { 로 시작한 블록은 } 로 닫아야 함
    
    # if ErrorLevel = 0 블록에서 중괄호 패턴 찾기
    $bracePattern = '(?s)(if\s+ErrorLevel\s*=\s*0\s*\{+)(.*?)(\}+)'
    $braceMatches = [regex]::Matches($content, $bracePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    # 역순으로 처리
    for ($i = $braceMatches.Count - 1; $i -ge 0; $i--) {
        $match = $braceMatches[$i]
        $openingPart = $match.Groups[1].Value
        $blockContent = $match.Groups[2].Value
        $closingPart = $match.Groups[3].Value
        
        # 열린 중괄호 개수와 닫힌 중괄호 개수 확인
        $openingBraces = '{'
        if ($openingPart -match '\{+') {
            $openingBraces = $matches[0]
        }
        
        $closingBraces = '}'
        if ($closingPart -match '\}+') {
            $closingBraces = $matches[0]
        }
        
        $openingCount = ($openingBraces.ToCharArray() | Where-Object { $_ -eq '{' }).Count
        $closingCount = ($closingBraces.ToCharArray() | Where-Object { $_ -eq '}' }).Count
        
        # 중괄호 개수가 맞지 않으면 수정
        if ($openingCount -ne $closingCount) {
            # 닫는 중괄호를 열리는 중괄호 개수에 맞춤
            $correctClosing = $openingBraces -replace '\{', '}'
            
            # 전체 블록 교체
            $newBlock = $openingPart + $blockContent + $correctClosing
            $content = $content.Substring(0, $match.Index) + $newBlock + $content.Substring($match.Index + $match.Length)
            
            $braceFixCount++
            Write-Host "    → 중괄호 수정: $openingBraces ... $closingBraces → $openingBraces ... $correctClosing" -ForegroundColor Yellow
        }
    }
    
    Write-Host "  ✓ $braceFixCount 개의 중괄호 불일치 수정 완료" -ForegroundColor Green
    
    Write-Host '[15-2/16] 매칭되지 않는 else 블록 제거 중...' -ForegroundColor Cyan
    $orphanElseRemoved = 0
    
    # return이 있는 if ErrorLevel 블록 다음에 오는 else 블록 찾기
    # 패턴: } 다음에 빈 줄과 LogActivity가 있고, 그 다음에 else가 있는 경우
    $orphanElsePattern = '(?s)(if\s+ErrorLevel\s*=\s*0\s*\{[^}]*return[^}]*\})\s*(?:\r?\n\s*)*LogActivity[^\r\n]*\r?\n(?:\s*\r?\n)*else\s*\{+'
    $orphanElseMatches = [regex]::Matches($content, $orphanElsePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    # 역순으로 처리
    for ($i = $orphanElseMatches.Count - 1; $i -ge 0; $i--) {
        $match = $orphanElseMatches[$i]
        $matchStart = $match.Index
        
        # else 블록의 끝 찾기 (닫는 중괄호까지)
        $afterMatch = $content.Substring($match.Index + $match.Length)
        $elseBlockEndPattern = '(?s)(.*?)(\}+)(?=\s*(?:ImageSearch|LogActivity|if\s+ErrorLevel|;|$))'
        $elseBlockEndMatch = [regex]::Match($afterMatch, $elseBlockEndPattern)
        
        if ($elseBlockEndMatch.Success) {
            # else 블록 시작 위치 찾기 (else 키워드 위치)
            $elseStartPos = $match.Index + $match.Length - ([regex]::Match($match.Value, 'else\s*\{+')).Length
            
            # else 블록 끝 위치
            $elseEndPos = $match.Index + $match.Length + $elseBlockEndMatch.Length
            
            # else 블록 제거
            $beforeElse = $content.Substring(0, $elseStartPos)
            $afterElse = $content.Substring($elseEndPos)
            
            # LogActivity 앞의 공백 줄 정리
            $beforeElse = $beforeElse -replace '(\r?\n\s*){3,}', "`r`n`r`n"
            
            $content = $beforeElse + $afterElse
            
            $orphanElseRemoved++
            Write-Host "    → 매칭되지 않는 else 블록 제거 (return 후 else는 사용 불가)" -ForegroundColor Yellow
        }
    }
    
    # 추가 패턴: } 다음에 else가 바로 오는 경우도 처리
    $simpleOrphanElsePattern = '(?s)(\}\s*)(?:\r?\n\s*)+(else\s*\{+)'
    $simpleMatches = [regex]::Matches($content, $simpleOrphanElsePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    
    for ($i = $simpleMatches.Count - 1; $i -ge 0; $i--) {
        $match = $simpleMatches[$i]
        $beforeElse = $match.Groups[1].Value
        $elseStart = $match.Groups[2].Value
        
        # 이전 블록이 return을 포함하는지 확인
        $beforeContent = $content.Substring([Math]::Max(0, $match.Index - 200), [Math]::Min(200, $match.Index))
        if ($beforeContent -match 'return') {
            # else 블록 끝 찾기
            $afterMatch = $content.Substring($match.Index + $match.Length)
            $elseBlockEndPattern = '(?s)(.*?)(\}+)(?=\s*(?:ImageSearch|LogActivity|if\s+ErrorLevel|;|$))'
            $elseBlockEndMatch = [regex]::Match($afterMatch, $elseBlockEndPattern)
            
            if ($elseBlockEndMatch.Success) {
                $elseStartPos = $match.Index + $beforeElse.Length
                $elseEndPos = $match.Index + $match.Length + $elseBlockEndMatch.Length
                
                $beforeContent = $content.Substring(0, $elseStartPos)
                $afterContent = $content.Substring($elseEndPos)
                
                $content = $beforeContent + $afterContent
                
                if ($orphanElseRemoved -eq 0) {
                    $orphanElseRemoved++
                    Write-Host "    → 매칭되지 않는 else 블록 제거 (return 후 else는 사용 불가)" -ForegroundColor Yellow
                }
            }
        }
    }
    
    Write-Host "  ✓ $orphanElseRemoved 개의 매칭되지 않는 else 블록 제거 완료" -ForegroundColor Green
    
    Write-Host '[16/16] AHK 파일 따옴표 누락 오류 수정 중...' -ForegroundColor Cyan
    $quoteErrorFixed = 0
    
    # $lines 배열 재생성 (이미 처리된 내용 반영)
    $lines = $content -split "`r?`n"
    
    # 모든 줄을 스캔하여 따옴표 누락 오류 찾기
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $trimmedLine = $line.Trim()
        
        # 문자열 연결이 있고 마지막 ") 누락 패턴 확인
        # AHK는 . 연산자를 사용한 문자열 연결
        
        # 패턴 1: LogActivity("..." . 변수 . ")) 형태 (닫는 따옴표 누락) - 가장 흔한 패턴
        # 마지막이 ))로 끝나지만 ")로 끝나지 않는 경우
        if ($trimmedLine.Contains('LogActivity') -and $trimmedLine.Contains('.') -and $trimmedLine.Contains('"') -and $trimmedLine.EndsWith('))') -and -not $trimmedLine.EndsWith('")')) {
            # 마지막 ))를 ")로 변경
            $originalLine = $lines[$i]
            $lines[$i] = $line -replace '\)\)$', '")'
            $quoteErrorFixed++
            Write-Host "    → 따옴표 누락 오류 수정: 줄 $($i+1)" -ForegroundColor Yellow
            
            # 변경 사항 추적
            if (-not $allChanges.ContainsKey('따옴표누락오류수정')) {
                $allChanges['따옴표누락오류수정'] = @()
            }
            $allChanges['따옴표누락오류수정'] += @{
                Before = $originalLine
                After = $lines[$i]
                Line = $i + 1
            }
        }
        # 패턴 2: 일반 함수 호출에서 문자열 연결 후 마지막 ") 누락
        elseif ($trimmedLine.Contains('.') -and $trimmedLine.Contains('"') -and $trimmedLine.EndsWith(')')) {
            # "..." . 변수 . ") 형태에서 마지막 ") 누락 확인
            # 정규식: 따옴표가 포함된 문자열, . 연산자, 변수, . 연산자, 따옴표, )로 끝나지만 ")로 끝나지 않는 경우
            if ($trimmedLine -match '`"[\s\S]*\.\s*[^)]+\s*\.\s*`"\)$' -and -not $trimmedLine.EndsWith('")')) {
                $originalLine = $lines[$i]
                $lines[$i] = $line -replace '\)$', '")'
                $quoteErrorFixed++
                Write-Host "    → 따옴표 누락 오류 수정: 줄 $($i+1)" -ForegroundColor Yellow
                
                # 변경 사항 추적
                if (-not $allChanges.ContainsKey('따옴표누락오류수정')) {
                    $allChanges['따옴표누락오류수정'] = @()
                }
                $allChanges['따옴표누락오류수정'] += @{
                    Before = $originalLine
                    After = $lines[$i]
                    Line = $i + 1
                }
            }
        }
    }
    
    # $content 재생성 (수정된 내용 반영)
    if ($quoteErrorFixed -gt 0) {
        $content = $lines -join "`r`n"
    }
    Write-Host "  ✓ $quoteErrorFixed 개의 따옴표 누락 오류 수정 완료" -ForegroundColor Green
    
    Write-Host '[7/16] 파일 헤더 및 기본 설정 추가 중...' -ForegroundColor Cyan
    $headerAddedCount = 0
    
    # 파일 헤더 체크 및 추가
    if ($content -notmatch '(?m)^#NoEnv') {
        $headerCode = "#NoEnv  ; Recommended for performance and compatibility with future AutoHotkey releases.`r`n`r`n"
        $headerCode += "; #Warn  ; Enable warnings to assist with detecting common errors.`r`n`r`n"
        $headerCode += "SendMode Input  ; Recommended for new scripts due to its superior speed and reliability.`r`n`r`n"
        $headerCode += "SetWorkingDir %A_ScriptDir%  ; Ensures a consistent working directory.`r`n`r`n"
        $content = $headerCode + $content
        $headerAddedCount++
        
        # 추가된 내용 추적
        if (-not $allChanges.ContainsKey('파일헤더추가')) {
            $allChanges['파일헤더추가'] = @()
        }
        $allChanges['파일헤더추가'] += @{
            After = $headerCode.Trim()
        }
    }
    
    Write-Host "  ✓ 파일 헤더 처리 완료" -ForegroundColor Green
    
    Write-Host '[8/16] 로그 관련 기능 추가 중...' -ForegroundColor Cyan
    $logFeatureAddedCount = 0
    $ahkFileName = [System.IO.Path]::GetFileNameWithoutExtension($AhkFile)
    $logFilePath = "%A_ScriptDir%\" + $ahkFileName + "_log.txt"
    $logConfigContent = ""
    
    # 로그 파일 경로 설정 체크
    if ($content -notmatch 'LogFile\s*:=') {
        $logConfig = "; 로그 파일 경로 설정 (자동 주입)`r`n"
        $logConfig += "LogFile := `"$logFilePath`"`r`n`r`n"
        
        # LogActivity 함수 체크
        if ($content -notmatch 'LogActivity\(Message\)') {
            $logFunction = "; 로그 함수 (자동 주입)`r`n"
            $logFunction += "LogActivity(Message) {`r`n"
            $logFunction += "    global LogFile`r`n"
            $logFunction += "    FormatTime, TimeStr, , HH:mm:ss`r`n"
            $logFunction += "    FileAppend, [%TimeStr%] %Message%``n, %LogFile%, UTF-8`r`n"
            $logFunction += "}`r`n`r`n"
            $logConfig += $logFunction
            $logFeatureAddedCount++
        }
        
        # 시작 로그 체크
        if ($content -notmatch 'LogActivity\("AHK 스크립트 시작됨"\)') {
            $logConfig += "; 시작 로그 (자동 주입)`r`n"
            $logConfig += "LogActivity(`"AHK 스크립트 시작됨`")`r`n`r`n"
            $logFeatureAddedCount++
        }
        
        $logConfigContent = $logConfig
        
        # 헤더 다음에 삽입
        if ($content -match 'SetWorkingDir %A_ScriptDir%') {
            $content = $content -replace '(SetWorkingDir %A_ScriptDir%[^\r\n]*)', "`$1`r`n`r`n$logConfig"
        } else {
            $content = $logConfig + $content
        }
        $logFeatureAddedCount++
        
        # 추가된 내용 추적
        if ($logFeatureAddedCount -gt 0) {
            if (-not $allChanges.ContainsKey('로그기능추가')) {
                $allChanges['로그기능추가'] = @()
            }
            $allChanges['로그기능추가'] += @{
                After = $logConfigContent.Trim()
            }
        }
    }
    
    Write-Host "  ✓ 로그 관련 기능 추가 완료" -ForegroundColor Green
    
    Write-Host '[8-1/16] LogFile 변수 확인 및 로그 파일 생성 중...' -ForegroundColor Cyan
    $logFileCreated = 0
    
    # LogFile 변수 추출
    if ($content -match 'LogFile\s*:=\s*"([^"]+)"') {
        $logFilePath = $matches[1]
        
        # AHK 변수 처리
        $logFilePath = $logFilePath -replace '%A_ScriptDir%', $AhkDir
        $logFilePath = $logFilePath -replace '%A_ScriptName%', [System.IO.Path]::GetFileName($AhkFile)
        $logFilePath = $logFilePath -replace '%A_ScriptNameNoExt%', [System.IO.Path]::GetFileNameWithoutExtension($AhkFile)
        
        # 절대 경로로 변환 (상대 경로인 경우)
        if (-not [System.IO.Path]::IsPathRooted($logFilePath)) {
            $logFilePath = Join-Path $AhkDir $logFilePath
        }
        
        # 디렉토리가 없으면 생성
        $logFileDir = Split-Path $logFilePath -Parent
        if ($logFileDir -and -not (Test-Path $logFileDir)) {
            New-Item -ItemType Directory -Path $logFileDir -Force | Out-Null
        }
        
        # 파일이 없으면 생성
        if (-not (Test-Path $logFilePath)) {
            $utf8WithBom = New-Object System.Text.UTF8Encoding $true
            [System.IO.File]::WriteAllText($logFilePath, "", $utf8WithBom)
            $logFileCreated++
            Write-Host "  ✓ 로그 파일 생성: $logFilePath" -ForegroundColor Green
        } else {
            Write-Host "  ✓ 로그 파일 이미 존재: $logFilePath" -ForegroundColor Yellow
        }
    } else {
        Write-Host "  - LogFile 변수를 찾을 수 없습니다" -ForegroundColor Yellow
    }
    
    Write-Host "  ✓ LogFile 변수 확인 완료" -ForegroundColor Green
    
    Write-Host '[9/16] DPI 인식 설정 추가 중...' -ForegroundColor Cyan
    $dpiAddedCount = 0
    $dpiCodeContent = ""
    
    if ($content -notmatch 'SetProcessDPIAware') {
        $dpiCode = "; ===================================================`r`n"
        $dpiCode += "; ★ DPI 인식 설정 (화면 배율 문제 해결) ★`r`n"
        $dpiCode += "; ===================================================`r`n"
        $dpiCode += "DllCall(`"SetProcessDPIAware`")  ; DPI 인식 설정으로 화면 배율 문제 해결`r`n`r`n"
        $dpiCodeContent = $dpiCode
        
        # 로그 설정 다음에 삽입
        if ($content -match 'LogActivity\("AHK 스크립트 시작됨"\)') {
            $content = $content -replace '(LogActivity\("AHK 스크립트 시작됨"\)[^\r\n]*)', "`$1`r`n`r`n$dpiCode"
        } else {
            $content = $dpiCode + $content
        }
        $dpiAddedCount++
        
        # 추가된 내용 추적
        if (-not $allChanges.ContainsKey('DPI설정추가')) {
            $allChanges['DPI설정추가'] = @()
        }
        $allChanges['DPI설정추가'] += @{
            After = $dpiCodeContent.Trim()
        }
    }
    
    Write-Host "  ✓ DPI 인식 설정 추가 완료" -ForegroundColor Green
    
    Write-Host '[10/16] Python 스크립트 실행 기능 추가 중...' -ForegroundColor Cyan
    $pythonAddedCount = 0
    
    if ($content -notmatch 'console_autoinsert_auto\.py') {
        $pythonCode = "; ===================================================`r`n"
        $pythonCode += "; ★ 자동 이미지 감시 및 코드 삽입 기능 초기화 ★`r`n"
        $pythonCode += "; ===================================================`r`n"
        $pythonCode += "; Python 스크립트 원본: C:\Users\lhs32\Desktop\console_autoinsert_auto.py`r`n"
        $pythonCode += "; AHK 실행 폴더에 없으면 원본에서 복사하여 사용`r`n"
        $pythonCode += "; 스크립트 시작 시 자동으로 백그라운드 감시 시작`r`n`r`n"
        $pythonCode += "; Python 스크립트 경로`r`n"
        $pythonCode += "PythonScriptPath := A_ScriptDir . `"\console_autoinsert_auto.py`"`r`n"
        $pythonCode += "PythonScriptSource := `"C:\Users\lhs32\Desktop\console_autoinsert_auto.py`"`r`n"
        $pythonCode += "PythonProcessPID := 0  ; Python 프로세스 PID 저장용`r`n"
        $pythonCode += "PythonPIDFile := A_ScriptDir . `"\python_process.pid`"  ; PID 파일 경로`r`n`r`n"
        $pythonCode += "; Python 프로세스 관리: Python 스크립트가 자체적으로 관리하므로 AHK는 실행만 담당`r`n"
        $pythonCode += "; Python이 Lock 파일에 PID를 저장하고, 시작 시 기존 프로세스를 자동 종료함`r`n`r`n"
        $pythonCode += "LogActivity(`"Python 스크립트 실행 준비`")`r`n`r`n"
        $pythonCode += "; Python 스크립트가 없으면 Desktop에서 복사`r`n"
        $pythonCode += "IfNotExist, %PythonScriptPath%`r`n"
        $pythonCode += "{`r`n"
        $pythonCode += "    ; Desktop에 원본 파일이 있는지 확인`r`n"
        $pythonCode += "    IfExist, %PythonScriptSource%`r`n"
        $pythonCode += "    {`r`n"
        $pythonCode += "        ; Desktop에서 복사`r`n"
        $pythonCode += "        FileCopy, %PythonScriptSource%, %PythonScriptPath%, 1`r`n`r`n"
        $pythonCode += "        if ErrorLevel = 0`r`n"
        $pythonCode += "        {`r`n"
        $pythonCode += "            ToolTip, Python 스크립트 복사 완료, %A_ScreenWidth% - 200, 10`r`n"
        $pythonCode += "            Sleep, 1000`r`n"
        $pythonCode += "            ToolTip`r`n"
        $pythonCode += "        }`r`n"
        $pythonCode += "        else`r`n"
        $pythonCode += "        {`r`n"
        $pythonCode += "            ToolTip, Python 스크립트 복사 실패, %A_ScreenWidth% - 200, 10`r`n"
        $pythonCode += "            Sleep, 2000`r`n"
        $pythonCode += "            ToolTip`r`n"
        $pythonCode += "            MsgBox, 48, Python 스크립트 복사 실패, 원본에서 Python 스크립트를 복사할 수 없습니다.``n``n원본 파일: %PythonScriptSource%``n대상 파일: %PythonScriptPath%, 10`r`n"
        $pythonCode += "            return`r`n"
        $pythonCode += "        }`r`n"
        $pythonCode += "    }`r`n"
        $pythonCode += "    else`r`n"
        $pythonCode += "    {`r`n"
        $pythonCode += "        ToolTip, Python 스크립트 원본을 찾을 수 없습니다, %A_ScreenWidth% - 300, 10`r`n"
        $pythonCode += "        Sleep, 3000`r`n"
        $pythonCode += "        ToolTip`r`n"
        $pythonCode += "        MsgBox, 48, Python 스크립트 누락, Python 스크립트 원본 파일이 필요합니다:``n``n%PythonScriptSource%``n``n파일이 존재하는지 확인해주세요., 10`r`n"
        $pythonCode += "        return`r`n"
        $pythonCode += "    }`r`n"
        $pythonCode += "}`r`n`r`n"
        $pythonCode += "; Python 스크립트 실행 (파일 존재 확인)`r`n"
        $pythonCode += "; Python이 자체적으로 기존 프로세스를 종료하고 Lock 파일을 관리함`r`n"
        $pythonCode += "IfExist, %PythonScriptPath%`r`n"
        $pythonCode += "{`r`n"
        $pythonCode += "    ; Python 실행 로그 기록`r`n"
        $pythonCode += "    LogActivity(`"Python 스크립트 실행 시도: `" . PythonScriptPath)`r`n"
        $pythonCode += "    `r`n"
        $pythonCode += "    ; Python 스크립트 실행 (작업표시줄에서 실행, 클릭하면 로그 창 표시)`r`n"
        $pythonCode += "    ; Python 스크립트는 현재 AHK 파일 경로를 인자로 받음`r`n"
        $pythonCode += "    ; pythonw.exe 사용 (콘솔 창 없이 실행, GUI가 작업표시줄에 표시됨)`r`n"
        $pythonCode += "    ; Python이 시작되면 Lock 파일을 확인하여 기존 프로세스를 자동 종료함`r`n"
        $pythonCode += "    Run, pythonw.exe `"%PythonScriptPath%`" `"%A_ScriptFullPath%`",, PythonProcessPID`r`n"
        $pythonCode += "    `r`n"
        $pythonCode += "    ; 실행 후 짧은 대기 (Python이 초기화할 시간)`r`n"
        $pythonCode += "    Sleep, 1500`r`n"
        $pythonCode += "    `r`n"
        $pythonCode += "    ; PID 확인 및 저장 (OnExit에서 사용하기 위함)`r`n"
        $pythonCode += "    if PythonProcessPID > 0`r`n"
        $pythonCode += "    {`r`n"
        $pythonCode += "        FileDelete, %PythonPIDFile%`r`n"
        $pythonCode += "        FileAppend, %PythonProcessPID%, %PythonPIDFile%, UTF-8`r`n"
        $pythonCode += "        `r`n"
        $pythonCode += "        ; 프로세스가 실제로 실행 중인지 확인`r`n"
        $pythonCode += "        Process, Exist, %PythonProcessPID%`r`n"
        $pythonCode += "        if ErrorLevel = %PythonProcessPID%`r`n"
        $pythonCode += "        {`r`n"
        $pythonCode += '            LogActivity("Python 스크립트 실행 성공 (PID: " . PythonProcessPID . ")")' + "`r`n"
        $pythonCode += "            ToolTip, Python 스크립트 실행 성공, %A_ScreenWidth% - 250, 10`r`n"
        $pythonCode += "            Sleep, 1500`r`n"
        $pythonCode += "            ToolTip`r`n"
        $pythonCode += "        }`r`n"
        $pythonCode += "        else`r`n"
        $pythonCode += "        {`r`n"
        $pythonCode += '            LogActivity("Python 스크립트 실행 실패: 프로세스가 시작되지 않음 (PID: " . PythonProcessPID . ")")' + "`r`n"
        $pythonCode += "            ToolTip, Python 스크립트 실행 실패, %A_ScreenWidth% - 250, 10`r`n"
        $pythonCode += "            Sleep, 3000`r`n"
        $pythonCode += "            ToolTip`r`n"
        $pythonCode += "            MsgBox, 48, Python 실행 실패, Python 스크립트가 시작되지 않았습니다.``n``n스크립트 경로: %PythonScriptPath%``n``nPython이 설치되어 있고 PATH에 등록되어 있는지 확인해주세요., 10`r`n"
        $pythonCode += "        }`r`n"
        $pythonCode += "    }`r`n"
        $pythonCode += "    else`r`n"
        $pythonCode += "    {`r`n"
        $pythonCode += "        LogActivity(`"Python 스크립트 실행: PID를 받지 못함 (프로세스는 실행 중일 수 있음)`")`r`n"
        $pythonCode += "    }`r`n"
        $pythonCode += "    ; Screenshots 폴더 감시 시작`r`n"
        $pythonCode += "    ScreenshotsFolder := `"C:\Users\lhs32\Pictures\Screenshots`"`r`n"
        $pythonCode += "    SetTimer, CheckScreenshotsFolder, 2000`r`n"
        $pythonCode += "    ; Screenshots 폴더의 이전 파일 목록 초기화`r`n"
        $pythonCode += "    PrevScreenshotsFiles := `"`"`r`n"
        $pythonCode += "}`r`n`r`n"
        
        # DPI 설정 다음에 삽입
        if ($content -match 'SetProcessDPIAware') {
            $content = $content -replace '(SetProcessDPIAware[^\r\n]*)', "`$1`r`n`r`n$pythonCode"
        } else {
            $content = $pythonCode + $content
        }
        $pythonAddedCount++
    }
    
    Write-Host "  ✓ Python 스크립트 실행 기능 추가 완료" -ForegroundColor Green
    
    Write-Host '[11/16] ImageSearch 영역 제한 변수 추가 중...' -ForegroundColor Cyan
    $areaLimitAddedCount = 0
    
    if ($content -notmatch 'SearchX1\s*:=') {
        $areaCode = "; ===================================================`r`n"
        $areaCode += "; ★ 모든 ImageSearch를 화면 오른쪽 절반으로 제한하는 전역 변수 선언 ★`r`n"
        $areaCode += "; ===================================================`r`n"
        $areaCode += "CoordMode, Pixel, Screen`r`n"
        $areaCode += "CoordMode, Mouse, Screen`r`n"
        $areaCode += "; X1: 화면 너비의 절반부터 시작 (오른쪽 절반)`r`n"
        $areaCode += "; 정수 변환: / 대신 // 사용 또는 Round() 사용`r`n"
        $areaCode += "SearchX1 := Round(A_ScreenWidth / 2)`r`n"
        $areaCode += "; Y1: 화면 가장 위`r`n"
        $areaCode += "SearchY1 := 0 `r`n"
        $areaCode += "; X2: 화면 가장 오른쪽 끝`r`n"
        $areaCode += "SearchX2 := A_ScreenWidth `r`n"
        $areaCode += "; Y2: 화면 가장 아래쪽 끝`r`n"
        $areaCode += "SearchY2 := A_ScreenHeight`r`n`r`n"
        
        # Python 설정 다음에 삽입
        if ($content -match 'PrevScreenshotsFiles :=') {
            $content = $content -replace '(PrevScreenshotsFiles :=[^\r\n]*)', "`$1`r`n`r`n$areaCode"
        } else {
            $content = $areaCode + $content
        }
        $areaLimitAddedCount++
    }
    
    Write-Host "  ✓ ImageSearch 영역 제한 변수 추가 완료" -ForegroundColor Green
    
    Write-Host '[12/16] 핫키 정의 추가 중...' -ForegroundColor Cyan
    $hotkeyAddedCount = 0
    $hotkeyCodeContent = ""
    $addedHotkeys = @()
    $duplicateHotkeyRemoved = 0
    
    # 중복된 "★ 핫키 정의" 섹션 제거
    # 줄 단위로 처리하여 안전하게 제거
    $lines = $content -split "`r?`n"
    $newLines = @()
    $skipMode = $false
    $firstHotkeySectionFound = $false
    
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        $trimmedLine = $line.Trim()
        
        # "★ 핫키 정의" 발견
        if ($trimmedLine -eq "; ★ 핫키 정의") {
            if (-not $firstHotkeySectionFound) {
                # 첫 번째 핫키 섹션: 유지
                $firstHotkeySectionFound = $true
                $skipMode = $false
                $newLines += $line
            } else {
                # 두 번째 이후 핫키 섹션: 건너뛰기 시작
                $skipMode = $true
                $duplicateHotkeyRemoved++
                continue
            }
        }
        # 건너뛰기 모드 (두 번째 이후 핫키 섹션 내부)
        elseif ($skipMode) {
            # 섹션 종료 감지: "===================================================" 으로 시작하는 새로운 섹션
            if ($trimmedLine -eq "; ===================================================") {
                # 이전 몇 줄을 확인하여 핫키 섹션 종료 확인
                $prevLines = @()
                for ($j = [Math]::Max(0, $i - 3); $j -lt $i; $j++) {
                    $prevLines += $lines[$j].Trim()
                }
                # return이 있거나 빈 줄이 많으면 핫키 섹션 종료로 판단
                if ($prevLines -contains "return" -or ($prevLines | Where-Object { $_ -eq "" }).Count -ge 2) {
                    $skipMode = $false
                    $newLines += $line
                } else {
                    continue
                }
            } else {
                # 핫키 섹션 내부 줄은 계속 건너뛰기
                continue
            }
        }
        # 첫 번째 핫키 섹션이거나 일반 모드
        else {
            $newLines += $line
        }
    }
    
    if ($duplicateHotkeyRemoved -gt 0) {
        $content = $newLines -join "`r`n"
        Write-Host "  → 중복된 핫키 섹션 $duplicateHotkeyRemoved 개 제거" -ForegroundColor Yellow
    }
    
    # "★ 핫키 정의" 섹션이 이미 존재하는지 확인 (중복 방지)
    $hotkeySectionExists = $content -match '(?m); ★ 핫키 정의'
    
    # 백틱 핫키 체크
    $backtickExists = $content -match '(?m)^`::'
    # 쉼표 핫키 체크
    $commaExists = $content -match '(?m)^,::'
    # 점 핫키 체크
    $dotExists = $content -match '(?m)^\.::'
    
    # 핫키 섹션이 이미 존재하면 추가하지 않음 (중복 방지)
    if (-not $hotkeySectionExists -and (-not $backtickExists -or -not $commaExists -or -not $dotExists)) {
        $hotkeyCode = "; ===================================================`r`n"
        $hotkeyCode += "; -------------------------------------------------`r`n"
        $hotkeyCode += "; ★ 핫키 정의`r`n"
        $hotkeyCode += "; -------------------------------------------------`r`n"
        
        if (-not $backtickExists) {
            $hotkeyCode += "`::`r`n"
            $hotkeyCode += "    Send, ^!2`r`n"
            $hotkeyCode += "return`r`n`r`n"
            $hotkeyAddedCount++
            $addedHotkeys += "`:: (Ctrl+Alt+2 전송)"
        }
        
        if (-not $commaExists) {
            $hotkeyCode += ",::`r`n"
            $hotkeyCode += "    CoordMode, Mouse, Screen`r`n"
            $hotkeyCode += "    MouseGetPos, xpos, ypos`r`n"
            $hotkeyCode += "    clipboard := xpos `", `" ypos`r`n"
            $hotkeyCode += "    sleep , 100`r`n"
            $hotkeyCode += "    send , ^v `r`n"
            $hotkeyCode += "return`r`n`r`n"
            $hotkeyAddedCount++
            $addedHotkeys += ",:: (마우스 좌표 복사)"
        }
        
        if (-not $dotExists) {
            $hotkeyCode += ".::^v`r`n`r`n"
            $hotkeyAddedCount++
            $addedHotkeys += ".:: (Ctrl+V)"
        }
        
        $hotkeyCodeContent = $hotkeyCode
        
        # 영역 제한 변수 다음에 삽입
        if ($content -match 'SearchY2 :=') {
            $content = $content -replace '(SearchY2 :=[^\r\n]*)', "`$1`r`n`r`n$hotkeyCode"
        } else {
            $content = $hotkeyCode + $content
        }
        
        # 추가된 내용 추적
        if ($hotkeyAddedCount -gt 0) {
            if (-not $allChanges.ContainsKey('핫키추가')) {
                $allChanges['핫키추가'] = @()
            }
            $allChanges['핫키추가'] += @{
                After = $hotkeyCodeContent.Trim()
                Hotkeys = $addedHotkeys
            }
        }
    } elseif ($hotkeySectionExists) {
        Write-Host "  - 핫키 정의 섹션이 이미 존재합니다 (중복 방지)" -ForegroundColor Yellow
    }
    
    Write-Host "  ✓ 핫키 정의 추가 완료" -ForegroundColor Green
    
    Write-Host '[13/16] Screenshots 폴더 감시 함수 추가 중...' -ForegroundColor Cyan
    $screenshotWatchAddedCount = 0
    
    if ($content -notmatch 'CheckScreenshotsFolder:') {
        $screenshotCode = " `r`n; ===================================================`r`n"
        $screenshotCode += "; ★ 자동 이미지 감시 함수들 ★`r`n"
        $screenshotCode += "; ===================================================`r`n"
        $screenshotCode += "; Screenshots 폴더 감시 함수`r`n"
        $screenshotCode += "CheckScreenshotsFolder:`r`n"
        $screenshotCode += "{`r`n"
        $screenshotCode += "    global PrevScreenshotsFiles, ScreenshotsFolder`r`n"
        $screenshotCode += "    `r`n"
        $screenshotCode += "    ; Screenshots 폴더가 없으면 종료`r`n"
        $screenshotCode += "    IfNotExist, %ScreenshotsFolder%`r`n"
        $screenshotCode += "        return`r`n"
        $screenshotCode += "    `r`n"
        $screenshotCode += "    ; 현재 PNG 파일 목록 가져오기`r`n"
        $screenshotCode += "    CurrentFiles := `"`"`r`n"
        $screenshotCode += "    FileList := `"`"`r`n"
        $screenshotCode += "    `r`n"
        $screenshotCode += "    ; PNG 파일만 찾기`r`n"
        $screenshotCode += "    Loop, Files, %ScreenshotsFolder%\*.png`r`n"
        $screenshotCode += "    {`r`n"
        $screenshotCode += "        ; 파일명, 크기, 수정 시간을 조합하여 고유 식별자 생성`r`n"
        $screenshotCode += "        FileGetSize, FileSize, %A_LoopFileFullPath%`r`n"
        $screenshotCode += "        FileGetTime, FileTime, %A_LoopFileFullPath%, M`r`n"
        $screenshotCode += "        FileInfo := A_LoopFileName . `"|`" . FileSize . `"|`" . FileTime`r`n"
        $screenshotCode += '        CurrentFiles .= FileInfo . "`n"' + "`r`n"
        $screenshotCode += "    }`r`n"
        $screenshotCode += "    `r`n"
        $screenshotCode += "    ; 이전 파일 목록과 비교하여 새 파일 찾기`r`n"
        $screenshotCode += "    if (PrevScreenshotsFiles != `"`" and CurrentFiles != `"`")`r`n"
        $screenshotCode += "    {`r`n"
        $screenshotCode += '        Loop, Parse, CurrentFiles, `n' + "`r`n"
        $screenshotCode += "        {`r`n"
        $screenshotCode += "            if (A_LoopField = `"`")`r`n"
        $screenshotCode += "                continue`r`n"
        $screenshotCode += "            `r`n"
        $screenshotCode += "            ; 이전 파일 목록에 없으면 새 파일`r`n"
        $screenshotCode += "            if (InStr(PrevScreenshotsFiles, A_LoopField) = 0)`r`n"
        $screenshotCode += "            {`r`n"
        $screenshotCode += "                ; 파일 정보 파싱`r`n"
        $screenshotCode += "                StringSplit, FileInfoParts, A_LoopField, |`r`n"
        $screenshotCode += "                OriginalFileName := FileInfoParts1`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                SourcePath := ScreenshotsFolder . `"\`" . OriginalFileName  ; 원본 파일명`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 1단계: 핫키 또는 영역 좌표 입력 받기`r`n"
        $screenshotCode += "                InputBox, HotkeyOrArea, 핫키 또는 영역 좌표 입력, `r`n"
        $screenshotCode += "                (`r`n"
        $screenshotCode += "새 스크린샷이 감지되었습니다.`r`n`r`n"
        $screenshotCode += "[1] 핫키 입력 (예: F2, F3)`r`n"
        $screenshotCode += "    - 입력한 핫키 섹션의 2번째 줄 뒤에 코드 삽입`r`n"
        $screenshotCode += "    - 예: F2 입력 시 F2:: 섹션에 삽입`r`n"
        $screenshotCode += "    - 아무것도 입력하지 않으면 F1:: 섹션에 삽입`r`n`r`n"
        $screenshotCode += "[2] 영역 좌표 입력 (선택사항)`r`n"
        $screenshotCode += "    - 핫키 대신 영역 좌표를 입력할 수도 있음`r`n"
        $screenshotCode += "    - 형식: X1,Y1,X2,Y2 (예: 960,0,1920,1080)`r`n"
        $screenshotCode += "    - 기본값: %SearchX1%,%SearchY1%,%SearchX2%,%SearchY2%`r`n`r`n"
        $screenshotCode += "원본: %OriginalFileName%`r`n"
        $screenshotCode += "                ), , 550, 300`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 취소하면 스킵`r`n"
        $screenshotCode += "                if (ErrorLevel)`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    ToolTip, 파일 이동 취소됨, %A_ScreenWidth% - 200, 10`r`n"
        $screenshotCode += "                    Sleep, 1000`r`n"
        $screenshotCode += "                    ToolTip`r`n"
        $screenshotCode += "                    continue`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 입력값 앞뒤 공백 제거`r`n"
        $screenshotCode += "                While (SubStr(HotkeyOrArea, 1, 1) = `" `" or SubStr(HotkeyOrArea, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                    HotkeyOrArea := SubStr(HotkeyOrArea, 2)`r`n"
        $screenshotCode += "                While (SubStr(HotkeyOrArea, 0) = `" `" or SubStr(HotkeyOrArea, 0) = A_Tab)`r`n"
        $screenshotCode += "                    HotkeyOrArea := SubStr(HotkeyOrArea, 1, -1)`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 핫키 또는 영역 좌표 파싱`r`n"
        $screenshotCode += "                TargetHotkey := `"`"`r`n"
        $screenshotCode += "                SearchArea := `"`"`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 콤마가 있으면 영역 좌표로 판단`r`n"
        $screenshotCode += "                if (InStr(HotkeyOrArea, `",`"))`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    SearchArea := HotkeyOrArea`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                ; 빈 값이면 F1 사용 (기본)`r`n"
        $screenshotCode += "                else if (HotkeyOrArea = `"`")`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    TargetHotkey := `"F1`"`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                ; 그 외는 핫키로 판단`r`n"
        $screenshotCode += "                else`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    TargetHotkey := HotkeyOrArea`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 영역 좌표 파싱 (기본값으로 초기화)`r`n"
        $screenshotCode += "                SearchAreaX1 := SearchX1`r`n"
        $screenshotCode += "                SearchAreaY1 := SearchY1`r`n"
        $screenshotCode += "                SearchAreaX2 := SearchX2`r`n"
        $screenshotCode += "                SearchAreaY2 := SearchY2`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 영역 좌표가 입력되었으면 파싱`r`n"
        $screenshotCode += "                if (SearchArea != `"`")`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    ; 콤마로 분리`r`n"
        $screenshotCode += "                    StringSplit, AreaParts, SearchArea, `,`r`n"
        $screenshotCode += "                    if (AreaParts0 = 4)`r`n"
        $screenshotCode += "                    {`r`n"
        $screenshotCode += "                        SearchAreaX1 := AreaParts1`r`n"
        $screenshotCode += "                        SearchAreaY1 := AreaParts2`r`n"
        $screenshotCode += "                        SearchAreaX2 := AreaParts3`r`n"
        $screenshotCode += "                        SearchAreaY2 := AreaParts4`r`n"
        $screenshotCode += "                        `r`n"
        $screenshotCode += "                        ; 각 좌표값의 공백 제거`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaX1, 1, 1) = `" `" or SubStr(SearchAreaX1, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaX1 := SubStr(SearchAreaX1, 2)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaX1, 0) = `" `" or SubStr(SearchAreaX1, 0) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaX1 := SubStr(SearchAreaX1, 1, -1)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaY1, 1, 1) = `" `" or SubStr(SearchAreaY1, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaY1 := SubStr(SearchAreaY1, 2)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaY1, 0) = `" `" or SubStr(SearchAreaY1, 0) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaY1 := SubStr(SearchAreaY1, 1, -1)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaX2, 1, 1) = `" `" or SubStr(SearchAreaX2, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaX2 := SubStr(SearchAreaX2, 2)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaX2, 0) = `" `" or SubStr(SearchAreaX2, 0) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaX2 := SubStr(SearchAreaX2, 1, -1)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaY2, 1, 1) = `" `" or SubStr(SearchAreaY2, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaY2 := SubStr(SearchAreaY2, 2)`r`n"
        $screenshotCode += "                        While (SubStr(SearchAreaY2, 0) = `" `" or SubStr(SearchAreaY2, 0) = A_Tab)`r`n"
        $screenshotCode += "                            SearchAreaY2 := SubStr(SearchAreaY2, 1, -1)`r`n"
        $screenshotCode += "                    }`r`n"
        $screenshotCode += "                    else`r`n"
        $screenshotCode += "                    {`r`n"
        $screenshotCode += "                        ToolTip, 영역 형식 오류. 기본값 사용, %A_ScreenWidth% - 300, 10`r`n"
        $screenshotCode += "                        Sleep, 1000`r`n"
        $screenshotCode += "                        ToolTip`r`n"
        $screenshotCode += "                    }`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 2단계: 파일명 입력 받기`r`n"
        $screenshotCode += "                InputBox, UserFileName, 파일명 입력, `r`n"
        $screenshotCode += "                (`r`n"
        $screenshotCode += "저장할 파일명을 입력하세요 (예: 간단시작.png)`r`n"
        $screenshotCode += "핫키: %TargetHotkey%`r`n"
        $screenshotCode += "영역: %SearchAreaX1%,%SearchAreaY1%,%SearchAreaX2%,%SearchAreaY2%`r`n"
        $screenshotCode += "원본: %OriginalFileName%`r`n"
        $screenshotCode += "                ), , 450, 200`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 취소하거나 빈 값이면 스킵`r`n"
        $screenshotCode += "                if (ErrorLevel or UserFileName = `"`")`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    ToolTip, 파일 이동 취소됨, %A_ScreenWidth% - 200, 10`r`n"
        $screenshotCode += "                    Sleep, 1000`r`n"
        $screenshotCode += "                    ToolTip`r`n"
        $screenshotCode += "                    continue`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 파일명 앞뒤 공백 제거`r`n"
        $screenshotCode += "                While (SubStr(UserFileName, 1, 1) = `" `" or SubStr(UserFileName, 1, 1) = A_Tab)`r`n"
        $screenshotCode += "                    UserFileName := SubStr(UserFileName, 2)`r`n"
        $screenshotCode += "                While (SubStr(UserFileName, 0) = `" `" or SubStr(UserFileName, 0) = A_Tab)`r`n"
        $screenshotCode += "                    UserFileName := SubStr(UserFileName, 1, -1)`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 확장자가 없으면 .png 추가`r`n"
        $screenshotCode += "                if (!InStr(UserFileName, `".`"))`r`n"
        $screenshotCode += "                    UserFileName .= `".png`"`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                DestPath := A_ScriptDir . `"\`" . UserFileName  ; 사용자가 입력한 파일명`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                ; 파일 이동 (사용자가 지정한 이름으로)`r`n"
        $screenshotCode += "                FileMove, %SourcePath%, %DestPath%, 1`r`n"
        $screenshotCode += "                `r`n"
        $screenshotCode += "                if ErrorLevel = 0`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    ; 메타데이터 파일명 생성 (확장자 제거)`r`n"
        $screenshotCode += "                    UserFileNameWithoutExt := UserFileName`r`n"
        $screenshotCode += "                    StringReplace, UserFileNameWithoutExt, UserFileNameWithoutExt, .png, , All`r`n"
        $screenshotCode += "                    StringReplace, UserFileNameWithoutExt, UserFileNameWithoutExt, .jpg, , All`r`n"
        $screenshotCode += "                    StringReplace, UserFileNameWithoutExt, UserFileNameWithoutExt, .jpeg, , All`r`n"
        $screenshotCode += "                    `r`n"
        $screenshotCode += "                    ; 영역 좌표를 메타데이터 파일로 저장 (Python 스크립트가 읽을 수 있도록)`r`n"
        $screenshotCode += "                    MetaDataAreaFile := A_ScriptDir . `"\`" . UserFileNameWithoutExt . `"_area.txt`"`r`n"
        $screenshotCode += "                    FileDelete, %MetaDataAreaFile%`r`n"
        $screenshotCode += "                    AreaInfo := SearchAreaX1 . `",`" . SearchAreaY1 . `",`" . SearchAreaX2 . `",`" . SearchAreaY2`r`n"
        $screenshotCode += "                    FileAppend, %AreaInfo%, %MetaDataAreaFile%, UTF-8`r`n"
        $screenshotCode += "                    `r`n"
        $screenshotCode += "                    ; 핫키 정보를 메타데이터 파일로 저장`r`n"
        $screenshotCode += "                    MetaDataHotkeyFile := A_ScriptDir . `"\`" . UserFileNameWithoutExt . `"_hotkey.txt`"`r`n"
        $screenshotCode += "                    FileDelete, %MetaDataHotkeyFile%`r`n"
        $screenshotCode += "                    ; 핫키가 지정되지 않았으면 기본값 F1 사용`r`n"
        $screenshotCode += "                    if (TargetHotkey = `"`")`r`n"
        $screenshotCode += "                        TargetHotkey := `"F1`"`r`n"
        $screenshotCode += "                    FileAppend, %TargetHotkey%, %MetaDataHotkeyFile%, UTF-8`r`n"
        $screenshotCode += "                    `r`n"
        $screenshotCode += "                    ; 이동 성공 - Python 스크립트가 새 파일을 감지하여 처리`r`n"
        $screenshotCode += "                    ; Python이 파일을 처리할 수 있도록 충분한 대기`r`n"
        $screenshotCode += "                    Sleep, 2000`r`n"
        $screenshotCode += "                    `r`n"
        $screenshotCode += "                    ; Python 스크립트가 자동으로 감지하여 코드 삽입`r`n"
        $screenshotCode += "                    ToolTipMsg := `"이미지 이동 완료: `" . UserFileName . `" (핫키: `" . TargetHotkey . `", 영역: `" . AreaInfo . `")``nPython 스크립트가 처리 중...`"`r`n"
        $screenshotCode += "                    ToolTip, %ToolTipMsg%, %A_ScreenWidth% - 350, 10`r`n"
        $screenshotCode += "                    Sleep, 3000`r`n"
        $screenshotCode += "                    ToolTip`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "                else`r`n"
        $screenshotCode += "                {`r`n"
        $screenshotCode += "                    ToolTip, 파일 이동 실패, %A_ScreenWidth% - 200, 10`r`n"
        $screenshotCode += "                    Sleep, 2000`r`n"
        $screenshotCode += "                    ToolTip`r`n"
        $screenshotCode += "                }`r`n"
        $screenshotCode += "            }`r`n"
        $screenshotCode += "        }`r`n"
        $screenshotCode += "    }`r`n"
        $screenshotCode += "    `r`n"
        $screenshotCode += "    ; 현재 파일 목록을 이전 파일 목록으로 저장`r`n"
        $screenshotCode += "    PrevScreenshotsFiles := CurrentFiles`r`n"
        $screenshotCode += "}`r`n`r`n"
        $screenshotCode += "return`r`n`r`n"
        
        # 파일 끝에 추가 (OnExit 함수 앞에)
        $content = $content + $screenshotCode
        $screenshotWatchAddedCount++
    }
    
    Write-Host "  ✓ Screenshots 폴더 감시 함수 추가 완료" -ForegroundColor Green
    
    Write-Host '[14/16] OnExit 함수 추가 중...' -ForegroundColor Cyan
    $onExitAddedCount = 0
    
    if ($content -notmatch 'OnExit\("ExitFunc"\)') {
        $onExitCode = "; ===================================================`r`n"
        $onExitCode += "; ★ AHK 종료 시 Python 프로세스 종료 ★`r`n"
        $onExitCode += "; ===================================================`r`n"
        $onExitCode += "OnExit(`"ExitFunc`")`r`n`r`n"
        $onExitCode += "ExitFunc(ExitReason, ExitCode)`r`n"
        $onExitCode += "{`r`n"
        $onExitCode += "    global PythonProcessPID, PythonPIDFile`r`n"
        $onExitCode += "    `r`n"
        $onExitCode += "    LogActivity(`"AHK 스크립트 종료 시작 (사유: `" . ExitReason . `")`)`r`n"
        $onExitCode += "    `r`n"
        $onExitCode += "    ; Python 프로세스 종료 (간단하게 PID로만 종료)`r`n"
        $onExitCode += "    ; Python이 자신의 Lock 파일을 정리하므로 복잡한 로직 불필요`r`n"
        $onExitCode += "    if PythonProcessPID > 0`r`n"
        $onExitCode += "    {`r`n"
        $onExitCode += "        Process, Exist, %PythonProcessPID%`r`n"
        $onExitCode += "        if ErrorLevel = %PythonProcessPID%`r`n"
        $onExitCode += "        {`r`n"
        $onExitCode += '            LogActivity("Python 프로세스 종료 시도 (PID: " . PythonProcessPID . ")")' + "`r`n"
        $onExitCode += "            Process, Close, %PythonProcessPID%`r`n"
        $onExitCode += "            Sleep, 500`r`n"
        $onExitCode += "        }`r`n"
        $onExitCode += "    }`r`n"
        $onExitCode += "    `r`n"
        $onExitCode += "    ; PID 파일에서도 확인`r`n"
        $onExitCode += "    IfExist, %PythonPIDFile%`r`n"
        $onExitCode += "    {`r`n"
        $onExitCode += "        FileRead, OldPID, %PythonPIDFile%`r`n"
        $onExitCode += "        OldPID := Trim(OldPID)`r`n"
        $onExitCode += "        if (OldPID != `"`" and OldPID != PythonProcessPID)`r`n"
        $onExitCode += "        {`r`n"
        $onExitCode += "            Process, Exist, %OldPID%`r`n"
        $onExitCode += "            if ErrorLevel = %OldPID%`r`n"
        $onExitCode += "            {`r`n"
        $onExitCode += '                LogActivity("Python 프로세스 종료 시도 (PID 파일에서 읽음: " . OldPID . ")")' + "`r`n"
        $onExitCode += "                Process, Close, %OldPID%`r`n"
        $onExitCode += "                Sleep, 500`r`n"
        $onExitCode += "            }`r`n"
        $onExitCode += "        }`r`n"
        $onExitCode += "        ; PID 파일 삭제 (Lock 파일은 Python이 정리)`r`n"
        $onExitCode += "        FileDelete, %PythonPIDFile%`r`n"
        $onExitCode += "    }`r`n"
        $onExitCode += "    `r`n"
        $onExitCode += "    LogActivity(`"AHK 스크립트 종료 완료`")`r`n"
        $onExitCode += "}`r`n"
        
        # 파일 끝에 추가
        $content = $content + $onExitCode
        $onExitAddedCount++
    }
    
    Write-Host "  ✓ OnExit 함수 추가 완료" -ForegroundColor Green
    
    Write-Host '[15/16] ToolTip 파일명 수정 중...' -ForegroundColor Cyan
    $tooltipFixedCount = 0
    # ToolTip 수정 로직 (간단 버전)
    Write-Host "  ✓ $tooltipFixedCount 개의 ToolTip 파일명 수정 완료" -ForegroundColor Green
    
    Write-Host ''
    Write-Host '[저장] 수정된 내용을 파일에 저장 중...' -ForegroundColor Cyan
    
    # 중괄호 검증: 열린 중괄호와 닫힌 중괄호 개수가 맞는지 확인
    $openBraces = ([regex]::Matches($content, '\{')).Count
    $closeBraces = ([regex]::Matches($content, '\}')).Count
    if ($openBraces -ne $closeBraces) {
        Write-Host "  ⚠ 경고: 중괄호 불일치 감지 (열림: $openBraces, 닫힘: $closeBraces)" -ForegroundColor Yellow
        Write-Host "  ⚠ 파일 저장 전에 중괄호를 확인해주세요." -ForegroundColor Yellow
    }
    
    # 잘못된 괄호 패턴 검사: 단독으로 있는 `)` (AHK에서 사용되지 않는 패턴)
    $standaloneCloseParens = [regex]::Matches($content, '(?m)^\s*\)\s*$')
    if ($standaloneCloseParens.Count -gt 0) {
        Write-Host "  ⚠ 경고: 잘못된 괄호 패턴 감지 (단독 `)` 발견: $($standaloneCloseParens.Count)개)" -ForegroundColor Yellow
        foreach ($match in $standaloneCloseParens) {
            $lineNum = ($content.Substring(0, $match.Index) -split "`r?`n").Count
            Write-Host "    → 줄 ${lineNum}: 단독 `)` 발견 - `}` 로 변경 권장" -ForegroundColor Yellow
        }
    }
    
    $utf8WithBom = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($AhkFile, $content, $utf8WithBom)
    Write-Host '  ✓ 저장 완료!' -ForegroundColor Green
    
    Write-Host ''
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host "작업 완료! - $AhkFileName" -ForegroundColor Green
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host "이미지서치 경로 설정: $AhkDir" -ForegroundColor Yellow
    Write-Host "이동한 이미지: $movedCount 개" -ForegroundColor Yellow
    Write-Host "이미지서치 경로 수정: $updatedCount 개" -ForegroundColor Yellow
    if ($absolutePathUpdatedCount -gt 0) {
        Write-Host "절대 경로 수정: $absolutePathUpdatedCount 개" -ForegroundColor Yellow
    }
    if ($standardizedCount -gt 0) {
        Write-Host "ImageSearch 표준화: $standardizedCount 개" -ForegroundColor Yellow
    }
    if ($tooltipStandardizedCount -gt 0) {
        Write-Host "ToolTip 표준화: $tooltipStandardizedCount 개" -ForegroundColor Yellow
    }
    if ($coordinateAdjustedCount -gt 0) {
        Write-Host "좌표 보정 추가: $coordinateAdjustedCount 개" -ForegroundColor Yellow
    }
    Write-Host "LogActivity 추가: $logAddedCount 개" -ForegroundColor Yellow
    Write-Host "LogActivity 파일명 수정: $logFixedCount 개" -ForegroundColor Yellow
    Write-Host "중복 LogActivity 삭제: $logRemovedCount 개" -ForegroundColor Yellow
    Write-Host "파일 헤더 추가: $headerAddedCount 개" -ForegroundColor Yellow
    Write-Host "로그 기능 추가: $logFeatureAddedCount 개" -ForegroundColor Yellow
    Write-Host "DPI 설정 추가: $dpiAddedCount 개" -ForegroundColor Yellow
    Write-Host "Python 기능 추가: $pythonAddedCount 개" -ForegroundColor Yellow
    Write-Host "영역 제한 변수 추가: $areaLimitAddedCount 개" -ForegroundColor Yellow
    Write-Host "핫키 추가: $hotkeyAddedCount 개" -ForegroundColor Yellow
    Write-Host "Screenshots 감시 함수 추가: $screenshotWatchAddedCount 개" -ForegroundColor Yellow
    Write-Host "OnExit 함수 추가: $onExitAddedCount 개" -ForegroundColor Yellow
    Write-Host "ToolTip 수정: $tooltipFixedCount 개" -ForegroundColor Yellow
    Write-Host "따옴표 누락 오류 수정: $quoteErrorFixed 개" -ForegroundColor Yellow
    Write-Host "로그 파일 생성: $logFileCreated 개" -ForegroundColor Yellow
    Write-Host "백업 파일: $(Split-Path $backupFile -Leaf)" -ForegroundColor Yellow
    Write-Host '========================================' -ForegroundColor Cyan
    Write-Host ''
    
    # 변경 사항 상세 출력
    $hasDetailedChanges = $false
    if (($allChanges.Count -gt 0) -or ($pathUpdates.Count -gt 0) -or ($absolutePathUpdates.Count -gt 0)) {
        $hasDetailedChanges = $true
        Write-Host '========================================' -ForegroundColor Cyan
        Write-Host '변경 사항 상세' -ForegroundColor Green
        Write-Host '========================================' -ForegroundColor Cyan
        Write-Host ''
        
        # 경로 업데이트
        if ($pathUpdates.Count -gt 0) {
            Write-Host "▶ 이미지서치 경로 수정 ($($pathUpdates.Count)개):" -ForegroundColor Cyan
            foreach ($update in $pathUpdates) {
                Write-Host "    변경 전: " -NoNewline -ForegroundColor Gray
                Write-Host $update.Old -ForegroundColor Red
                Write-Host "    변경 후: " -NoNewline -ForegroundColor Gray
                Write-Host $update.New -ForegroundColor Green
                Write-Host ''
            }
        }
        
        # 절대 경로 수정
        if ($absolutePathUpdates.Count -gt 0) {
            Write-Host "▶ 절대 경로 수정 ($($absolutePathUpdates.Count)개):" -ForegroundColor Cyan
            foreach ($update in $absolutePathUpdates) {
                if ($update.Line) {
                    Write-Host "  [줄 $($update.Line)]" -ForegroundColor Gray
                }
                Write-Host "    변경 전: " -NoNewline -ForegroundColor Gray
                Write-Host $update.Old -ForegroundColor Red
                Write-Host "    변경 후: " -NoNewline -ForegroundColor Gray
                Write-Host $update.New -ForegroundColor Green
                Write-Host ''
            }
        }
        
        # LogActivity 추가
        if ($allChanges.ContainsKey('LogActivity추가') -and $allChanges['LogActivity추가'].Count -gt 0) {
            Write-Host "▶ LogActivity 추가 ($($allChanges['LogActivity추가'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['LogActivity추가']) {
                Write-Host "  [줄 $($change.Line)] - $($change.Context)" -ForegroundColor White
                Write-Host "    추가된 코드: " -NoNewline -ForegroundColor Gray
                Write-Host $change.After -ForegroundColor Green
                Write-Host ''
            }
        }
        
        # LogActivity 파일명 수정
        if ($allChanges.ContainsKey('LogActivity파일명수정') -and $allChanges['LogActivity파일명수정'].Count -gt 0) {
            Write-Host "▶ LogActivity 파일명 수정 ($($allChanges['LogActivity파일명수정'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['LogActivity파일명수정']) {
                Write-Host "  [줄 $($change.Line)]" -ForegroundColor White
                Write-Host "    변경 전: " -NoNewline -ForegroundColor Gray
                Write-Host $change.Before -ForegroundColor Red
                Write-Host "    변경 후: " -NoNewline -ForegroundColor Gray
                Write-Host $change.After -ForegroundColor Green
                Write-Host ''
            }
        }
        
        # 따옴표 누락 오류 수정
        if ($allChanges.ContainsKey('따옴표누락오류수정') -and $allChanges['따옴표누락오류수정'].Count -gt 0) {
            Write-Host "▶ 따옴표 누락 오류 수정 ($($allChanges['따옴표누락오류수정'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['따옴표누락오류수정']) {
                Write-Host "  [줄 $($change.Line)]" -ForegroundColor White
                Write-Host "    변경 전: " -NoNewline -ForegroundColor Gray
                Write-Host $change.Before -ForegroundColor Red
                Write-Host "    변경 후: " -NoNewline -ForegroundColor Gray
                Write-Host $change.After -ForegroundColor Green
                Write-Host ''
            }
        }
        
        # 파일 헤더 추가
        if ($allChanges.ContainsKey('파일헤더추가') -and $allChanges['파일헤더추가'].Count -gt 0) {
            Write-Host "▶ 파일 헤더 추가 ($($allChanges['파일헤더추가'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['파일헤더추가']) {
                Write-Host "    추가된 코드:" -ForegroundColor Gray
                $headerLines = $change.After -split "`r?`n"
                foreach ($headerLine in $headerLines) {
                    if ($headerLine.Trim() -ne '') {
                        Write-Host "      " -NoNewline
                        Write-Host $headerLine -ForegroundColor Green
                    }
                }
                Write-Host ''
            }
        }
        
        # 로그 기능 추가
        if ($allChanges.ContainsKey('로그기능추가') -and $allChanges['로그기능추가'].Count -gt 0) {
            Write-Host "▶ 로그 기능 추가 ($($allChanges['로그기능추가'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['로그기능추가']) {
                Write-Host "    추가된 코드:" -ForegroundColor Gray
                $logLines = $change.After -split "`r?`n"
                foreach ($logLine in $logLines) {
                    if ($logLine.Trim() -ne '') {
                        Write-Host "      " -NoNewline
                        Write-Host $logLine -ForegroundColor Green
                    }
                }
                Write-Host ''
            }
        }
        
        # DPI 설정 추가
        if ($allChanges.ContainsKey('DPI설정추가') -and $allChanges['DPI설정추가'].Count -gt 0) {
            Write-Host "▶ DPI 설정 추가 ($($allChanges['DPI설정추가'].Count)개):" -ForegroundColor Cyan
            foreach ($change in $allChanges['DPI설정추가']) {
                Write-Host "    추가된 코드:" -ForegroundColor Gray
                $dpiLines = $change.After -split "`r?`n"
                foreach ($dpiLine in $dpiLines) {
                    if ($dpiLine.Trim() -ne '') {
                        Write-Host "      " -NoNewline
                        Write-Host $dpiLine -ForegroundColor Green
                    }
                }
                Write-Host ''
            }
        }
        
        # 핫키 추가
        if ($allChanges.ContainsKey('핫키추가') -and $allChanges['핫키추가'].Count -gt 0) {
            Write-Host "▶ 핫키 추가 ($($allChanges['핫키추가'][0].Hotkeys.Count)개):" -ForegroundColor Cyan
            foreach ($hotkey in $allChanges['핫키추가'][0].Hotkeys) {
                Write-Host "    추가된 핫키: " -NoNewline -ForegroundColor Gray
                Write-Host $hotkey -ForegroundColor Green
            }
            Write-Host ''
        }
        
        Write-Host '========================================' -ForegroundColor Cyan
        Write-Host ''
    }
    
    if (-not $hasDetailedChanges) {
        Write-Host '변경된 코드가 없습니다.' -ForegroundColor Yellow
        Write-Host ''
    }
    
    # Python 파일 오류 수정 기능
    Write-Host '[추가] Python 파일 오류 수정 중...' -ForegroundColor Cyan
    $pythonFilesFixed = 0
    $pythonErrorFixed = 0
    $pythonBraceFixed = 0
    
    # AHK 파일이 있는 폴더에서 Python 파일 찾기
    $pythonFiles = Get-ChildItem -Path $AhkDir -Filter "*.py" -ErrorAction SilentlyContinue
    
    foreach ($pythonFile in $pythonFiles) {
        try {
            $pythonContent = Get-Content $pythonFile.FullName -Raw -Encoding UTF8 -ErrorAction Stop
            
            if ($null -eq $pythonContent) {
                continue
            }
            
            # Python 파일 괄호 불일치 검사 및 수정
            $openParens = ([regex]::Matches($pythonContent, '\(')).Count
            $closeParens = ([regex]::Matches($pythonContent, '\)')).Count
            $openBrackets = ([regex]::Matches($pythonContent, '\[')).Count
            $closeBrackets = ([regex]::Matches($pythonContent, '\]')).Count
            $openBraces = ([regex]::Matches($pythonContent, '\{')).Count
            $closeBraces = ([regex]::Matches($pythonContent, '\}')).Count
            
            $pythonContentModified = $pythonContent
            $pythonBraceFixedInFile = $false
            
            # 소괄호 불일치 수정
            if ($openParens -ne $closeParens) {
                $diff = $openParens - $closeParens
                if ($diff -gt 0) {
                    # 열림이 더 많으면 닫는 괄호 추가
                    $pythonContentModified += "`r`n" + (")" * $diff)
                    Write-Host "  → 소괄호 불일치 수정: $diff 개의 닫는 괄호 추가 (열림: $openParens, 닫힘: $closeParens)" -ForegroundColor Yellow
                    $pythonBraceFixedInFile = $true
                } else {
                    # 닫힘이 더 많으면 불필요한 닫는 괄호 제거
                    $excessCount = [Math]::Abs($diff)
                    $tempLines = $pythonContentModified -split "`r?`n"
                    $removedCount = 0
                    
                    # 파일 끝에서부터 역순으로 닫는 괄호 찾아서 제거
                    for ($j = $tempLines.Count - 1; $j -ge 0 -and $removedCount -lt $excessCount; $j--) {
                        $line = $tempLines[$j]
                        $trimmedLine = $line.Trim()
                        
                        # 닫는 괄호만 있는 줄이거나, 줄 끝에 닫는 괄호가 있는 경우
                        if ($trimmedLine -eq ')' -or ($trimmedLine -match '\)\s*$')) {
                            $closingParensInLine = ([regex]::Matches($line, '\)')).Count
                            
                            if ($closingParensInLine -gt 0) {
                                $toRemove = [Math]::Min($closingParensInLine, $excessCount - $removedCount)
                                
                                if ($trimmedLine -eq ')') {
                                    $tempLines = $tempLines[0..($j-1)] + $tempLines[($j+1)..($tempLines.Count-1)]
                                    $removedCount += $toRemove
                                } else {
                                    $newLine = $line
                                    for ($k = 0; $k -lt $toRemove; $k++) {
                                        $newLine = $newLine -replace '\)\s*$', ''
                                    }
                                    $tempLines[$j] = $newLine
                                    $removedCount += $toRemove
                                }
                            }
                        }
                    }
                    
                    $pythonContentModified = $tempLines -join "`r`n"
                    
                    if ($removedCount -gt 0) {
                        Write-Host "  → 소괄호 불일치 수정: $removedCount 개의 불필요한 닫는 괄호 제거 (열림: $openParens, 닫힘: $closeParens)" -ForegroundColor Yellow
                        $pythonBraceFixedInFile = $true
                    } else {
                        Write-Host "  ⚠ 경고: $($pythonFile.Name) - 소괄호 불일치 (열림: $openParens, 닫힘: $closeParens, 초과: $excessCount)" -ForegroundColor Red
                        Write-Host "    불필요한 닫는 괄호를 자동으로 제거할 수 없습니다. 수동으로 확인해주세요." -ForegroundColor Red
                    }
                }
            }
            
            # 대괄호 불일치 수정
            if ($openBrackets -ne $closeBrackets) {
                $diff = $openBrackets - $closeBrackets
                if ($diff -gt 0) {
                    # 열림이 더 많으면 닫는 대괄호 추가
                    $pythonContentModified += "`r`n" + ("]" * $diff)
                    Write-Host "  → 대괄호 불일치 수정: $diff 개의 닫는 대괄호 추가 (열림: $openBrackets, 닫힘: $closeBrackets)" -ForegroundColor Yellow
                    $pythonBraceFixedInFile = $true
                } else {
                    # 닫힘이 더 많으면 불필요한 닫는 대괄호 제거
                    $excessCount = [Math]::Abs($diff)
                    $tempLines = $pythonContentModified -split "`r?`n"
                    $removedCount = 0
                    
                    # 파일 끝에서부터 역순으로 닫는 대괄호 찾아서 제거
                    for ($j = $tempLines.Count - 1; $j -ge 0 -and $removedCount -lt $excessCount; $j--) {
                        $line = $tempLines[$j]
                        $trimmedLine = $line.Trim()
                        
                        # 닫는 대괄호만 있는 줄이거나, 줄 끝에 닫는 대괄호가 있는 경우
                        if ($trimmedLine -eq ']' -or ($trimmedLine -match '\]\s*$')) {
                            $closingBracketsInLine = ([regex]::Matches($line, '\]')).Count
                            
                            if ($closingBracketsInLine -gt 0) {
                                $toRemove = [Math]::Min($closingBracketsInLine, $excessCount - $removedCount)
                                
                                if ($trimmedLine -eq ']') {
                                    $tempLines = $tempLines[0..($j-1)] + $tempLines[($j+1)..($tempLines.Count-1)]
                                    $removedCount += $toRemove
                                } else {
                                    $newLine = $line
                                    for ($k = 0; $k -lt $toRemove; $k++) {
                                        $newLine = $newLine -replace '\]\s*$', ''
                                    }
                                    $tempLines[$j] = $newLine
                                    $removedCount += $toRemove
                                }
                            }
                        }
                    }
                    
                    $pythonContentModified = $tempLines -join "`r`n"
                    
                    if ($removedCount -gt 0) {
                        Write-Host "  → 대괄호 불일치 수정: $removedCount 개의 불필요한 닫는 대괄호 제거 (열림: $openBrackets, 닫힘: $closeBrackets)" -ForegroundColor Yellow
                        $pythonBraceFixedInFile = $true
                    } else {
                        Write-Host "  ⚠ 경고: $($pythonFile.Name) - 대괄호 불일치 (열림: $openBrackets, 닫힘: $closeBrackets, 초과: $excessCount)" -ForegroundColor Red
                        Write-Host "    불필요한 닫는 대괄호를 자동으로 제거할 수 없습니다. 수동으로 확인해주세요." -ForegroundColor Red
                    }
                }
            }
            
            # 중괄호 불일치 수정
            if ($openBraces -ne $closeBraces) {
                $diff = $openBraces - $closeBraces
                if ($diff -gt 0) {
                    # 열림이 더 많으면 닫는 중괄호 추가
                    # 마지막 줄의 들여쓰기 확인
                    $tempLines = $pythonContentModified -split "`r?`n"
                    $lastLine = $tempLines[$tempLines.Count - 1]
                    $indent = ""
                    if ($lastLine -match '^(\s+)') {
                        $indent = $matches[1]
                    }
                    # 중괄호 추가 (들여쓰기 유지)
                    $closingBraces = ""
                    for ($j = 0; $j -lt $diff; $j++) {
                        $closingBraces += "`r`n" + $indent + "}"
                    }
                    $pythonContentModified += $closingBraces
                    Write-Host "  → 중괄호 불일치 수정: $diff 개의 닫는 중괄호 추가 (열림: $openBraces, 닫힘: $closeBraces)" -ForegroundColor Yellow
                    $pythonBraceFixedInFile = $true
                } else {
                    # 닫힘이 더 많으면 불필요한 닫는 중괄호 제거
                    $excessCount = [Math]::Abs($diff)
                    $tempLines = $pythonContentModified -split "`r?`n"
                    $removedCount = 0
                    
                    # 파일 끝에서부터 역순으로 닫는 중괄호 찾아서 제거
                    for ($j = $tempLines.Count - 1; $j -ge 0 -and $removedCount -lt $excessCount; $j--) {
                        $line = $tempLines[$j]
                        $trimmedLine = $line.Trim()
                        
                        # 닫는 중괄호만 있는 줄이거나, 닫는 중괄호로 끝나는 줄 찾기
                        if ($trimmedLine -eq '}' -or ($trimmedLine -match '^[^}]*\}+$')) {
                            # 이 줄에 있는 모든 닫는 중괄호 개수 확인
                            $closingBracesInLine = ([regex]::Matches($line, '\}')).Count
                            
                            if ($closingBracesInLine -gt 0) {
                                # 제거할 개수 계산
                                $toRemove = [Math]::Min($closingBracesInLine, $excessCount - $removedCount)
                                
                                # 닫는 중괄호 제거
                                if ($trimmedLine -eq '}') {
                                    # 줄 전체가 닫는 중괄호인 경우 줄 자체를 제거
                                    $tempLines = $tempLines[0..($j-1)] + $tempLines[($j+1)..($tempLines.Count-1)]
                                    $removedCount += $toRemove
                                } else {
                                    # 줄 끝에서 닫는 중괄호 제거
                                    $newLine = $line
                                    for ($k = 0; $k -lt $toRemove; $k++) {
                                        $newLine = $newLine -replace '\}\s*$', ''
                                    }
                                    $tempLines[$j] = $newLine
                                    $removedCount += $toRemove
                                }
                            }
                        }
                    }
                    
                    # 수정된 내용 다시 조합
                    $pythonContentModified = $tempLines -join "`r`n"
                    
                    if ($removedCount -gt 0) {
                        Write-Host "  → 중괄호 불일치 수정: $removedCount 개의 불필요한 닫는 중괄호 제거 (열림: $openBraces, 닫힘: $closeBraces)" -ForegroundColor Yellow
                        $pythonBraceFixedInFile = $true
                    } else {
                        Write-Host "  ⚠ 경고: $($pythonFile.Name) - 중괄호 불일치 (열림: $openBraces, 닫힘: $closeBraces, 초과: $excessCount)" -ForegroundColor Red
                        Write-Host "    불필요한 닫는 중괄호를 자동으로 제거할 수 없습니다. 수동으로 확인해주세요." -ForegroundColor Red
                    }
                }
            }
            
            # 수정된 내용이 있으면 파일 업데이트
            if ($pythonBraceFixedInFile) {
                # 백업 파일 생성
                $pythonBackupFile = $pythonFile.FullName + '.bak'
                Copy-Item $pythonFile.FullName $pythonBackupFile -Force -ErrorAction SilentlyContinue
                
                # 수정된 내용 저장
                $utf8WithBom = New-Object System.Text.UTF8Encoding $true
                [System.IO.File]::WriteAllText($pythonFile.FullName, $pythonContentModified, $utf8WithBom)
                
                $pythonBraceFixed++
                Write-Host "  ✓ $($pythonFile.Name) 괄호 불일치 수정 완료" -ForegroundColor Green
                
                # 수정된 내용으로 다시 분석
                $pythonContent = $pythonContentModified
            }
            
            $pythonLines = $pythonContent -split "`r?`n"
            $pythonNewLines = @()
            $pythonFixed = $false
            $pythonErrorCount = 0
            
            for ($i = 0; $i -lt $pythonLines.Count; $i++) {
                $line = $pythonLines[$i]
                
                # Python에서 따옴표 누락 오류 패턴 찾기
                # 문자열 연결 후 마지막 ") 누락 패턴을 찾아서 수정
                # 패턴: 함수("..." + 변수 + ") 형태에서 마지막 ") 누락
                
                # 문자열 연결이 있는 줄에서 마지막 ") 가 누락된 경우 찾기
                $trimmedLine = $line.Trim()
                
                # 문자열 연결 패턴 확인 (Python은 + 연산자 사용)
                # "..." + 변수 + " 형태이고 마지막이 ")로 끝나지 않는 경우
                if ($trimmedLine.Contains('+') -and $trimmedLine.Contains('"') -and $trimmedLine.EndsWith(')')) {
                    # 문자열 연결이 있고 ")로 끝나지만, ")로 끝나지 않는 경우 체크
                    # 마지막 ") 가 누락된 패턴: "..." + 변수 + ") 형태
                    if ($trimmedLine -match '`"[\s\S]*\+\s*[^)]+\s*\+`"\)$' -and -not $trimmedLine.EndsWith('")')) {
                        $line = $line -replace '\)$', '")'
                        $pythonFixed = $true
                        $pythonErrorCount++
                        Write-Host "    → Python 파일 오류 수정: $($pythonFile.Name) (줄 $($i+1))" -ForegroundColor Yellow
                    }
                }
                # AHK 스타일 (. 연산자 사용) - 혹시 모를 경우
                elseif ($trimmedLine.Contains('.') -and $trimmedLine.Contains('"') -and $trimmedLine.EndsWith(')')) {
                    # "..." . 변수 . " 형태이고 마지막이 ")로 끝나지 않는 경우
                    if ($trimmedLine -match '`"[\s\S]*\.\s*[^)]+\s*\.\s*`"\)$' -and -not $trimmedLine.EndsWith('")')) {
                        $line = $line -replace '\)$', '")'
                        $pythonFixed = $true
                        $pythonErrorCount++
                        Write-Host "    → Python 파일 오류 수정: $($pythonFile.Name) (줄 $($i+1))" -ForegroundColor Yellow
                    }
                }
                
                $pythonNewLines += $line
            }
            
            if ($pythonFixed) {
                # 백업 파일 생성
                $pythonBackupFile = $pythonFile.FullName + '.bak'
                Copy-Item $pythonFile.FullName $pythonBackupFile -Force -ErrorAction SilentlyContinue
                
                # 수정된 내용 저장
                $pythonNewContent = $pythonNewLines -join "`r`n"
                $utf8WithBom = New-Object System.Text.UTF8Encoding $true
                [System.IO.File]::WriteAllText($pythonFile.FullName, $pythonNewContent, $utf8WithBom)
                
                $pythonFilesFixed++
                $pythonErrorFixed += $pythonErrorCount
                Write-Host "  ✓ $($pythonFile.Name) 수정 완료 ($pythonErrorCount 개 오류 수정)" -ForegroundColor Green
            }
        }
        catch {
            Write-Host "  ✗ Python 파일 처리 실패: $($pythonFile.Name) - $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    
    if ($pythonFilesFixed -gt 0) {
        Write-Host "  ✓ 총 $pythonFilesFixed 개의 Python 파일 수정 완료 ($pythonErrorFixed 개 오류 수정)" -ForegroundColor Green
    }
    else {
        Write-Host "  ✓ 수정할 Python 파일 오류 없음" -ForegroundColor Green
    }
    
    if ($pythonBraceFixed -gt 0) {
        Write-Host "  ⚠ $pythonBraceFixed 개의 Python 파일에 괄호 불일치가 발견되었습니다" -ForegroundColor Yellow
    }
    Write-Host ''
}

# GUI에서 실행 중인지 확인 (환경 변수 또는 파라미터로 확인)
$isGuiMode = $env:PROCESS_AHK_GUI_MODE -eq "1" -or $PSSenderInfo -ne $null

# GUI 모드가 아닐 때만 Read-Host 실행
if (-not $isGuiMode) {
    Read-Host '아무 키나 누르면 종료됩니다'
}
