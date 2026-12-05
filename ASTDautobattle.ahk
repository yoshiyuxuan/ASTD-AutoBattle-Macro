#Requires AutoHotkey v2.0
#SingleInstance Force

CoordMode "Pixel", "Screen"
CoordMode "Mouse", "Screen"
SendMode "Event"

; Screen coordinates and templates come from a 1920 × 1080 capture.
settings := {
    gameWindow: "ahk_exe RobloxPlayerBeta.exe",
    autoBattle: [360, 852],
    regular: [874, 160],
    extreme: [1022, 160],
    gameStart: [946, 285],
    confirm: [1074, 582],
    confirmGreen: [1000, 600],
    cancelGray: [760, 565],
    speed: [264, 972],
    speedColor: 0xB2FF23,
    speedColorTolerance: 20,
    wave: [913, 69],
    waveColor: 0xE89E1D,
    completion: [937, 520],
    completionColor: 0x008EFE,
    replay: [992, 764],
    pollMs: 500,
    beforeAutoBattleMs: 700,
    beforeConfirmMs: 2000,
    confirmRetryMs: 900,
    confirmAttempts: 3,
    beforeStartMs: 2000,
    beforeResultMs: 2000,
    resultAttemptsPerPass: 3,
    resultRetryMs: 350,
    setupHoldMs: 250,
    dialogHoldMs: 500,
    speedHoldMs: 80,
    betweenSpeedClicksMs: 250,
    afterSpeedClicksMs: 500
}

imageDir := A_ScriptDir "\images\"
templates := {
    autoBattle: "*12 *TransFF00FF " imageDir "auto_battle_label.png",
    confirm: "*35 " imageDir "autoplay_prompt.png",
    confirmLeft: "*35 " imageDir "autoplay_prompt_left.png",
    confirmRight: "*35 " imageDir "autoplay_prompt_right.png",
    gameStart: "*40 " imageDir "game_start.png",
    playNext: "*TransFF00FF *40 " imageDir "play_next_edges.png",
    replay: "*40 " imageDir "replay_label.png"
}

; Keep each match's progress across Stop/Start. A result begins the next cycle.
state := {
    running: false,
    busy: false,
    runNumber: 0,
    mouseDown: false,
    autoRecheck: false,
    resultsVisible: false,
    matchStarted: false,
    difficultyVoted: false,
    startClicked: false,
    autoBattleHandled: false,
    confirmPending: false,
    confirmAttempts: 0,
    confirmNextAt: 0,
    resultClicks: 0
}

for name, template in templates.OwnProps() {
    path := SubStr(template, InStr(template, imageDir))
    if !FileExist(path) {
        MsgBox("Keep the images folder next to ASTDautobattle.ahk." Chr(10)
            "Missing image: " path, "ASTD Auto Battle", "Iconx")
        ExitApp 1
    }
}

mainGui := Gui("+AlwaysOnTop", "ASTD Auto Battle")
mainGui.SetFont("s10", "Segoe UI")
programLabel := mainGui.AddText("w250 Center cRed", "Program: OFF")
autoBattleLabel := mainGui.AddText("w250 Center", "Auto Battle: UNKNOWN")
speedLabel := mainGui.AddText("w250 Center", "3x Speed: UNKNOWN")

mainGui.AddText("w250 Center", "Difficulty")
difficultyChoice := mainGui.AddDropDownList("w250 Choose1", ["Regular", "Extreme"])
mainGui.AddText("w250 Center", "After the match")
resultChoice := mainGui.AddDropDownList("w250 Choose1", ["Play Next", "Replay"])
manageSpeed := mainGui.AddCheckBox("w250 Checked", "Automatically set 3x speed")
manageSpeed.OnEvent("Click", (*) => SetSpeedStatus(manageSpeed.Value ? "UNKNOWN" : "UNCHECKED"))

startButton := mainGui.AddButton("w115 h35", "Start (F1)")
stopButton := mainGui.AddButton("x+20 w115 h35", "Stop (F2)")
startButton.OnEvent("Click", StartProgram)
stopButton.OnEvent("Click", StopProgram)
mainGui.OnEvent("Close", (*) => ExitApp())
OnExit((*) => ReleaseGameClick())

; Keep the controls clear of the in-game dialogs.
MonitorGetWorkArea(MonitorGetPrimary(), &workLeft, &workTop)
mainGui.Show("x" (workLeft + 12) " y" (workTop + 12) " w275")

F1::StartProgram()
F2::StopProgram()
F3::CopyMousePixel()

StartProgram(*) {
    global state, settings, programLabel
    state.autoRecheck := true
    if state.running {
        return
    }

    state.runNumber += 1
    state.resultClicks := 0
    state.running := true
    programLabel.Text := "Program: ON"
    programLabel.SetFont("cGreen")
    SetTimer AutoLoop, settings.pollMs
}

StopProgram(*) {
    global state, programLabel, manageSpeed
    state.running := false
    SetTimer AutoLoop, 0
    ReleaseGameClick()

    programLabel.Text := "Program: OFF"
    programLabel.SetFont("cRed")
    SetAutoStatus("UNKNOWN")
    SetSpeedStatus(manageSpeed.Value ? "UNKNOWN" : "UNCHECKED")
}

AutoLoop() {
    global settings, state, manageSpeed
    if !state.running || state.busy {
        return
    }

    gameWindow := WinActive(settings.gameWindow)
    if !gameWindow {
        SetAutoStatus("WAITING FOR ROBLOX")
        SetSpeedStatus(manageSpeed.Value ? "UNKNOWN" : "UNCHECKED")
        return
    }

    tick := {runNumber: state.runNumber, window: gameWindow}
    state.busy := true
    try {
        RunAutoBattle(tick)
    } catch Error as err {
        StopProgram()
        MsgBox("The macro stopped after an error." Chr(10) err.Message, "ASTD Auto Battle", "Iconx")
    } finally {
        state.busy := false
    }
}

CanRun(tick) {
    global state
    return state.running && state.runNumber = tick.runNumber && WinActive("ahk_id " tick.window)
}

RunAutoBattle(tick) {
    global state, settings
    if !CanRun(tick) || HandleResults(tick) {
        return
    }

    LockMatchSetup()
    if state.autoRecheck && state.confirmPending && state.confirmAttempts >= settings.confirmAttempts {
        state.confirmPending := false
    }
    if state.autoRecheck && !state.confirmPending {
        state.autoRecheck := false
        state.autoBattleHandled := false
        SetAutoStatus("UNKNOWN")
    }
    if HandleAutoPlayConfirm(tick) || !CanRun(tick) {
        return
    }

    if !state.autoBattleHandled {
        autoBattle := GetAutoBattleState()
        SetAutoStatus(autoBattle)
        if autoBattle = "OFF" {
            EnableAutoBattle(tick)
            return
        }
        if autoBattle = "ON" {
            state.autoBattleHandled := true
        } else if !state.matchStarted {
            return
        }
    } else {
        SetAutoStatus("ON")
    }

    VoteForDifficulty(tick)
    if !CanRun(tick) {
        return
    }
    if !state.matchStarted && FindGameStart(&x, &y) && GetAutoBattleState() = "ON" {
        TryStartMatch(tick)
        return
    }
    TrySetSpeed(tick)
}

HandleResults(tick) {
    global state, settings, resultChoice, templates, manageSpeed
    action := resultChoice.Text
    nextVisible := SearchScreen(templates.playNext, &nextX, &nextY)
    replayVisible := action = "Replay" && FindReplay(&replayX, &replayY)

    if !nextVisible && !replayVisible && PixelGetColor(settings.completion*) != settings.completionColor {
        state.resultsVisible := false
        return false
    }
    if !state.resultsVisible {
        state.resultsVisible := true
        state.matchStarted := false
        state.difficultyVoted := false
        state.startClicked := false
        state.autoBattleHandled := false
        state.confirmPending := false
        state.confirmAttempts := 0
        state.resultClicks := 0
    }

    SetAutoStatus("WAITING FOR NEXT GAME")
    SetSpeedStatus(manageSpeed.Value ? "UNKNOWN" : "UNCHECKED")
    if replayVisible {
        TryResultButton(tick, action, replayX, replayY)
    } else if action = "Play Next" && nextVisible {
        TryResultButton(tick, action, nextX, nextY)
    }
    return true
}

LockMatchSetup() {
    global settings, state
    if !state.matchStarted && PixelGetColor(settings.wave*) = settings.waveColor {
        state.matchStarted := true
    }
    return state.matchStarted
}

VoteForDifficulty(tick) {
    global settings, state, difficultyChoice
    if state.difficultyVoted || !CanRun(tick) || LockMatchSetup() {
        return
    }
    vote := difficultyChoice.Text = "Extreme" ? settings.extreme : settings.regular
    state.difficultyVoted := GameClick(tick, vote[1], vote[2], settings.setupHoldMs)
}

EnableAutoBattle(tick) {
    global settings, state
    VoteForDifficulty(tick)
    if !CanRun(tick) {
        return
    }

    SetAutoStatus("WAITING TO CLICK AUTO")
    Sleep settings.beforeAutoBattleMs
    if !CanRun(tick) {
        return
    }
    LockMatchSetup()
    if GetAutoBattleState(&x, &y) = "OFF" && GameClick(tick, x, y, settings.setupHoldMs) {
        BeginConfirmation()
        if CanRun(tick) {
            SetAutoStatus("WAITING FOR CONFIRM")
        }
    }
}

BeginConfirmation() {
    global settings, state
    state.autoBattleHandled := true
    state.confirmPending := true
    state.confirmAttempts := 0
    state.confirmNextAt := A_TickCount + settings.beforeConfirmMs
}

HandleAutoPlayConfirm(tick) {
    global settings, state
    checkFixedPosition := state.confirmPending || (!state.startClicked && !state.matchStarted)
    visible := FindAutoPlayConfirm(&x, &y, checkFixedPosition)
    if !state.confirmPending {
        if !visible {
            return false
        }
        BeginConfirmation()
    }

    SetAutoStatus(state.confirmAttempts ? "CONFIRM CLICK " state.confirmAttempts : "WAITING FOR CONFIRM")
    if A_TickCount < state.confirmNextAt {
        return true
    }
    if !visible {
        ; Give a newly opened dialog time to appear before checking Auto Battle again.
        if !state.confirmAttempts && A_TickCount < state.confirmNextAt + settings.beforeConfirmMs {
            return true
        }
        state.confirmPending := false
        state.autoBattleHandled := false
        return false
    }
    if state.confirmAttempts >= settings.confirmAttempts {
        state.confirmAttempts := 0
        state.confirmNextAt := A_TickCount + settings.beforeConfirmMs
        SetAutoStatus("RECHECKING CONFIRM")
        return true
    }
    if GameClick(tick, x, y, settings.dialogHoldMs) {
        state.confirmAttempts += 1
        state.confirmNextAt := A_TickCount + settings.confirmRetryMs
        if CanRun(tick) {
            SetAutoStatus("CONFIRM CLICK " state.confirmAttempts)
        }
    }
    return true
}

FindAutoPlayConfirm(&x, &y, checkFixedPosition) {
    global settings, templates
    if checkFixedPosition && ConfirmColorsMatch() {
        x := settings.confirm[1]
        y := settings.confirm[2]
        return true
    }
    if SearchScreen(templates.confirm, &left, &top) {
        x := left + 177
        y := top + 101
        return true
    }
    ; The cursor can cover the middle of the prompt. Match both visible ends.
    if SearchScreen(templates.confirmLeft, &left, &top) && left + 368 < A_ScreenWidth
        && ImageSearch(&right, &rightTop, left + 368, top,
            Min(A_ScreenWidth - 1, left + 511), Min(A_ScreenHeight - 1, top + 38), templates.confirmRight) {
        x := right + 9
        y := rightTop + 101
        return true
    }
    return false
}

ConfirmColorsMatch() {
    global settings
    ReadColorChannels(PixelGetColor(settings.confirmGreen*), &red, &green, &blue)
    if green <= 170 || green - red <= 60 || green - blue <= 60 {
        return false
    }
    ReadColorChannels(PixelGetColor(settings.cancelGray*), &red, &green, &blue)
    return red > 70 && red < 220 && Abs(red - green) < 25 && Abs(red - blue) < 25
}

FindGameStart(&x, &y) {
    global settings, templates
    centerX := settings.gameStart[1]
    centerY := settings.gameStart[2]
    if PixelGetColor(centerX, centerY) = 0xBDBDBD {
        ReadColorChannels(PixelGetColor(centerX - 65, centerY), &red, &green, &blue)
        if green > 150 && green - red > 45 && green - blue > 45 {
            x := centerX
            y := centerY
            return true
        }
    }
    if ImageSearch(&left, &top, centerX - 80, centerY - 30, centerX + 80, centerY + 30, templates.gameStart) {
        x := left + 27
        y := top + 9
        return true
    }
    return false
}

TryStartMatch(tick) {
    global settings, state
    Sleep settings.beforeStartMs
    if !CanRun(tick) || LockMatchSetup() || PixelGetColor(settings.completion*) = settings.completionColor {
        return
    }
    if FindGameStart(&x, &y) && GetAutoBattleState() = "ON" {
        state.startClicked := GameClick(tick, x, y, settings.dialogHoldMs) || state.startClicked
    }
}

FindReplay(&x, &y) {
    global settings, templates
    x := settings.replay[1]
    y := settings.replay[2]
    if PixelGetColor(x, y) = 0x272727 && PixelGetColor(settings.completion*) = settings.completionColor
        && PixelSearch(&greenX, &greenY, x - 24, y - 18, x + 24, y - 10, 0x00FF00, 65) {
        return true
    }
    if SearchScreen(templates.replay, &left, &top, 0, A_ScreenHeight // 2) {
        x := left + 44
        y := top + 17
        return true
    }
    return false
}

TryResultButton(tick, action, x, y) {
    global settings, state, templates, resultChoice
    Sleep settings.beforeResultMs
    ; Match the edges again near the previous hit after the pause.
    width := 162
    height := 33
    margin := 12
    Loop settings.resultAttemptsPerPass {
        if !CanRun(tick) || resultChoice.Text != action {
            return
        }
        if action = "Replay" {
            if !FindReplay(&clickX, &clickY) {
                return
            }
        } else {
            if !ImageSearch(&left, &top, Max(0, x - margin), Max(0, y - margin),
                Min(A_ScreenWidth - 1, x + width - 1 + margin),
                Min(A_ScreenHeight - 1, y + height - 1 + margin), templates.playNext) {
                return
            }
            x := left
            y := top
            clickX := x + width // 2
            clickY := y + height // 2
        }

        if !GameClick(tick, clickX, clickY, settings.dialogHoldMs, action) {
            return
        }
        state.resultClicks += 1
        if !CanRun(tick) {
            return
        }
        SetAutoStatus(StrUpper(action) " CLICK " state.resultClicks)
        Sleep settings.resultRetryMs
    }
}

GetAutoBattleState(&buttonX?, &buttonY?) {
    global settings, state, templates
    if ImageSearch(&left, &top, 0, A_ScreenHeight // 2, A_ScreenWidth // 2, A_ScreenHeight - 1, templates.autoBattle) {
        buttonX := left + 242
        buttonY := top + 14
    } else if state.matchStarted {
        ; A selected unit can show a red Sell button at the original position.
        return "UNKNOWN"
    } else {
        buttonX := settings.autoBattle[1]
        buttonY := settings.autoBattle[2]
    }

    red := 0
    green := 0
    for offset in [[0, 0], [-5, 0], [5, 0], [0, -5], [0, 5]] {
        colorState := ClassifyAutoColor(PixelGetColor(buttonX + offset[1], buttonY + offset[2]))
        red += colorState = "OFF"
        green += colorState = "ON"
    }
    if red >= 3 {
        return "OFF"
    }
    return green >= 3 ? "ON" : "UNKNOWN"
}

ClassifyAutoColor(color) {
    ReadColorChannels(color, &red, &green, &blue)
    if red >= 130 && green <= 130 && blue <= 130 && red - green >= 35 && red - blue >= 35 {
        return "OFF"
    }
    if green >= 120 && red <= 100 && blue <= 100 && green - red >= 35 && green - blue >= 35 {
        return "ON"
    }
    return "UNKNOWN"
}

ReadColorChannels(color, &red, &green, &blue) {
    red := (color >> 16) & 0xFF
    green := (color >> 8) & 0xFF
    blue := color & 0xFF
}

SearchScreen(template, &x, &y, left := 0, top := 0) {
    return ImageSearch(&x, &y, left, top, A_ScreenWidth - 1, A_ScreenHeight - 1, template)
}

GetSpeedState() {
    global settings, manageSpeed
    if !manageSpeed.Value {
        return "UNCHECKED"
    }
    active := PixelSearch(&x, &y, 0, 0, A_ScreenWidth - 1, A_ScreenHeight - 1,
        settings.speedColor, settings.speedColorTolerance)
    return active ? "ON" : "OFF"
}

TrySetSpeed(tick) {
    global settings
    Loop 2 {
        if !CanRun(tick) {
            return
        }
        speedState := GetSpeedState()
        SetSpeedStatus(speedState)
        if speedState != "OFF" || !GameClick(tick, settings.speed[1], settings.speed[2], settings.speedHoldMs, "speed") {
            return
        }
        Sleep (A_Index = 1 ? settings.betweenSpeedClicksMs : settings.afterSpeedClicksMs)
    }
    if CanRun(tick) {
        SetSpeedStatus(GetSpeedState())
    }
}

GameClick(tick, x, y, holdMs, action := "") {
    global state, manageSpeed, resultChoice
    if !CanRun(tick) {
        return false
    }
    MouseMove x, y, 0
    Sleep 100
    if !CanRun(tick) {
        return false
    }
    MouseMove (x > 0 ? x - 1 : x + 1), y, 0
    Sleep 50

    ; Check focus and the window under the pointer immediately before pressing.
    Critical "On"
    try {
        if !CanRun(tick) || (action = "speed" && !manageSpeed.Value)
            || (action != "" && action != "speed" && resultChoice.Text != action) {
            return false
        }
        MouseMove x, y, 0
        MouseGetPos ,, &underPointer
        if underPointer != tick.window {
            return false
        }
        Click "Left", "Down"
        state.mouseDown := true
    } finally {
        Critical "Off"
    }

    try {
        Sleep holdMs
    } finally {
        ReleaseGameClick()
    }
    return true
}

ReleaseGameClick() {
    global state
    if state.mouseDown {
        state.mouseDown := false
        Click "Left", "Up"
    }
}

SetAutoStatus(status) {
    global autoBattleLabel
    SetStatus(autoBattleLabel, "Auto Battle: " status, status)
}

SetSpeedStatus(status) {
    global speedLabel
    SetStatus(speedLabel, "3x Speed: " status, status)
}

SetStatus(label, text, status) {
    if label.Text != text {
        label.Text := text
        label.SetFont(status = "ON" ? "cGreen" : status = "OFF" ? "cRed" : "cBlack")
    }
}

CopyMousePixel() {
    MouseGetPos &x, &y
    A_Clipboard := "X: " x Chr(10) "Y: " y Chr(10) "Color: " Format("0x{:06X}", PixelGetColor(x, y))
}
