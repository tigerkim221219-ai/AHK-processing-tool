#NoEnv  ; Recommended for performance and compatibility with future AutoHotkey releases.
; #Warn  ; Enable warnings to assist with detecting common errors.
SendMode Input  ; Recommended for new scripts due to its superior speed and reliability.
SetWorkingDir %A_ScriptDir%  ; Ensures a consistent working directory.

; 로그 파일 경로 설정 (자동 주입)
LogFile := "%A_ScriptDir%\하나머니_UTF8_BOM_log.txt"

; 로그 함수 (자동 주입)
LogActivity(Message) {
    global LogFile
    FormatTime, TimeStr, , HH:mm:ss
    FileAppend, [%TimeStr%] %Message%`n, %LogFile%, UTF-8
}

; 시작 로그 (자동 주입)
LogActivity("AHK 스크립트 시작됨")



; ===================================================
; ★ DPI 인식 설정 (화면 배율 문제 해결) ★
; ===================================================
DllCall("SetProcessDPIAware")  ; DPI 인식 설정으로 화면 배율 문제 해결

; ===================================================
; ★ 자동 이미지 감시 및 코드 삽입 기능 초기화 ★
; ===================================================
; 기존 console_autoinsert_auto.py 파일을 사용하여 자동으로 새 이미지 처리
; 스크립트 시작 시 자동으로 백그라운드 감시 시작

; Python 스크립트 경로 (기존 파일 사용)
PythonScriptPath := A_ScriptDir . "\console_autoinsert_auto.py"

; Python 스크립트 확인
IfNotExist, %PythonScriptPath%
{
    ToolTip, 오류: console_autoinsert_auto.py 파일을 찾을 수 없습니다.`n`n기존 console_autoinsert_auto.py 파일이 필요합니다.
    Sleep, 5000
    ToolTip
    ExitApp
}

; 백그라운드에서 Python 스크립트 실행 (감시 시작)
; Python 스크립트는 현재 AHK 파일 경로를 인자로 받음
Run, python "%PythonScriptPath%" "%A_ScriptFullPath%",, Hide

; Screenshots 폴더 감시 시작
ScreenshotsFolder := "C:\Users\lhs32\Pictures\Screenshots"
SetTimer, CheckScreenshotsFolder, 2000

; Screenshots 폴더의 이전 파일 목록 초기화
PrevScreenshotsFiles := ""

; ===================================================
; ★ 모든 ImageSearch를 화면 오른쪽 절반으로 제한하는 전역 변수 선언 ★
; ===================================================
CoordMode, Pixel, Screen
CoordMode, Mouse, Screen

; X1: 화면 너비의 절반부터 시작 (오른쪽 절반)
; 정수 변환: / 대신 // 사용 또는 Round() 사용
SearchX1 := Round(A_ScreenWidth / 2)
; Y1: 화면 가장 위
SearchY1 := 0 
; X2: 화면 가장 오른쪽 끝
SearchX2 := A_ScreenWidth 
; Y2: 화면 가장 아래쪽 끝
SearchY2 := A_ScreenHeight
; ===================================================

; -------------------------------------------------
; ★ 핫키 정의
; -------------------------------------------------

`::
    Send, ^!2
return

,::
    CoordMode, Mouse, Screen
    MouseGetPos, xpos, ypos
    clipboard := xpos ", " ypos
    sleep , 100
    send , ^v 
return

.::^v

MButton::
ExitApp
return

XButton2::
RELOAD
return

XButton1::
Loop
{
    sleep, 100
    send , {F1}
    sleep, 100
}
return

;F3캡쳐이미지업로드
;F4제출하기
;F5클릭후간단으로

F1:: 
; F1 시작 시 vX, vY 초기화 (안정성 향상)
vX := 0
vY := 0
ToolTip ; ToolTip을 여기서 미리 비활성화하여 혹시 남아있는 ToolTip 제거

; ImageSearch 영역: SearchX1, SearchY1, SearchX2, SearchY2 (오른쪽 절반)
LogActivity("참여하기.png")
ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2, *70 C:\Users\lhs32\Desktop\AHK_처리_도구\참여하기.png
if ErrorLevel = 0
{
    ToolTip, 이미지 찾음 : 참여하기.png, %A_ScreenWidth% - 200, 10
    Sleep, 500
    vX := vX + 10
    vY := vY + 10
    MouseClick, Left, %vX%, %vY%
    sleep, 1000
    ToolTip
    return
}

    LogActivity("참여하기.png 발헬")
; ImageSearch 영역: SearchX1, SearchY1, SearchX2, SearchY2 (오른쪽 절반)
LogActivity("이미지 검고 시걸: 라이브커머스.png")
ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2, *70 C:\Users\lhs32\Desktop\AHK_처리_도구\라이브커머스.png
if ErrorLevel = 0
{
    ToolTip, 이미지 찾음 : 라이브커머스.png, %A_ScreenWidth% - 200, 10
    Sleep, 500
    vX := vX + 10
    vY := vY + 10
    MouseClick, Left, %vX%, %vY%
    sleep, 1000
    ToolTip
    return
}

    LogActivity("라이브커머스.png 발헬")
; ImageSearch 영역: SearchX1, SearchY1, SearchX2, SearchY2 (오른쪽 절반)
LogActivity("이미지 검고 시걸: 스크린샷 2025-11-01 220327.png")
ImageSearch, vX, vY, SearchX1, SearchY1, SearchX2, SearchY2, *70 C:\Users\lhs32\Desktop\AHK_처리_도구\스크린샷 2025-11-01 220327.png
if ErrorLevel = 0
{
    ToolTip, 이미지 찾음 : 220327.png, %A_ScreenWidth% - 200, 10
    Sleep, 500
    vX := vX + 10
    vY := vY + 10
    MouseClick, Left, %vX%, %vY%
    sleep, 1000
    ToolTip
    return
}
    LogActivity("스크린샷 2025-11-01 220327.png 발헬")


; 여기에 ImageSearch 코드가 자동으로 추가됩니다
; Python 스크립트가 새 이미지를 감지하면 자동으로 여기에 코드가 삽입됩니다


return

F2:: 
; F2 핫키
return

;스샷하고간단으로
F5::
{ 
vX := vX + 10
vY := vY + 10
MouseClick, Left, %vx%,%vy%
sleep , 2000
CoordMode , Mouse, screen
Click, left,    1877, 351
sleep , 2000
CoordMode , Mouse, screen
Click, left, 1822, 402
sleep , 2000
CoordMode , Mouse, screen
Click, left,     1692, 1005
sleep , 2000
CoordMode , Mouse, screen
Click, left,     1510, 272
sleep , 2000
send , {F3}
sleep , 2000
ToolTip ; ToolTip 비활성화 추가
sleep , 2000
return
}
return

; ===================================================
; ★ 자동 이미지 감시 함수들 ★
; ===================================================

; Screenshots 폴더 감시 함수
CheckScreenshotsFolder:
{
    global PrevScreenshotsFiles, ScreenshotsFolder
    
    ; Screenshots 폴더가 없으면 종료
    IfNotExist, %ScreenshotsFolder%
        return
    
    ; 현재 PNG 파일 목록 가져오기
    CurrentFiles := ""
    FileList := ""
    
    ; PNG 파일만 찾기
    Loop, Files, %ScreenshotsFolder%\*.png
    {
        ; 파일명, 크기, 수정 시간을 조합하여 고유 식별자 생성
        FileGetSize, FileSize, %A_LoopFileFullPath%
        FileGetTime, FileTime, %A_LoopFileFullPath%, M
        FileInfo := A_LoopFileName . "|" . FileSize . "|" . FileTime
        CurrentFiles .= FileInfo . "`n"
    }
    
    ; 이전 파일 목록과 비교하여 새 파일 찾기
    if (PrevScreenshotsFiles != "" and CurrentFiles != "")
    {
        Loop, Parse, CurrentFiles, `n
        {
            if (A_LoopField = "")
                continue
            
            ; 이전 파일 목록에 없으면 새 파일
            if (InStr(PrevScreenshotsFiles, A_LoopField) = 0)
            {
                ; 파일 정보 파싱
                StringSplit, FileInfoParts, A_LoopField, |
                OriginalFileName := FileInfoParts1
                
                SourcePath := ScreenshotsFolder . "\" . OriginalFileName  ; 원본 파일명
                
                ; InputBox로 사용자에게 파일명 물어보기
                InputBox, UserFileName, 파일명 입력, 
                (
새 스크린샷이 감지되었습니다.
저장할 파일명을 입력하세요 (예: 간단시작.png)

원본: %OriginalFileName%
                ), , 450, 180
                
                ; 취소하거나 빈 값이면 스킵
                if (ErrorLevel or UserFileName = "")
                {
                    ToolTip, 파일 이동 취소됨, %A_ScreenWidth% - 200, 10
                    Sleep, 1000
                    ToolTip
                    continue
                }
                
                ; 확장자가 없으면 .png 추가
                if (!InStr(UserFileName, "."))
                    UserFileName .= ".png"
                
                DestPath := A_ScriptDir . "\" . UserFileName  ; 사용자가 입력한 파일명
                
                ; 파일 이동 (사용자가 지정한 이름으로)
                FileMove, %SourcePath%, %DestPath%, 1
                
                if ErrorLevel = 0
                {
                    ; 이동 성공 - Python 스크립트가 새 파일을 감지하여 처리
                    ; 약간의 지연 후 Python이 파일을 처리할 수 있도록 대기
                    Sleep, 500
                    
                    ; Python 스크립트가 자동으로 감지하여 코드 삽입
                    ToolTip, 이미지 이동 완료: %UserFileName%, %A_ScreenWidth% - 200, 10
                    Sleep, 1000
                    ToolTip
                }
                else
                {
                    ToolTip, 파일 이동 실패, %A_ScreenWidth% - 200, 10
                    Sleep, 2000
                    ToolTip
                }
            }
        }
    }
    
    ; 현재 파일 목록을 이전 파일 목록으로 저장
    PrevScreenshotsFiles := CurrentFiles
}
return

; 주의: Python 스크립트(console_autoinsert_auto.py)가 백그라운드에서 직접 감시합니다.

; ===================================================
; ★ AHK 종료 시 Python 프로세스 종료 ★
; ===================================================
OnExit("ExitFunc")

ExitFunc(ExitReason, ExitCode)
{
    global PythonProcessPID, PythonPIDFile
    
    LogActivity("AHK 스크립트 종료 시작 (사유: " . ExitReason . "")
    
    ; Python 프로세스 종료 (간단하게 PID로만 종료)
    ; Python이 자신의 Lock 파일을 정리하므로 복잡한 로직 불필요
    if PythonProcessPID > 0
    {
        Process, Exist, %PythonProcessPID%
        if ErrorLevel = %PythonProcessPID%
        {
            LogActivity("Python 프로세스 종료 시도 (PID: " . PythonProcessPID . ")")
            Process, Close, %PythonProcessPID%
            Sleep, 500
        }
    }
    
    ; PID 파일에서도 확인
    IfExist, %PythonPIDFile%
    {
        FileRead, OldPID, %PythonPIDFile%
        OldPID := Trim(OldPID)
        if (OldPID != "" and OldPID != PythonProcessPID)
        {
            Process, Exist, %OldPID%
            if ErrorLevel = %OldPID%
            {
                LogActivity("Python 프로세스 종료 시도 (PID 파일에서 읽음: " . OldPID . ")")
                Process, Close, %OldPID%
                Sleep, 500
            }
        }
        ; PID 파일 삭제 (Lock 파일은 Python이 정리)
        FileDelete, %PythonPIDFile%
    }
    
    LogActivity("AHK 스크립트 종료 완료")
}
