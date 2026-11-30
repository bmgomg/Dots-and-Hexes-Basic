' Dots and Hexes - the QBJS edition
' Close a hex, go again - two lines at a time.
'
' A port of the SvelteKit game (https://github.com/bmgomg/Dots-and-Hexes) to QBJS (https://qbjs.org): the same rules
' (its src/engine.js), the same four robot levels (src/ai.js), the same screens and flow, and its paper-and-pencil
' look. Paste it into qbjs.org and run, or open
' https://qbjs.org/?mode=auto&src=https://raw.githubusercontent.com/bmgomg/Dots-And-Hexes-Basic/master/dots-and-hexes.bas
'
' Tap a dot, then the dot two steps away: both lines between them get drawn. Close a hex, go again.
' Stats and the unfinished game are kept per mode in the browser's local storage.

Import Storage From "lib/web/storage.bas"

Const DX = 450, DY = 800
Const PI = 3.141592653589793, SQ3 = 1.7320508075688772
Const SOLVE_LINES = 20  ' really hard: exact endgame search with this few lines left
Const SOLVE_MS = 2500   ' ... and gives up (plays like even harder) past this

' ---------------------------------------------------------------------------- colors (routes/+layout.svelte)
Dim Shared CBG$, CGRIDMAJ$, CGRIDMIN$, CINK$, CINKSOFT$, CLINE$, CLAST$, CP1$, CP2$, CP2TEXT$, CFRIEND$
Dim Shared CGOLD$, CCARD$, CTAPE$, CTITLE2$, CPREVIEW$, CGRAY$
CBG$ = "#f1f5ea": CGRIDMAJ$ = "#c3d6b3": CGRIDMIN$ = "#dde8d3"
CINK$ = "#2f2f34": CINKSOFT$ = "#55555b": CLINE$ = "#4a4a50": CLAST$ = "#1a1a1e"
CP1$ = "#2a63c4": CP2$ = "#e07a1f": CP2TEXT$ = "#b85d0c": CFRIEND$ = "#d6a400"
CGOLD$ = "rgba(255, 216, 58, 0.62)": CCARD$ = "#fdfdf8": CTAPE$ = "rgba(225, 222, 205, 0.75)"
CTITLE2$ = "#c4650f": CPREVIEW$ = "#5b5b62": CGRAY$ = "#9c9ca2"

' ---------------------------------------------------------------------------- the board (see engine)
Dim Shared BSIZE, NV, NE, NH, NP, VIEWX, VIEWY, VIEWW, VIEWH
Dim Shared VX(60), VY(60), VN(60), VA(60, 3), VE(60, 3)
Dim Shared EA(80), EB(80), EHN(80), EH(80, 2)
Dim Shared HV(20, 6), HE(20, 6), HU(20)
Dim Shared PA(200), PM(200), PC(200), PE1(200), PE2(200)

' ---------------------------------------------------------------------------- the game
' DR() is what the rules see (the robot tries moves out on it); DRV() is what the board shows.
Dim Shared GAMEON, TURN, ND, OVER, RESIGN, LNE, LNH, LSINGLE, HASLAST
Dim Shared DR(80), DRV(80), OW(20), LE(2), LH(8)
Dim Shared NLEG, LEG(300), LIVE(60), DEAD(60), DEADT(60)
Dim Shared ML(300), ML2(300), CAND(300)

' the robot's search (see Solve)
Dim Shared SFULL, SPN, SSN, TTGEN, SNODES, SABORT, SDEADLINE, THINKMS
Dim Shared SLI(80), SLL(80), HMASK(20), BITV(24), RTOUCH(60), AMASK(60), RMV(300)
Dim Shared SPM(200), SPA(200), SPMID(200), SPC(200), SPH(200, 3), SPHN(200), SPID(200)
Dim Shared SSM(24), SSA(24), SSC(24), SSH(24, 2), SSHN(24), SSID(24)
Dim Shared TTV(1048576), TTG(1048576)

' ---------------------------------------------------------------------------- the store (shared.svelte.js)
Dim Shared APPKEY$, MSGTIP$, MSGSINGLES$
Dim Shared HOMEON, LAUNCHON, OPP, MSIZE, MLEVEL, LSIZE, LLEVEL, NOSTARTTIP
Dim Shared SFXON, MUSICON, MUSICPLAYED
Dim Shared STPLAYS, STW1, STW2, STTOTAL, STBEST
Dim Shared SEL, TOV, BUSY, FRESH, FRESHT, ROBOTMV, GEN, SHAKET
Dim Shared PROMPT$, MSG$, MSGT, MSGOLD$, MSGOLDT
Dim Shared LEVELNAME$(3), SIZES(2)

' timers: what to do (TQA$, TQN) at time TQT; TQG the game they belong to (-1: any)
Dim Shared NTQ, TQT(60), TQA$(60), TQN(60), TQG(60)

' screen fades: when the screens last changed, and what showed before
Dim Shared SCRT, WASHOME, WASLAUNCH, WASGAME, WASPAGE
Dim Shared SPLASHON, SPLASHT0, LASTFRAME, SPLASHDATA$, REDUCED

' animations
Dim Shared SELT, TOVT, OLDSEL, OLDTOV, OLDSELT, BOARDDIRTY, BOARDANIM, BOARDLASTR
Dim Shared OPPRESS, OPPRESST, LSZT, LLVT, LSZOLD, LLVOLD
Dim Shared PIEF1, PIEF2, PIET1, PIET2, PIEST, PIEC1, PIEC2, PIEDRAWN1, PIEDRAWN2
Dim Shared ROLLV(8), ROLLOLD(8), ROLLT(8)
Dim Shared LOSTT(2), SPINON(2), SPINT(2)
Dim Shared PKEY$, PKEYT, PKEYD, POLDKEY$, POLDT

' what can be tapped this frame (drawn as they are laid out); space 0 the screen, 1 the launcher card,
' 2 the prompt card
Dim Shared NHIT, HITID$(60), HITX(60), HITY(60), HITW(60), HITH(60), HITSP(60)
Dim Shared HOVERID$, BTNPRESSID$, BTNPRESST
Dim Shared CARDCX(2), CARDCY(2), CARDW(2), CARDH(2), CARDA(2)

' the board's place on the page, and its scale (px per hex unit)
Dim Shared BOARDX, BOARDY, BOARDW, BOARDH, BK

' scratch: a hand-drawn line's curve; a wrapped paragraph
Dim Shared HLX1, HLY1, HLMX, HLMY, HLX2, HLY2
Dim Shared NWL, WL$(20)
Dim Shared LPX, LPY
Dim Shared TGT(300), TGM(300), SKW(2), SKH(2)

APPKEY$ = "BMG - Dots and Hexes (QBJS)"
MSGTIP$ = "tip: tap a player to make them go first"
MSGSINGLES$ = "one line at a time now"
LEVELNAME$(0) = "easy": LEVELNAME$(1) = "not easy": LEVELNAME$(2) = "even harder": LEVELNAME$(3) = "really hard"
SIZES(0) = 7: SIZES(1) = 13: SIZES(2) = 19
Dim bi
For bi = 0 To 23: BITV(bi) = 2 ^ bi: Next bi

Randomize Timer
Screen _NewImage(DX, DY, 32)
KitInit ReadData$("font"), ReadData$("cursor"), ReadData$("desk")
SoundInit
SPLASHDATA$ = ReadData$("splash")
REDUCED = ReducedMotion

' the first game, before anything is loaded: the small board against the easiest robot
OPP = 1: MSIZE = 7: MLEVEL = 0: SFXON = 1: MUSICON = 1
HOMEON = 1: LAUNCHON = 0: SEL = -1: TOV = -1: OLDSEL = -1: OLDTOV = -1
LSZT = -10: LLVT = -10: LSZOLD = -1: LLVOLD = -1: BTNPRESST = -10: SHAKET = -10
MSGT = -10: MSGOLDT = -10: PKEYT = -10: POLDT = -10: OPPRESST = -10

Dim fitNow
fitNow = KitFit
RebuildCaches
SplashShow SPLASHDATA$
SPLASHON = 1: SPLASHT0 = Now
SCRT = -10

Do
    If KitFit Then RebuildCaches
    If SPLASHON Then
        If SplashTapped Then WipeSaves
        If Now - SPLASHT0 >= 2 Then
            SplashHide
            SPLASHON = 0
            LoadCommon
            ' the home screen fades in as the splash goes
            WASHOME = 0: WASLAUNCH = 0: WASGAME = 0: WASPAGE = 0: SCRT = Now
            TapsClear
        End If
    Else
        HandleTaps
        RunTimers
    End If
    DrawFrame
    _Limit 60
Loop

' lets the page draw a frame while the robot thinks
Sub Breathe
    If Now - LASTFRAME >= 0.03 Then
        DrawFrame
        _Limit 240
    End If
End Sub

' everything cached at the screen's pixel density, made again
Sub RebuildCaches
    KForgetAll ""
    BuildPaper
    BuildTitle
    BOARDDIRTY = 1
    PIEDRAWN1 = -1
End Sub

' "12" for 12: Str$ without its leading space
Function N2S$ (x)
    N2S$ = _Trim$(Str$(x))
End Function

' ============================================================================ timers

Sub Post (secs, act$, n, forGame)
    Dim i
    If NTQ >= 60 Then Exit Sub
    i = NTQ: NTQ = NTQ + 1
    TQT(i) = Now + secs: TQA$(i) = act$: TQN(i) = n
    If forGame Then TQG(i) = GEN Else TQG(i) = -1
End Sub

Sub RunTimers
    Dim i, j, a$, n, g, t
    t = Now
    i = 0
    Do While i < NTQ
        If TQT(i) <= t Then
            a$ = TQA$(i): n = TQN(i): g = TQG(i)
            For j = i To NTQ - 2
                TQT(j) = TQT(j + 1): TQA$(j) = TQA$(j + 1): TQN(j) = TQN(j + 1): TQG(j) = TQG(j + 1)
            Next j
            NTQ = NTQ - 1
            If g < 0 Or g = GEN Then DoTimer a$, n
        Else
            i = i + 1
        End If
    Loop
End Sub

Sub DoTimer (a$, n)
    Select Case a$
        Case "sfx"
            Sfx SfxName$(n)
        Case "starttip"
            If NOSTARTTIP = 0 And ND = 0 Then SetMessage MSGTIP$
        Case "overchime"
            Sfx SfxName$(n)
        Case "robot1"
            SEL = MDotA(ROBOTMV): SELT = Now: BOARDDIRTY = 1
            Sfx "tap"
            Post 0.9, "robot2", 0, 1
        Case "robot2"
            TOV = MDotC(ROBOTMV): TOVT = Now: BOARDDIRTY = 1
            Sfx "tap"
            Post 0.6, "robot3", 0, 1
        Case "robot3"
            BUSY = 0
            PlayMove ROBOTMV
        Case "commit"
            BUSY = 0
            PlayMove n
        Case "button"
            ButtonAct n
        Case "opspring"
            ' the home choice springs back, plops, and then goes to the launcher
            OPPRESS = -OPPRESS: OPPRESST = Now
            Sfx "plop"
            Post 0.1, "opgo", n, 0
        Case "opgo"
            OPPRESS = 0
            OPP = n
            PersistCommon
            ToLauncher
            HOMEON = 0
    End Select
End Sub

' sound effects carried by timers, by number
Function SfxName$ (n)
    Select Case n
        Case 1
            SfxName$ = "score1"
        Case 2
            SfxName$ = "score2"
        Case 3
            SfxName$ = "singles"
        Case 4
            SfxName$ = "won"
        Case 5
            SfxName$ = "lost"
        Case 6
            SfxName$ = "draw"
        Case 7
            SfxName$ = "player1wins"
        Case 8
            SfxName$ = "player2wins"
    End Select
End Function

' ============================================================================ the store

Function Winner
    Dim a, b
    Winner = 0
    If GAMEON = 0 Then Exit Function
    If RESIGN Then Winner = 3 - RESIGN: Exit Function
    If OVER = 0 Then Exit Function
    a = Score(1): b = Score(2)
    If a > b Then
        Winner = 1
    ElseIf b > a Then
        Winner = 2
    Else
        Winner = 3
    End If
End Function

Function RobotTurn
    RobotTurn = 0
    If GAMEON And OPP = 1 And TURN = 2 Then
        If Winner = 0 Then RobotTurn = 1
    End If
End Function

' the robot was made to go first and waits for the Start prompt
Function RobotStart
    RobotStart = 0
    If RobotTurn And ND = 0 And BUSY = 0 Then RobotStart = 1
End Function

Function GameScreen
    GameScreen = 0
    If HOMEON = 0 And LAUNCHON = 0 Then GameScreen = 1
End Function

' after any change to the game: what the board shows, the legal moves, the dots out of play
Sub GameChanged
    Dim i, v, k, d, t
    t = Now
    For i = 0 To NE - 1: DRV(i) = DR(i): Next i
    If GAMEON And OVER = 0 And RESIGN = 0 Then NLEG = Legal(LEG()) Else NLEG = 0
    For v = 0 To NV - 1: LIVE(v) = 0: Next v
    For i = 0 To NLEG - 1
        LIVE(MDotA(LEG(i))) = 1: LIVE(MDotC(LEG(i))) = 1
    Next i
    For v = 0 To NV - 1
        d = 1
        For k = 0 To VN(v) - 1
            If DR(VE(v, k)) = 0 Then d = 0
        Next k
        If d = 1 And DEAD(v) = 0 Then
            If FRESH Then DEADT(v) = t Else DEADT(v) = -10
        End If
        DEAD(v) = d
    Next v
    BOARDDIRTY = 1
End Sub

Sub SetMessage (m$)
    If m$ = MSG$ Then Exit Sub
    MSGOLD$ = MSG$: MSGOLDT = Now
    MSG$ = m$: MSGT = Now
End Sub

Sub SetSel (v)
    If v = SEL Then Exit Sub
    If SEL >= 0 Then OLDSEL = SEL: OLDTOV = TOV: OLDSELT = Now
    SEL = v: SELT = Now
    BOARDDIRTY = 1
End Sub

Sub ClearPick
    If SEL >= 0 Then OLDSEL = SEL: OLDTOV = TOV: OLDSELT = Now
    SEL = -1: TOV = -1
    BOARDDIRTY = 1
End Sub

Sub NewGame
    Dim i
    GEN = GEN + 1
    BUSY = 0
    SetMessage ""
    PROMPT$ = ""
    ClearPick
    FRESH = 0
    BuildBoard MSIZE
    For i = 0 To NE - 1: DR(i) = 0: Next i
    For i = 0 To NH - 1: OW(i) = 0: HU(i) = 6: Next i
    For i = 0 To NV - 1: DEAD(i) = 0: DEADT(i) = -10: Next i
    ND = 0: TURN = 1: OVER = 0: RESIGN = 0: LNE = 0: LNH = 0: LSINGLE = 0: HASLAST = 0
    GAMEON = 1
    GameChanged
    PersistMode
    Sfx "dice"
    MaybeShowStartTip
End Sub

Sub MaybeShowStartTip
    If NOSTARTTIP = 0 And ND = 0 Then Post 0.5, "starttip", 0, 0
End Sub

Sub DismissStartTip
    If MSG$ = MSGTIP$ Then SetMessage ""
End Sub

' Before the first line, tapping a player hands them the first move.
Sub SwitchFirst
    If ND > 0 Or Winner Or BUSY Then Exit Sub
    Sfx "tap"
    ClearPick
    TURN = 3 - TURN
    PersistMode
    DismissStartTip
    NOSTARTTIP = 1
    PersistCommon
End Sub

Sub PlayMove (m)
    Dim wasSingle, p, had, closed
    wasSingle = 0
    If NLEG > 0 Then
        If LEG(0) >= NP Then wasSingle = 1
    End If
    p = TURN
    had = Score(p)
    DismissStartTip
    FRESH = 1: FRESHT = Now
    closed = ApplyMove(m)
    HASLAST = 1
    ClearPick
    GameChanged
    ' the pencil, then a chime for the player's claims
    If p = 1 Then Sfx "line1" Else Sfx "line2"
    If Score(p) > had Then Post 0.25, "sfx", p, 0
    If Winner Then
        OnOver
    ElseIf wasSingle = 0 And NLEG > 0 Then
        If LEG(0) >= NP Then
            SetMessage MSGSINGLES$
            ' a cue of its own, after the line's sounds
            Post 0.5, "sfx", 3, 0
        End If
    End If
    PersistMode
    MaybeRobot
End Sub

Sub OnOver
    Dim w, chime
    w = Winner
    UpdateStats
    If w = 3 Then
        SetMessage "it" + Chr$(8217) + "s a draw!"
        chime = 6
    ElseIf OPP = 1 Then
        If w = 1 Then
            SetMessage "you won!"
            chime = 4
        Else
            SetMessage "you lost"
            chime = 5
        End If
    Else
        SetMessage "player " + N2S$(w) + " won!"
        chime = 6 + w
    End If
    Post 0.6, "overchime", chime, 0
End Sub

Function Percent (p)
    If NH = 0 Then Percent = 0 Else Percent = Int(100 * Score(p) / NH + 0.5)
End Function

Sub UpdateStats
    Dim w, pct
    w = Winner
    STPLAYS = STPLAYS + 1
    If w = 1 Then STW1 = STW1 + 1
    If w = 2 Then STW2 = STW2 + 1
    If RESIGN = 0 And OPP = 1 Then
        pct = Percent(1)
        STTOTAL = STTOTAL + pct
        STBEST = MaxOf(STBEST, pct)
    End If
End Sub

Sub DoResign
    Dim p
    p = TURN
    PROMPT$ = ""
    ClearPick
    RESIGN = p: SHAKET = Now
    If OPP = 1 Then Sfx "lost" Else Sfx "draw"
    If OPP = 0 Then SetMessage "player " + N2S$(p) + " resigned" Else SetMessage "you resigned"
    UpdateStats
    GameChanged
    PersistMode
End Sub

Sub ResetStats
    PROMPT$ = ""
    STPLAYS = 0: STW1 = 0: STW2 = 0: STTOTAL = 0: STBEST = 0
    Sfx "whoosh"
    PersistMode
End Sub

' A robot asked to go first waits for the Start prompt instead.
Sub MaybeRobot
    If RobotTurn And ND > 0 And BUSY = 0 Then DoRobotMove
End Sub

' Like a player: it taps one dot, then the other, slowly enough to follow. After closing a hex it waits a little
' longer before moving again, so the claim registers first. Its thinking counts toward the wait for its first dot.
Sub DoRobotMove
    Dim claimed, t0, pause1, g
    claimed = 0
    If HASLAST And LNH > 0 Then claimed = 1
    t0 = Now
    BUSY = 1
    DismissStartTip
    g = GEN
    ROBOTMV = ChooseMove(MLEVEL)
    THINKMS = (Now - t0) * 1000
    If g <> GEN Then Exit Sub
    pause1 = 0.9 + 0.7 * claimed - (Now - t0)
    If pause1 < 0 Then pause1 = 0
    Post pause1, "robot1", 0, 1
End Sub

' the moves from dot v: TGT(i) the other end, TGM(i) the move
Function TargetsOf (v)
    Dim i, m, nt
    nt = 0
    For i = 0 To NLEG - 1
        m = LEG(i)
        If MDotA(m) = v Then
            TGT(nt) = MDotC(m): TGM(nt) = m: nt = nt + 1
        ElseIf MDotC(m) = v Then
            TGT(nt) = MDotA(m): TGM(nt) = m: nt = nt + 1
        End If
    Next i
    TargetsOf = nt
End Function

' the live dot nearest (ux, uy), in hex units, within r
Function NearestLive (ux, uy, r)
    Dim v, d, bd, bv
    bd = r * r: bv = -1
    For v = 0 To NV - 1
        If LIVE(v) Then
            d = (VX(v) - ux) ^ 2 + (VY(v) - uy) ^ 2
            If d < bd Then bd = d: bv = v
        End If
    Next v
    NearestLive = bv
End Function

' a tap on the board, at (x, y) on the page
Sub TapBoard (x, y)
    Dim ux, uy, nt, i, bd, d, hit
    If GAMEON = 0 Or Winner Or RobotTurn Or PROMPT$ <> "" Or BUSY Then Exit Sub
    ux = VIEWX + (x - BOARDX) / BK: uy = VIEWY + (y - BOARDY) / BK
    If SEL < 0 Then
        SetSel NearestLive(ux, uy, 0.7)
        If SEL >= 0 Then Sfx "tap"
        Exit Sub
    End If
    ' the targets and the selected dot get a large catch area; they are never closer than 1 apart
    nt = TargetsOf(SEL)
    hit = -2: bd = 0.85 * 0.85
    d = (VX(SEL) - ux) ^ 2 + (VY(SEL) - uy) ^ 2
    If d < bd Then bd = d: hit = -1
    For i = 0 To nt - 1
        d = (VX(TGT(i)) - ux) ^ 2 + (VY(TGT(i)) - uy) ^ 2
        If d < bd Then bd = d: hit = i
    Next i
    If hit = -1 Then
        ClearPick
        Sfx "tap"
    ElseIf hit >= 0 Then
        ' ring the other end first, then draw the path
        TOV = TGT(hit): TOVT = Now: BOARDDIRTY = 1
        BUSY = 1
        Sfx "tap"
        Post 0.3, "commit", TGM(hit), 1
    Else
        SetSel NearestLive(ux, uy, 0.5)
        If SEL >= 0 Then Sfx "tap"
    End If
    DismissStartTip
End Sub

' ---------------------------------------------------------------------------- screens

Sub ScreensChanging
    WASHOME = HOMEON: WASLAUNCH = LAUNCHON: WASGAME = GameScreen: WASPAGE = 1 - HOMEON
    SCRT = Now
End Sub

Sub ToLauncher
    ScreensChanging
    LAUNCHON = 1
    LSIZE = MSIZE: LLEVEL = MLEVEL
    LSZT = -10: LLVT = -10: LSZOLD = -1: LLVOLD = -1
End Sub

Sub LaunchPlay
    ScreensChanging
    LAUNCHON = 0
    SetMessage ""
    MSIZE = LSIZE: MLEVEL = LLEVEL
    PersistCommon
    If LoadGame Then
        PieReset
        MaybeShowStartTip
        MaybeRobot
    Else
        NewGame
        PieReset
    End If
    LOSTT(1) = -1: LOSTT(2) = -1
    ' the first tap that may start the music
    If MUSICPLAYED = 0 Then
        MUSICPLAYED = 1
        MusicEnable MUSICON
    End If
End Sub

Sub GoBack
    PROMPT$ = ""
    ClearPick
    If LAUNCHON Then
        ScreensChanging
        LAUNCHON = 0: HOMEON = 1
    Else
        ToLauncher
    End If
End Sub

' how a group of the page shows now (0 to 1): fading out for 0.2 s, then fading in for 0.3 s
Function GroupAlpha (was, isOn)
    Dim e
    e = Now - SCRT
    If isOn And was Then
        GroupAlpha = 1
    ElseIf isOn Then
        GroupAlpha = Clamp01((e - 0.2) / 0.3)
    ElseIf was Then
        GroupAlpha = 1 - Clamp01(e / 0.2)
    Else
        GroupAlpha = 0
    End If
End Function

' ============================================================================ taps

Sub HandleTaps
    Dim x, y, id$
    Do While TapCount > 0
        x = TapX: y = TapY
        TapDone
        id$ = HitAt$(x, y)
        If id$ <> "" Then TapOn id$, x, y
    Loop
End Sub

' what is under (x, y): the last thing laid out there this frame
Function HitAt$ (x, y)
    Dim i, lx, ly
    HitAt$ = ""
    For i = NHIT - 1 To 0 Step -1
        LocalPoint HITSP(i), x, y
        lx = LPX: ly = LPY
        If lx >= HITX(i) And lx <= HITX(i) + HITW(i) And ly >= HITY(i) And ly <= HITY(i) + HITH(i) Then
            HitAt$ = HITID$(i)
            Exit Function
        End If
    Next i
End Function

' (x, y) on the page in a card's own coordinates (space 1 the launcher card, 2 the prompt card)
Sub LocalPoint (sp, x, y)
    Dim ddx, ddy, a
    If sp = 0 Then LPX = x: LPY = y: Exit Sub
    ddx = x - CARDCX(sp): ddy = y - CARDCY(sp)
    a = -CARDA(sp) * PI / 180
    LPX = ddx * Cos(a) - ddy * Sin(a) + CARDW(sp) / 2
    LPY = ddx * Sin(a) + ddy * Cos(a) + CARDH(sp) / 2
End Sub

Sub AddHit (id$, x, y, w, h, sp)
    If NHIT >= 60 Then Exit Sub
    HITID$(NHIT) = id$: HITX(NHIT) = x: HITY(NHIT) = y: HITW(NHIT) = w: HITH(NHIT) = h: HITSP(NHIT) = sp
    NHIT = NHIT + 1
End Sub

Sub TapOn (id$, x, y)
    Dim n
    If Left$(id$, 4) = "btn:" Then
        ' a click presses the button in and springs it back; what it does follows once the press has shown
        If Now - BTNPRESST < 0.22 Then Exit Sub
        Sfx "tap"
        BTNPRESSID$ = id$: BTNPRESST = Now
        Post 0.15, "button", ButtonCode(Mid$(id$, 5)), 0
        Exit Sub
    End If
    Select Case id$
        Case "op0", "op1"
            If Now - OPPRESST < 0.5 Then Exit Sub
            Sfx "tap"
            n = Val(Right$(id$, 1))
            OPPRESS = n + 1: OPPRESST = Now
            Post 0.1, "opspring", n, 0
        Case "size0", "size1", "size2"
            n = SIZES(Val(Right$(id$, 1)))
            If n <> LSIZE Then
                Sfx "tap"
                LSZOLD = LSIZE: LSZT = Now: LSIZE = n
            End If
        Case "lvl0", "lvl1", "lvl2", "lvl3"
            n = Val(Right$(id$, 1))
            If n <> LLEVEL Then
                Sfx "tap"
                LLVOLD = LLEVEL: LLVT = Now: LLEVEL = n
            End If
        Case "av1", "av2"
            SwitchFirst
        Case "msg"
            DismissStartTip
            NOSTARTTIP = 1
            PersistCommon
        Case "board"
            TapBoard x, y
    End Select
End Sub

Function ButtonCode (b$)
    Select Case b$
        Case "back"
            ButtonCode = 1
        Case "resign"
            ButtonCode = 2
        Case "reset"
            ButtonCode = 3
        Case "sfx"
            ButtonCode = 4
        Case "music"
            ButtonCode = 5
        Case "play"
            ButtonCode = 6
        Case "yesreset"
            ButtonCode = 7
        Case "no"
            ButtonCode = 8
        Case "start"
            ButtonCode = 9
        Case "again"
            ButtonCode = 10
        Case "yesresign"
            ButtonCode = 11
    End Select
End Function

Sub ButtonAct (n)
    Select Case n
        Case 1
            GoBack
        Case 2
            PROMPT$ = "resign"
            ClearPick
            Sfx "plop"
        Case 3
            PROMPT$ = "reset"
            ClearPick
            Sfx "plop"
        Case 4
            SFXON = 1 - SFXON
            SfxEnable SFXON
            If SFXON Then Sfx "sfxon"
            PersistCommon
        Case 5
            If MUSICON <> 0 Then MUSICON = 0 Else MUSICON = 1
            MUSICPLAYED = 1
            MusicEnable MUSICON
            PersistCommon
        Case 6
            LaunchPlay
        Case 7
            ResetStats
        Case 8
            PROMPT$ = ""
        Case 9
            PROMPT$ = ""
            DoRobotMove
        Case 10
            NewGame
        Case 11
            DoResign
    End Select
End Sub

' ============================================================================ saving
' Common: the mode, the start tip, sfx and music. Per mode (opponent, size, level): the stats and the game.

Sub PersistCommon
    Storage.Set APPKEY$, N2S$(OPP) + " " + N2S$(MSIZE) + " " + N2S$(MLEVEL) + " " + N2S$(NOSTARTTIP) + " " + N2S$(SFXON) + " " + N2S$(Abs(MUSICON)), Storage.LOCAL
End Sub

Sub LoadCommon
    Dim s$, n
    Dim f(6)
    s$ = Storage.Get(APPKEY$, Storage.LOCAL)
    If s$ = "" Then Exit Sub
    n = SplitNums(s$, f())
    If n < 6 Then Exit Sub
    If f(0) = 0 Then OPP = 0 Else OPP = 1
    If f(1) = 13 Or f(1) = 19 Then MSIZE = f(1) Else MSIZE = 7
    If f(2) >= 0 And f(2) <= 3 Then MLEVEL = Int(f(2)) Else MLEVEL = 0
    NOSTARTTIP = 0: If f(3) <> 0 Then NOSTARTTIP = 1
    SFXON = 1: If f(4) = 0 Then SFXON = 0
    MUSICON = 1: If f(5) = 0 Then MUSICON = 0
    SfxEnable SFXON
End Sub

' the numbers in s$, separated by spaces or commas
Function SplitNums (s$, f())
    Dim i, n, c$, w$
    n = 0: w$ = ""
    For i = 1 To Len(s$) + 1
        If i <= Len(s$) Then c$ = Mid$(s$, i, 1) Else c$ = " "
        If c$ = " " Or c$ = "," Then
            If w$ <> "" Then f(n) = Val(w$): n = n + 1: w$ = ""
        Else
            w$ = w$ + c$
        End If
    Next i
    SplitNums = n
End Function

Function ModeKey$
    Dim k$
    If OPP = 1 Then k$ = "robot " + N2S$(MSIZE) + " " + LEVELNAME$(MLEVEL) Else k$ = "friend " + N2S$(MSIZE)
    ModeKey$ = APPKEY$ + " | " + k$
End Function

Sub PersistMode
    Dim s$, i
    s$ = N2S$(STPLAYS) + " " + N2S$(STW1) + " " + N2S$(STW2) + " " + N2S$(STTOTAL) + " " + N2S$(STBEST) + "|"
    If GAMEON And OVER = 0 And RESIGN = 0 Then
        s$ = s$ + N2S$(TURN) + " " + N2S$(HASLAST) + " " + N2S$(LNE) + " " + N2S$(LE(0)) + " " + N2S$(LE(1)) + " "
        For i = 0 To NE - 1: s$ = s$ + N2S$(DR(i)): Next i
        s$ = s$ + " "
        For i = 0 To NH - 1: s$ = s$ + N2S$(OW(i)): Next i
    End If
    Storage.Set ModeKey$, s$, Storage.LOCAL
End Sub

' the stats for the mode, and its unfinished game if there is one (then 1)
Function LoadGame
    Dim s$, p, g$, i, n, d$, o$
    Dim f(8)
    LoadGame = 0
    STPLAYS = 0: STW1 = 0: STW2 = 0: STTOTAL = 0: STBEST = 0
    s$ = Storage.Get(ModeKey$, Storage.LOCAL)
    p = InStr(s$, "|")
    If p = 0 Then Exit Function
    n = SplitNums(Left$(s$, p - 1), f())
    If n >= 5 Then STPLAYS = f(0): STW1 = f(1): STW2 = f(2): STTOTAL = f(3): STBEST = f(4)
    g$ = Mid$(s$, p + 1)
    BuildBoard MSIZE
    ' turn, has a last move, its lines; then the lines; then the hexes
    n = SplitNums(g$, f())
    If n < 7 Then Exit Function
    d$ = NthWord$(g$, 6): o$ = NthWord$(g$, 7)
    If Len(d$) <> NE Or Len(o$) <> NH Then Exit Function
    ClearPick
    For i = 0 To NE - 1: DR(i) = Val(Mid$(d$, i + 1, 1)): Next i
    For i = 0 To NH - 1: OW(i) = Val(Mid$(o$, i + 1, 1)): Next i
    CountUndrawn
    If ND = NE Then Exit Function
    TURN = f(0): If TURN <> 2 Then TURN = 1
    HASLAST = f(1): LNE = f(2): LE(0) = f(3): LE(1) = f(4): LNH = 0: LSINGLE = 0
    If LNE < 1 Or LNE > 2 Then HASLAST = 0: LNE = 0
    OVER = 0: RESIGN = 0: BUSY = 0: FRESH = 0: GAMEON = 1
    For i = 0 To NV - 1: DEAD(i) = 0: DEADT(i) = -10: Next i
    GameChanged
    LoadGame = 1
End Function

Function NthWord$ (s$, k)
    Dim i, n, c$, w$
    n = 0: w$ = ""
    NthWord$ = ""
    For i = 1 To Len(s$) + 1
        If i <= Len(s$) Then c$ = Mid$(s$, i, 1) Else c$ = " "
        If c$ = " " Then
            If w$ <> "" Then
                n = n + 1
                If n = k Then NthWord$ = w$: Exit Function
                w$ = ""
            End If
        Else
            w$ = w$ + c$
        End If
    Next i
End Function

' A tap on the splash wipes this game's saves.
Sub WipeSaves
    Dim i, k$
    For i = Storage.Length(Storage.LOCAL) - 1 To 0 Step -1
        k$ = Storage.Key(i, Storage.LOCAL)
        If Left$(k$, Len(APPKEY$)) = APPKEY$ Then Storage.Remove k$, Storage.LOCAL
    Next i
End Sub

' ============================================================================ engine
' Board geometry and rules, as in src/engine.js. A board is a patch of hexes with side 1, so neighbouring dots
' are 1 apart; lines are the hex edges. DR(e) is the player (1 or 2) who drew line e, or 0; OW(h) likewise.
'
'   dots   VX(v), VY(v) in hex units; VN(v) neighbours VA(v, k), joined by line VE(v, k)
'   lines  EA(e) < EB(e); the hexes on either side EHN(e), EH(e, k)
'   hexes  HV(h, i) their dots, HE(h, i) their lines; HU(h) how many of them are still undrawn
'   pairs  every two-line path PA - PM - PC, by lines PE1 and PE2
'
' A move is a number: m < NP is pair m, m >= NP is the single line m - NP.

Sub BuildBoard (size)
    Dim nn, q, r, h, i, cx, cy, t, e, m, j, k, corner, x0, x1, y0, y1
    Dim vs(5)
    BSIZE = size
    NV = 0: NE = 0: NH = 0: NP = 0
    nn = 1: If size > 7 Then nn = 2
    For q = -nn To nn
        For r = -nn To nn
            If Abs(q + r) <= nn Then
                corner = 0
                If MaxOf(MaxOf(Abs(q), Abs(r)), Abs(q + r)) = 2 Then
                    If q = 0 Or r = 0 Or q + r = 0 Then corner = 1
                End If
                If size <> 13 Or corner = 0 Then
                    cx = SQ3 * (q + r / 2): cy = 1.5 * r
                    h = NH: NH = NH + 1
                    For i = 0 To 5
                        t = (60 * i - 30) * PI / 180
                        vs(i) = DotAt(cx + Cos(t), cy + Sin(t))
                        HV(h, i) = vs(i)
                    Next i
                    For i = 0 To 5
                        e = LineOf(vs(i), vs((i + 1) Mod 6))
                        EH(e, EHN(e)) = h: EHN(e) = EHN(e) + 1
                        HE(h, i) = e
                    Next i
                End If
            End If
        Next r
    Next q
    ' every two-line path: a dot m and two of its neighbours
    For m = 0 To NV - 1
        For i = 0 To VN(m) - 1
            For j = i + 1 To VN(m) - 1
                PA(NP) = VA(m, i): PM(NP) = m: PC(NP) = VA(m, j)
                PE1(NP) = VE(m, i): PE2(NP) = VE(m, j)
                NP = NP + 1
            Next j
        Next i
    Next m
    ' the view box, padded as in the engine
    x0 = 1000000000: x1 = -1000000000: y0 = 1000000000: y1 = -1000000000
    For k = 0 To NV - 1
        x0 = MinOf(x0, VX(k)): x1 = MaxOf(x1, VX(k)): y0 = MinOf(y0, VY(k)): y1 = MaxOf(y1, VY(k))
    Next k
    VIEWX = x0 - 0.45: VIEWY = y0 - 0.45: VIEWW = x1 - x0 + 0.9: VIEWH = y1 - y0 + 0.9
End Sub

Function DotAt (x, y)
    Dim i
    For i = 0 To NV - 1
        If Abs(VX(i) - x) < 0.001 And Abs(VY(i) - y) < 0.001 Then DotAt = i: Exit Function
    Next i
    VX(NV) = x: VY(NV) = y: VN(NV) = 0
    DotAt = NV
    NV = NV + 1
End Function

Function LineOf (a, b)
    Dim lo, hi, i
    lo = MinOf(a, b): hi = MaxOf(a, b)
    For i = 0 To NE - 1
        If EA(i) = lo And EB(i) = hi Then LineOf = i: Exit Function
    Next i
    EA(NE) = lo: EB(NE) = hi: EHN(NE) = 0
    VA(lo, VN(lo)) = hi: VE(lo, VN(lo)) = NE: VN(lo) = VN(lo) + 1
    VA(hi, VN(hi)) = lo: VE(hi, VN(hi)) = NE: VN(hi) = VN(hi) + 1
    LineOf = NE
    NE = NE + 1
End Function

Function MinOf (a, b)
    If a < b Then MinOf = a Else MinOf = b
End Function

Function MaxOf (a, b)
    If a > b Then MaxOf = a Else MaxOf = b
End Function

Function Clamp01 (x)
    If x < 0 Then
        Clamp01 = 0
    ElseIf x > 1 Then
        Clamp01 = 1
    Else
        Clamp01 = x
    End If
End Function

Function ME1 (m)
    If m < NP Then ME1 = PE1(m) Else ME1 = m - NP
End Function

Function ME2 (m)
    If m < NP Then ME2 = PE2(m) Else ME2 = -1
End Function

Function MDotA (m)
    If m < NP Then MDotA = PA(m) Else MDotA = EA(m - NP)
End Function

Function MDotC (m)
    If m < NP Then MDotC = PC(m) Else MDotC = EB(m - NP)
End Function

Function Touched (v)
    Dim k
    Touched = 0
    For k = 0 To VN(v) - 1
        If DR(VE(v, k)) > 0 Then Touched = 1: Exit Function
    Next k
End Function

' Pair moves: two undrawn lines meeting at a dot, one of the path's three dots touching a drawn line (the first
' move is free), so the drawn lines stay one network. With no pair left, single lines, preferring ones that touch.
Function Legal (o())
    Dim n, p, e, rs
    n = 0: rs = 0: If ND > 0 Then rs = 1
    For p = 0 To NP - 1
        If DR(PE1(p)) = 0 And DR(PE2(p)) = 0 Then
            If rs = 0 Then
                o(n) = p: n = n + 1
            ElseIf Touched(PA(p)) Or Touched(PM(p)) Or Touched(PC(p)) Then
                o(n) = p: n = n + 1
            End If
        End If
    Next p
    If n = 0 Then
        For e = 0 To NE - 1
            If DR(e) = 0 Then
                If rs = 0 Then
                    o(n) = NP + e: n = n + 1
                ElseIf Touched(EA(e)) Or Touched(EB(e)) Then
                    o(n) = NP + e: n = n + 1
                End If
            End If
        Next e
    End If
    If n = 0 Then
        For e = 0 To NE - 1
            If DR(e) = 0 Then o(n) = NP + e: n = n + 1
        Next e
    End If
    Legal = n
End Function

' trial lines (9) count as drawn while a move is only being tried out
Sub TryLine (e)
    Dim k
    DR(e) = 9: ND = ND + 1
    For k = 0 To EHN(e) - 1: HU(EH(e, k)) = HU(EH(e, k)) - 1: Next k
End Sub

Sub UntryLine (e)
    Dim k
    DR(e) = 0: ND = ND - 1
    For k = 0 To EHN(e) - 1: HU(EH(e, k)) = HU(EH(e, k)) + 1: Next k
End Sub

Sub TryMove (m)
    TryLine ME1(m)
    If m < NP Then TryLine PE2(m)
End Sub

Sub UntryMove (m)
    UntryLine ME1(m)
    If m < NP Then UntryLine PE2(m)
End Sub

' how many hexes move m would close
Function Claims (m)
    Dim e1, e2, k, j, h, c, dup
    e1 = ME1(m): e2 = ME2(m)
    TryMove m
    c = 0
    For k = 0 To EHN(e1) - 1
        If HU(EH(e1, k)) = 0 Then c = c + 1
    Next k
    If e2 >= 0 Then
        For k = 0 To EHN(e2) - 1
            h = EH(e2, k)
            If HU(h) = 0 Then
                dup = 0
                For j = 0 To EHN(e1) - 1
                    If EH(e1, j) = h Then dup = 1
                Next j
                If dup = 0 Then c = c + 1
            End If
        Next k
    End If
    UntryMove m
    Claims = c
End Function

' The player to move plays m: LNE / LE() are its lines, LNH / LH() the hexes it closed. Returns how many.
Function ApplyMove (m)
    Dim p, e, k, i, h
    p = TURN: LNE = 0: LNH = 0
    For i = 1 To 2
        If i = 1 Then e = ME1(m) Else e = ME2(m)
        If e >= 0 Then
            DR(e) = p: ND = ND + 1: LE(LNE) = e: LNE = LNE + 1
            For k = 0 To EHN(e) - 1: HU(EH(e, k)) = HU(EH(e, k)) - 1: Next k
        End If
    Next i
    For i = 0 To LNE - 1
        e = LE(i)
        For k = 0 To EHN(e) - 1
            h = EH(e, k)
            If OW(h) = 0 And HU(h) = 0 Then OW(h) = p: LH(LNH) = h: LNH = LNH + 1
        Next k
    Next i
    LSINGLE = 0: If m >= NP Then LSINGLE = 1
    ' pair moves: closing any hex earns another move; single lines: only closing two at once does
    If LSINGLE = 0 Then
        If LNH = 0 Then TURN = 3 - p
    Else
        If LNH < 2 Then TURN = 3 - p
    End If
    OVER = 0: If ND = NE Then OVER = 1
    ApplyMove = LNH
End Function

Function Score (p)
    Dim h, s
    s = 0
    For h = 0 To NH - 1
        If OW(h) = p Then s = s + 1
    Next h
    Score = s
End Function

' every hex's undrawn lines, from DR()
Sub CountUndrawn
    Dim h, i
    ND = 0
    For i = 0 To NE - 1
        If DR(i) > 0 Then ND = ND + 1
    Next i
    For h = 0 To NH - 1
        HU(h) = 0
        For i = 0 To 5
            If DR(HE(h, i)) = 0 Then HU(h) = HU(h) + 1
        Next i
    Next h
End Sub

' ============================================================================ robot
' As in src/ai.js. Breathe lets the page draw a frame now and then while the robot thinks, so the avatar keeps
' rocking and the line just drawn keeps animating (the Svelte game thinks in a worker for the same reason).

' Can any hex be closed by a move of at most two lines?
Function AnyLow
    Dim h
    AnyLow = 0
    For h = 0 To NH - 1
        If HU(h) > 0 And HU(h) <= 2 Then AnyLow = 1: Exit Function
    Next h
End Function

' Hexes the player to move can grab in one turn, taking the biggest close each time.
Function Greedy
    Dim tot, bm, bc, i, n, c, nm
    Dim mk(64)
    tot = 0: nm = 0
    Do
        If AnyLow = 0 Then Exit Do
        n = Legal(ML2())
        bm = -1: bc = 0
        For i = 0 To n - 1
            c = Claims(ML2(i))
            If c > bc Then bc = c: bm = ML2(i)
        Next i
        If bm < 0 Then Exit Do
        tot = tot + bc
        TryMove bm: mk(nm) = bm: nm = nm + 1
        If bm >= NP And bc < 2 Then Exit Do
    Loop
    For i = nm - 1 To 0 Step -1: UntryMove mk(i): Next i
    Greedy = tot
End Function

' Hard: take hexes when the turn continues; otherwise give away the fewest over the opponent's whole turn.
Function HardPick (n)
    Dim i, m, c, v, bv, nc
    bv = -1000000000: nc = 0
    For i = 0 To n - 1
        Breathe
        m = ML(i): c = Claims(m)
        If c > 0 And (m < NP Or c >= 2) Then
            v = c + 0.5
        Else
            TryMove m: v = c - Greedy: UntryMove m
        End If
        If v > bv + 0.000000001 Then
            bv = v: CAND(0) = m: nc = 1
        ElseIf Abs(v - bv) < 0.000000001 Then
            CAND(nc) = m: nc = nc + 1
        End If
    Next i
    HardPick = CAND(Int(Rnd * nc))
End Function

' Easy: takes any hex it can, otherwise random. Not easy: also avoids giving a hex away on the next move.
' Even harder: HardPick. Really hard: HardPick until the endgame, then exact play.
Function ChooseMove (lv)
    Dim n, i, j, m, c, bs, nb, mx, low, n2
    n = Legal(ML())
    bs = -1: nb = 0
    For i = 0 To n - 1
        m = ML(i): c = Claims(m)
        If c > bs Then
            bs = c: CAND(0) = m: nb = 1
        ElseIf c = bs Then
            CAND(nb) = m: nb = nb + 1
        End If
    Next i
    If lv = 0 Then
        If bs > 0 Then ChooseMove = CAND(Int(Rnd * nb)) Else ChooseMove = ML(Int(Rnd * n))
        Exit Function
    End If
    If lv = 2 Then ChooseMove = HardPick(n): Exit Function
    If lv = 3 Then
        m = Solve
        If m < 0 Then m = HardPick(n)
        ChooseMove = m
        Exit Function
    End If
    If bs > 0 Then ChooseMove = CAND(Int(Rnd * nb)): Exit Function
    low = 1000000000: nb = 0
    For i = 0 To n - 1
        Breathe
        m = ML(i)
        TryMove m
        mx = 0: n2 = Legal(ML2())
        For j = 0 To n2 - 1
            c = Claims(ML2(j))
            If c > mx Then mx = c
            If mx >= 3 Then Exit For
        Next j
        UntryMove m
        If mx < low Then
            low = mx: CAND(0) = m: nb = 1
        ElseIf mx = low Then
            CAND(nb) = m: nb = nb + 1
        End If
    Next i
    ChooseMove = CAND(Int(Rnd * nb))
End Function

' Exact play for the rest of the game: alpha-beta over the set of undrawn lines (a bitmask over just those
' lines) with a transposition table. A position's value is (hexes the player to move will still get) minus
' (the other's). Returns -1 when there are too many lines or time runs out (then HardPick moves instead).
Function Solve
    Dim n, e, h, j, k, p, v, i, mv, nu, c, bestV, nc, e1, e2
    Solve = -1
    If ND = 0 Then Exit Function
    n = 0
    For e = 0 To NE - 1
        If DR(e) = 0 Then
            SLI(e) = n: SLL(n) = e: n = n + 1
        Else
            SLI(e) = -1
        End If
    Next e
    If n > SOLVE_LINES Then Exit Function
    SFULL = BITV(n) - 1
    For h = 0 To NH - 1
        HMASK(h) = 0
        For j = 0 To 5
            If SLI(HE(h, j)) >= 0 Then HMASK(h) = HMASK(h) + BITV(SLI(HE(h, j)))
        Next j
    Next h
    SPN = 0
    For p = 0 To NP - 1
        e1 = PE1(p): e2 = PE2(p)
        If SLI(e1) >= 0 And SLI(e2) >= 0 Then
            SPM(SPN) = BITV(SLI(e1)) + BITV(SLI(e2))
            SPA(SPN) = PA(p): SPMID(SPN) = PM(p): SPC(SPN) = PC(p): SPID(SPN) = p
            SPHN(SPN) = 0
            For k = 0 To EHN(e1) - 1
                SPH(SPN, SPHN(SPN)) = EH(e1, k): SPHN(SPN) = SPHN(SPN) + 1
            Next k
            For k = 0 To EHN(e2) - 1
                h = EH(e2, k): v = 0
                For j = 0 To EHN(e1) - 1
                    If EH(e1, j) = h Then v = 1
                Next j
                If v = 0 Then SPH(SPN, SPHN(SPN)) = h: SPHN(SPN) = SPHN(SPN) + 1
            Next k
            SPN = SPN + 1
        End If
    Next p
    SSN = n
    For i = 0 To n - 1
        e = SLL(i)
        SSM(i) = BITV(i): SSA(i) = EA(e): SSC(i) = EB(e): SSID(i) = NP + e
        SSHN(i) = EHN(e)
        For k = 0 To EHN(e) - 1: SSH(i, k) = EH(e, k): Next k
    Next i
    For v = 0 To NV - 1
        RTOUCH(v) = Touched(v): AMASK(v) = 0
        For k = 0 To VN(v) - 1
            e = VE(v, k)
            If SLI(e) >= 0 Then AMASK(v) = AMASK(v) + BITV(SLI(e))
        Next k
    Next v
    TTGEN = TTGEN + 1: SNODES = 0: SABORT = 0
    SDEADLINE = Now + SOLVE_MS / 1000
    ' at the root every move gets its exact value (windows just wide enough to tell a tie from a loss),
    ' so equal moves can be picked at random
    k = SMoves(SFULL, RMV())
    bestV = -1000: nc = 0
    For i = 0 To k - 1
        mv = RMV(i): nu = SFULL - SMask(mv): c = SClaims(nu, mv)
        If c > 0 And (mv < 1000 Or c >= 2) Then
            v = c + Search(nu, bestV - c - 1, 64)
        Else
            v = c - Search(nu, -64, c - bestV + 1)
        End If
        If SABORT Then Exit Function
        If v > bestV Then
            bestV = v: CAND(0) = mv: nc = 1
        ElseIf v = bestV Then
            CAND(nc) = mv: nc = nc + 1
        End If
    Next i
    mv = CAND(Int(Rnd * nc))
    If mv < 1000 Then Solve = SPID(mv) Else Solve = SSID(mv - 1000)
End Function

Function SMask (mv)
    If mv < 1000 Then SMask = SPM(mv) Else SMask = SSM(mv - 1000)
End Function

Function SOk (v, dl)
    SOk = 0
    If RTOUCH(v) Then
        SOk = 1
    ElseIf (AMASK(v) And dl) <> 0 Then
        SOk = 1
    End If
End Function

' the same rules as Legal, on masks (u = undrawn lines): a dot touches a line drawn before the search or since
Function SMoves (u, o())
    Dim dl, n, k
    dl = SFULL - u: n = 0
    For k = 0 To SPN - 1
        If (u And SPM(k)) = SPM(k) Then
            If SOk(SPA(k), dl) Or SOk(SPMID(k), dl) Or SOk(SPC(k), dl) Then o(n) = k: n = n + 1
        End If
    Next k
    If n = 0 Then
        For k = 0 To SSN - 1
            If (u And SSM(k)) <> 0 Then
                If SOk(SSA(k), dl) Or SOk(SSC(k), dl) Then o(n) = 1000 + k: n = n + 1
            End If
        Next k
    End If
    If n = 0 Then
        For k = 0 To SSN - 1
            If (u And SSM(k)) <> 0 Then o(n) = 1000 + k: n = n + 1
        Next k
    End If
    SMoves = n
End Function

Function SClaims (nu, mv)
    Dim c, j, s
    c = 0
    If mv < 1000 Then
        For j = 0 To SPHN(mv) - 1
            If (HMASK(SPH(mv, j)) And nu) = 0 Then c = c + 1
        Next j
    Else
        s = mv - 1000
        For j = 0 To SSHN(s) - 1
            If (HMASK(SSH(s, j)) And nu) = 0 Then c = c + 1
        Next j
    End If
    SClaims = c
End Function

Function Search (u, alpha, beta)
    Dim hit, v, f, a0, n, i, j, best, nu, c, t
    Dim mv(64), cc(64)
    Search = 0
    If u = 0 Then Exit Function
    SNODES = SNODES + 1
    If (SNODES Mod 256) = 0 Then
        If Now > SDEADLINE Then SABORT = 1
        Breathe
    End If
    If SABORT Then Exit Function
    If TTG(u) = TTGEN Then
        hit = TTV(u): v = Int(hit / 4) - 64: f = hit - 4 * Int(hit / 4)
        If f = 0 Then Search = v: Exit Function
        If f = 1 Then
            alpha = MaxOf(alpha, v)
        Else
            beta = MinOf(beta, v)
        End If
        If alpha >= beta Then Search = v: Exit Function
    End If
    a0 = alpha
    n = SMoves(u, mv())
    For i = 0 To n - 1: cc(i) = SClaims(u - SMask(mv(i)), mv(i)): Next i
    ' claiming moves first: they decide most cutoffs
    For i = 1 To n - 1
        c = cc(i): t = mv(i): j = i - 1
        Do While j >= 0
            If cc(j) >= c Then Exit Do
            cc(j + 1) = cc(j): mv(j + 1) = mv(j): j = j - 1
        Loop
        cc(j + 1) = c: mv(j + 1) = t
    Next i
    best = -1000
    For i = 0 To n - 1
        nu = u - SMask(mv(i)): c = cc(i)
        If c > 0 And (mv(i) < 1000 Or c >= 2) Then
            v = c + Search(nu, alpha - c, beta - c)
        Else
            v = c - Search(nu, c - beta, c - alpha)
        End If
        If SABORT Then Exit Function
        If v > best Then best = v
        If v > alpha Then alpha = v
        If alpha >= beta Then Exit For
    Next i
    If best <= a0 Then
        f = 2
    ElseIf best >= beta Then
        f = 1
    Else
        f = 0
    End If
    TTG(u) = TTGEN: TTV(u) = (best + 64) * 4 + f
    Search = best
End Function

' ============================================================================ the pencil kit
' QBJS draws through an HTML canvas; these SUBs reach the parts of it that BASIC's own LINE and CIRCLE don't:
' paths with curves, line widths and dashes, colored-pencil pattern fills, the pencil and crayon filters (the
' same SVG filters as the Svelte game's Defs), rotation and fading, the handwriting font, and offscreen layers.
' Everything is in the game's 450 x 800 frame; the kit scales it to the window and the screen's pixel density.
' Colors are CSS color strings. This is the only part written in JavaScript, as QBJS's own libraries do it.

Sub KitInit (fontData$, cursorSvg$, deskSvg$)
    $If Javascript Then
    const DH = window.DH = {};
    DH.cv = QB.getImage(0);
    DH.cont = document.getElementById("gx-container") || DH.cv.parentNode;
    DH.layers = {};
    DH.patterns = {};
    DH.taps = [];
    DH.hx = -1; DH.hy = -1; DH.mouse = false;
    DH.R = 1; DH.s = 1; DH.key = "";
    DH.ctx = DH.cv.getContext("2d");

    // the handwriting font (Architects Daughter), carried in the program
    try {
        const ff = new FontFace("AD", "url(data:font/woff2;base64," + fontData + ")");
        await ff.load();
        document.fonts.add(ff);
    } catch (e) { console.warn("font", e); }

    // the walnut desk around the pad, the shadow under the pad, the pencil cursor
    const cs = DH.cont.style;
    cs.backgroundColor = "#4a3a2e";
    cs.backgroundImage = `url("data:image/svg+xml;base64,${btoa(deskSvg)}")`;
    cs.backgroundSize = "cover";
    cs.backgroundPosition = "center";
    cs.border = "0";
    cs.overflow = "hidden";
    if (getComputedStyle(DH.cont).position === "static") cs.position = "relative";
    const v = DH.cv.style;
    v.border = "0";
    v.display = "block";
    v.margin = "0 auto";
    v.boxShadow = "0 2px 14px #3c463240";
    v.touchAction = "none";
    v.cursor = `url("data:image/svg+xml;base64,${btoa(cursorSvg)}") 2 30, auto`;
    v.outline = "none";
    DH.cv.style.background = "#f1f5ea";
    try { document.title = "Dots and Hexes"; } catch (e) {}

    // the filters, made again whenever the pixel density changes
    DH.svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    DH.svg.setAttribute("style", "position:absolute;width:0;height:0;pointer-events:none");
    DH.svg.setAttribute("aria-hidden", "true");
    document.body.appendChild(DH.svg);

    // taps, in the coordinates of the frame; and where the mouse is, for hover
    const at = (e) => {
        const r = DH.cv.getBoundingClientRect();
        return [(e.clientX - r.left) / DH.s, (e.clientY - r.top) / DH.s];
    };
    DH.cv.addEventListener("pointerdown", (e) => {
        e.preventDefault();
        if (DH.wake) DH.wake();
        const p = at(e);
        DH.taps.push(p);
        DH.mouse = e.pointerType === "mouse";
        DH.hx = DH.mouse ? p[0] : -1; DH.hy = DH.mouse ? p[1] : -1;
        DH.down = true;
    });
    DH.cv.addEventListener("pointermove", (e) => {
        DH.mouse = e.pointerType === "mouse";
        if (!DH.mouse) return;
        const p = at(e);
        DH.hx = p[0]; DH.hy = p[1];
    });
    DH.cv.addEventListener("pointerleave", () => { DH.hx = -1; DH.hy = -1; });
    window.addEventListener("pointerup", () => { DH.down = false; });
    DH.cv.addEventListener("contextmenu", (e) => e.preventDefault());
    DH.cv.addEventListener("dblclick", (e) => e.preventDefault());

    // fit the pad to its container: never larger than 450 x 800, as sharp as the screen allows
    DH.fit = () => {
        const cw = DH.cont.clientWidth || window.innerWidth;
        const ch = DH.cont.clientHeight || window.innerHeight;
        let s = Math.min(1, cw / 450, ch / 800);
        if (!(s > 0.05)) s = 1;
        const dpr = window.devicePixelRatio || 1;
        const pw = Math.round(450 * s * dpr), ph = Math.round(800 * s * dpr);
        const key = pw + "x" + ph;
        DH.cv.style.width = 450 * s + "px";
        DH.cv.style.height = 800 * s + "px";
        DH.cv.style.marginTop = Math.max(0, Math.floor((ch - 800 * s) / 2)) + "px";
        if (key === DH.key) return 0;
        DH.key = key;
        DH.s = s;
        DH.cv.width = pw; DH.cv.height = ph;
        DH.R = pw / 450;
        DH.makeFilters();
        DH.makePatterns();
        return 1;
    };

    DH.makeFilters = () => {
        const R = DH.R;
        const turb = (id, f, sc, seed) =>
            `<filter id="${id}" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">` +
            `<feTurbulence type="fractalNoise" baseFrequency="${f / R}" numOctaves="2" seed="${seed}" result="n"/>` +
            `<feDisplacementMap in="SourceGraphic" in2="n" scale="${sc * R}" xChannelSelector="R" yChannelSelector="G"/></filter>`;
        DH.svg.innerHTML = "<defs>" + turb("dh-pencil", 0.9, 2.2, 9) + turb("dh-crayon", 1.4, 4, 5) +
            `<filter id="dh-grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="${0.75 / R}"` +
            ` numOctaves="3" stitchTiles="stitch"/><feColorMatrix type="saturate" values="0"/>` +
            `<feComponentTransfer><feFuncA type="table" tableValues="0 0.06"/></feComponentTransfer></filter></defs>`;
    };

    // a light wash under a zigzag scribble, 10 x 6 px, slanted; the two players slant opposite ways
    DH.makePatterns = () => {
        const R = DH.R;
        const one = (id, color, angle) => {
            const t = document.createElement("canvas");
            t.width = Math.round(10 * R); t.height = Math.round(6 * R);
            const c = t.getContext("2d");
            c.scale(t.width / 10, t.height / 6);
            c.globalAlpha = 0.22; c.fillStyle = color; c.fillRect(0, 0, 10, 6);
            c.globalAlpha = 0.65; c.strokeStyle = color; c.lineWidth = 1.6; c.lineJoin = "round";
            c.beginPath(); c.moveTo(0, 5); c.lineTo(2.5, 1); c.lineTo(5, 5); c.lineTo(7.5, 1); c.lineTo(10, 5); c.stroke();
            const p = DH.ctx.createPattern(t, "repeat");
            p.setTransform(new DOMMatrix().rotate(angle).scale(10 / t.width, 6 / t.height));
            DH.patterns[id] = p;
        };
        one("fill1", "#2a63c4", 24);
        one("fill2", "#e07a1f", -24);
        one("fill3", "#d6a400", -24);
    };

    DH.target = (id) => {
        const c = id === "screen" ? DH.cv : DH.layers[id];
        DH.tc = c;
        DH.ctx = c.getContext("2d");
        DH.ctx.setTransform(DH.R, 0, 0, DH.R, 0, 0);
        DH.ctx.globalAlpha = 1;
        DH.ctx.filter = "none";
        DH.ctx.setLineDash([]);
    };

    // drawing on a layer for a while, then back to whatever was being drawn, as it was
    DH.stack = [];
    DH.push = (id) => { DH.stack.push([DH.ctx, DH.tc]); DH.target(id); };
    DH.pop = () => { const p = DH.stack.pop(); if (p) { DH.ctx = p[0]; DH.tc = p[1]; } };

    DH.layer = (id, w, h) => {
        let c = DH.layers[id];
        if (!c) { c = document.createElement("canvas"); DH.layers[id] = c; }
        const pw = Math.max(1, Math.ceil(w * DH.R)), ph = Math.max(1, Math.ceil(h * DH.R));
        if (c.width !== pw || c.height !== ph) { c.width = pw; c.height = ph; }
        const g = c.getContext("2d");
        g.setTransform(1, 0, 0, 1, 0, 0);
        g.globalAlpha = 1;
        g.filter = "none";
        g.clearRect(0, 0, pw, ph);
        c.lw = w; c.lh = h;
    };

    DH.paint = (style) => DH.patterns[style] || style;

    // text: x, y the baseline; align 0 left, 1 center, 2 right; spacing in px between letters
    DH.text = (s, x, y, size, color, align, spacing) => {
        const c = DH.ctx;
        c.font = size + "px AD";
        c.fillStyle = color;
        c.textBaseline = "alphabetic";
        if (!spacing) {
            c.textAlign = align === 1 ? "center" : align === 2 ? "right" : "left";
            c.fillText(s, x, y);
            c.textAlign = "left";
            return;
        }
        const w = DH.textW(s, size, spacing);
        let cx = align === 1 ? x - w / 2 : align === 2 ? x - w : x;
        c.textAlign = "left";
        for (const ch of s) {
            c.fillText(ch, cx, y);
            cx += c.measureText(ch).width + spacing;
        }
    };

    DH.textW = (s, size, spacing) => {
        const c = DH.ctx;
        c.font = size + "px AD";
        if (!spacing) return c.measureText(s).width;
        let w = 0;
        for (const ch of s) w += c.measureText(ch).width + spacing;
        return w;
    };

    // the splash: the BMG logo on red, over the whole output, as in the Svelte game
    DH.splash = (data) => {
        const d = document.createElement("div");
        const cw = DH.cont.clientWidth || window.innerWidth, ch = DH.cont.clientHeight || window.innerHeight;
        const size = Math.min(300, Math.min(cw, ch) * 0.6);
        d.style.cssText = "position:absolute;left:0;top:0;width:100%;height:100%;z-index:300;" +
            "background-color:#8a0000;background-image:radial-gradient(transparent, black 100%);transition:background-color .3s, opacity .3s;";
        const im = document.createElement("div");
        im.style.cssText = "width:100%;height:100%;background:url(data:image/webp;base64," + data + ") center / " + size + "px no-repeat;";
        d.appendChild(im);
        d.addEventListener("pointerdown", (e) => { e.preventDefault(); DH.splashTapped = 1; d.style.backgroundColor = "#500000"; });
        DH.cont.appendChild(d);
        DH.splashEl = d;
    };
    DH.splashOff = () => {
        const d = DH.splashEl;
        if (!d) return;
        d.style.opacity = "0";
        d.style.pointerEvents = "none";
        setTimeout(() => d.remove(), 320);
        DH.splashEl = null;
    };
    $End If
End Sub

' Fits the pad to the window. Returns 1 when the canvas changed size, so the cached layers must be drawn again.
Function KitFit
    $If Javascript Then
    KitFit = DH.fit();
    $End If
End Function

' seconds, for animations
Function Now
    $If Javascript Then
    Now = performance.now() / 1000;
    $End If
End Function

' 1 when the system asks for reduced motion (then, as in the Svelte game's CSS, lines appear without being
' drawn, claimed hexes without popping, avatars don't rock, and buttons and choices don't bounce)
Function ReducedMotion
    $If Javascript Then
    ReducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches ? 1 : 0;
    $End If
End Function

Function TapCount
    $If Javascript Then
    TapCount = DH.taps.length;
    $End If
End Function

' the oldest tap: TapX, TapY, then TapDone drops it
Function TapX
    $If Javascript Then
    TapX = DH.taps.length ? DH.taps[0][0] : -1;
    $End If
End Function

Function TapY
    $If Javascript Then
    TapY = DH.taps.length ? DH.taps[0][1] : -1;
    $End If
End Function

Sub TapDone
    $If Javascript Then
    DH.taps.shift();
    $End If
End Sub

Sub TapsClear
    $If Javascript Then
    DH.taps.length = 0;
    $End If
End Sub

' where the mouse hovers (-1 when it doesn't, or on touch screens)
Function HoverX
    $If Javascript Then
    HoverX = DH.hx;
    $End If
End Function

Function HoverY
    $If Javascript Then
    HoverY = DH.hy;
    $End If
End Function

Function PointerDown
    $If Javascript Then
    PointerDown = DH.down ? 1 : 0;
    $End If
End Function

Sub SplashShow (img$)
    $If Javascript Then
    DH.splash(img);
    $End If
End Sub

Sub SplashHide
    $If Javascript Then
    DH.splashOff();
    $End If
End Sub

Function SplashTapped
    $If Javascript Then
    SplashTapped = DH.splashTapped ? 1 : 0;
    DH.splashTapped = 0;
    $End If
End Function

' ---------------------------------------------------------------------------- targets and layers

' draw on "screen", or on a layer made with KLayer
Sub KTarget (id$)
    $If Javascript Then
    DH.target(id);
    $End If
End Sub

' draws on layer id$ until KPop, then goes back to what was being drawn, as it was
Sub KPush (id$)
    $If Javascript Then
    DH.push(id);
    $End If
End Sub

Sub KPop
    $If Javascript Then
    DH.pop();
    $End If
End Sub

' a layer w x h (frame px), cleared
Sub KLayer (id$, w, h)
    $If Javascript Then
    DH.layer(id, w, h);
    $End If
End Sub

Function KHas (id$)
    $If Javascript Then
    KHas = DH.layers[id] ? 1 : 0;
    $End If
End Function

Sub KForget (id$)
    $If Javascript Then
    delete DH.layers[id];
    $End If
End Sub

' every layer whose name starts with prefix$ (all of them for "")
Sub KForgetAll (prefix$)
    $If Javascript Then
    for (const k of Object.keys(DH.layers)) if (k.startsWith(prefix)) delete DH.layers[k];
    $End If
End Sub

' copies layer id$ with its top left at (x, y), through a filter: "", "pencil" or "crayon"
Sub KBlit (id$, x, y, filter$)
    $If Javascript Then
    const c = DH.layers[id];
    if (!c) return;
    const g = DH.ctx;
    g.filter = filter ? "url(#dh-" + filter + ")" : "none";
    g.drawImage(c, x, y, c.lw, c.lh);
    g.filter = "none";
    $End If
End Sub

' the paper grain over a rectangle
Sub KGrain (x, y, w, h)
    $If Javascript Then
    const g = DH.ctx;
    g.save();
    g.filter = "url(#dh-grain)";
    g.fillStyle = "#000";
    g.fillRect(x, y, w, h);
    g.restore();
    $End If
End Sub

Sub KClear
    $If Javascript Then
    const g = DH.ctx;
    g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, DH.tc.width, DH.tc.height); g.restore();
    $End If
End Sub

' ---------------------------------------------------------------------------- state

Sub KSave
    $If Javascript Then
    DH.ctx.save();
    $End If
End Sub

Sub KRestore
    $If Javascript Then
    DH.ctx.restore();
    $End If
End Sub

Sub KTranslate (x, y)
    $If Javascript Then
    DH.ctx.translate(x, y);
    $End If
End Sub

Sub KRotate (deg)
    $If Javascript Then
    DH.ctx.rotate(deg * Math.PI / 180);
    $End If
End Sub

Sub KScale (sx, sy)
    $If Javascript Then
    DH.ctx.scale(sx, sy);
    $End If
End Sub

' fades what follows (multiplies the current opacity)
Sub KAlpha (a)
    $If Javascript Then
    DH.ctx.globalAlpha *= Math.max(0, Math.min(1, a));
    $End If
End Sub

' a soft shadow under what follows, in frame px; KShadow "", 0, 0, 0 ends it
Sub KShadow (c$, blur, ox, oy)
    $If Javascript Then
    const g = DH.ctx, R = DH.R;
    g.shadowColor = c || "transparent"; g.shadowBlur = blur * R; g.shadowOffsetX = ox * R; g.shadowOffsetY = oy * R;
    $End If
End Sub

' ---------------------------------------------------------------------------- paths

Sub KBegin
    $If Javascript Then
    DH.ctx.beginPath();
    $End If
End Sub

Sub KMove (x, y)
    $If Javascript Then
    DH.ctx.moveTo(x, y);
    $End If
End Sub

Sub KLine (x, y)
    $If Javascript Then
    DH.ctx.lineTo(x, y);
    $End If
End Sub

Sub KQuad (cx, cy, x, y)
    $If Javascript Then
    DH.ctx.quadraticCurveTo(cx, cy, x, y);
    $End If
End Sub

Sub KBez (c1x, c1y, c2x, c2y, x, y)
    $If Javascript Then
    DH.ctx.bezierCurveTo(c1x, c1y, c2x, c2y, x, y);
    $End If
End Sub

' an arc around (x, y), from a0 to a1 degrees (clockwise from 3 o'clock)
Sub KArc (x, y, r, a0, a1)
    $If Javascript Then
    DH.ctx.arc(x, y, Math.max(0, r), a0 * Math.PI / 180, a1 * Math.PI / 180, a1 < a0);
    $End If
End Sub

Sub KEllipseArc (x, y, rx, ry, a0, a1)
    $If Javascript Then
    DH.ctx.ellipse(x, y, Math.max(0, rx), Math.max(0, ry), 0, a0 * Math.PI / 180, a1 * Math.PI / 180, a1 < a0);
    $End If
End Sub

Sub KRect (x, y, w, h)
    $If Javascript Then
    DH.ctx.rect(x, y, w, h);
    $End If
End Sub

Sub KClose
    $If Javascript Then
    DH.ctx.closePath();
    $End If
End Sub

' strokes the path: width w, round ends and joins
Sub KStroke (c$, w)
    $If Javascript Then
    const g = DH.ctx;
    g.strokeStyle = DH.paint(c); g.lineWidth = w; g.lineCap = "round"; g.lineJoin = "round";
    g.stroke();
    $End If
End Sub

' dashes for the strokes that follow; KDash 0, 0 ends them
Sub KDash (a, b)
    $If Javascript Then
    DH.ctx.setLineDash(a > 0 ? [a, b] : []);
    $End If
End Sub

' fills the path with a color, or a pattern: "fill1", "fill2", "fill3"
Sub KFill (c$)
    $If Javascript Then
    DH.ctx.fillStyle = DH.paint(c);
    DH.ctx.fill();
    $End If
End Sub

Sub KClip
    $If Javascript Then
    DH.ctx.clip();
    $End If
End Sub

Sub KFillRect (x, y, w, h, c$)
    $If Javascript Then
    DH.ctx.fillStyle = DH.paint(c);
    DH.ctx.fillRect(x, y, w, h);
    $End If
End Sub

Sub KDisc (x, y, r, c$)
    $If Javascript Then
    const g = DH.ctx;
    g.beginPath(); g.arc(x, y, Math.max(0, r), 0, 2 * Math.PI); g.fillStyle = DH.paint(c); g.fill();
    $End If
End Sub

' ---------------------------------------------------------------------------- text

' s$ in the handwriting font, size px, its baseline at y; align 0 left, 1 center, 2 right
Sub KText (s$, x, y, size, c$, align)
    $If Javascript Then
    DH.text(s, x, y, size, c, align, 0);
    $End If
End Sub

' letter-spaced (the uppercase labels)
Sub KTextSp (s$, x, y, size, c$, align, spacing)
    $If Javascript Then
    DH.text(s, x, y, size, c, align, spacing);
    $End If
End Sub

Function KTextW (s$, size)
    $If Javascript Then
    KTextW = DH.textW(s, size, 0);
    $End If
End Function

Function KTextWSp (s$, size, spacing)
    $If Javascript Then
    KTextWSp = DH.textW(s, size, spacing);
    $End If
End Function

' ============================================================================ sound
' The sound effects and the music are made here with Web Audio, as in Dark Matter and Off by One: oscillators and
' filtered noise through a little reverb. No files: nothing to load and nothing to license. The music is a soft
' loop in C major (plucked arpeggios over a pad and a bass), so the chimes, all on its notes, sit in it.

Sub SoundInit
    $If Javascript Then
    const A = DH.audio = { ctx: null, kit: null, sfxOn: 1 };

    // the parts a sound is made of, for one context
    const kitFor = (ctx) => {
        const master = ctx.createDynamicsCompressor();
        master.threshold.value = -8; master.knee.value = 6; master.ratio.value = 10;
        master.attack.value = 0.003; master.release.value = 0.15;
        master.connect(ctx.destination);
        const out = ctx.createGain();
        out.gain.value = 2.2;
        out.connect(master);

        // the reverb: two channels of noise dying away
        const rate = ctx.sampleRate;
        const imp = ctx.createBuffer(2, Math.round(2.2 * rate), rate);
        for (let ch = 0; ch < 2; ch++) {
            const d = imp.getChannelData(ch);
            for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 4);
        }
        const reverb = ctx.createConvolver();
        reverb.buffer = imp;
        reverb.connect(out);

        const noiseBuf = ctx.createBuffer(1, rate * 2, rate);
        const nd = noiseBuf.getChannelData(0);
        for (let i = 0; i < nd.length; i++) nd[i] = Math.random() * 2 - 1;

        // at: seconds from now; vol: the peak, reached after attack, dying away over the rest of dur
        const envelope = ({ at = 0, dur, vol, attack = 0.004, pan = 0, wet = 0.2, dest = out }) => {
            const t = ctx.currentTime + at;
            const g = ctx.createGain();
            g.gain.setValueAtTime(0, t);
            g.gain.linearRampToValueAtTime(vol, t + attack);
            g.gain.exponentialRampToValueAtTime(0.0001, t + Math.max(dur, attack + 0.01));
            const p = ctx.createStereoPanner();
            p.pan.value = pan;
            g.connect(p).connect(dest);
            if (wet) {
                const s = ctx.createGain();
                s.gain.value = wet;
                p.connect(s).connect(reverb);
            }
            return { g, t, end: t + dur + 0.05 };
        };

        const sweep = (param, t, { f, to = f, glide, dur }) => {
            param.setValueAtTime(f, t);
            if (to !== f) param.exponentialRampToValueAtTime(to, t + (glide ?? dur));
        };

        const tone = ({ f, to, glide, type = "sine", dur, vol = 0.05, at, attack, pan, wet, dest }) => {
            const { g, t, end } = envelope({ at, dur, vol, attack, pan, wet, dest });
            const o = ctx.createOscillator();
            o.type = type;
            sweep(o.frequency, t, { f, to, glide, dur });
            o.connect(g);
            o.start(t);
            o.stop(end);
        };

        // a rush of noise through a band-pass filter; q: how narrow
        const noise = ({ f, to, glide, q = 1.2, dur, vol = 0.05, at, attack = dur / 3, pan, wet, dest }) => {
            const { g, t, end } = envelope({ at, dur, vol, attack, pan, wet, dest });
            const src = ctx.createBufferSource();
            const bp = ctx.createBiquadFilter();
            src.buffer = noiseBuf;
            src.loop = true;
            bp.type = "bandpass";
            bp.Q.value = q;
            sweep(bp.frequency, t, { f, to, glide, dur });
            src.connect(bp).connect(g);
            src.start(t, Math.random() * 1.5);
            src.stop(end);
        };

        // a bell: a note with a fainter, inharmonic partial over it
        const bell = ({ f, vol = 0.05, dur = 0.4, ...rest }) => {
            tone({ f, vol, dur, type: "triangle", ...rest });
            tone({ f: f * 2.76, vol: vol * 0.22, dur: dur * 0.45, ...rest });
        };

        // a chime: a note with a bright partial a twelfth up, and a copy a few cents sharp, for a shimmer
        const chime = (f, at, dur, vol) => {
            tone({ f, dur, vol, at, type: "triangle", wet: 0.45 });
            tone({ f: f * 1.004, dur, vol: vol * 0.5, at, type: "triangle", wet: 0.45 });
            tone({ f: f * 3, dur: dur * 0.3, vol: vol * 0.3, at, wet: 0.45 });
        };

        return { ctx, out, master, reverb, tone, noise, bell, chime };
    };

    // the notes, by name
    const N = { G4: 392, C5: 523.25, D5: 587.33, E5: 659.25, G5: 783.99, A5: 880, B5: 987.77, C6: 1046.5, D6: 1174.66,
        E6: 1318.51, G6: 1567.98, A6: 1760, C7: 2093, D7: 2349.32, E7: 2637.02, G7: 3135.96 };

    // a pencil drawing a line on paper: a papery rush, a little brighter for blue than for orange
    const pencil = (k, p) => {
        const hi = p === 1;
        k.noise({ f: hi ? 3600 : 2600, to: hi ? 2900 : 2100, q: 0.9, dur: 0.3, attack: 0.04, vol: 0.13, pan: hi ? -0.15 : 0.15, wet: 0.08 });
        k.noise({ f: 7000, q: 2.2, dur: 0.24, attack: 0.03, vol: 0.035, wet: 0 });
        k.tone({ f: hi ? 2600 : 2000, to: hi ? 2200 : 1700, dur: 0.02, type: "triangle", vol: 0.05, wet: 0 });
        k.tone({ f: hi ? N.G6 : N.D6, dur: 0.18, vol: 0.012, at: 0.22, wet: 0.3 });
    };

    const run = (k, notes, gap, dur, vol) => notes.forEach((f, i) => k.chime(f, i * gap, dur - i * gap * 0.5, vol));

    const voices = {
        // a button pressed, or a dot picked: a soft, woody click
        tap: (k) => {
            k.tone({ f: 1700, to: 1250, dur: 0.04, type: "triangle", vol: 0.16, wet: 0.05 });
            k.noise({ f: 4200, q: 1.5, dur: 0.03, attack: 0.003, vol: 0.04, wet: 0 });
        },
        // a card coming up, or a choice springing back: a plop
        plop: (k) => {
            k.tone({ f: 460, to: 190, glide: 0.09, dur: 0.17, vol: 0.17, wet: 0.2 });
            k.tone({ f: 920, to: 380, glide: 0.06, dur: 0.08, vol: 0.03, wet: 0.2 });
        },
        line1: (k) => pencil(k, 1),
        line2: (k) => pencil(k, 2),
        // a hex claimed: two bell notes up, a pair for each player
        score1: (k) => {
            k.bell({ f: N.C6, dur: 0.35, vol: 0.06, wet: 0.35 });
            k.bell({ f: N.G6, dur: 0.6, vol: 0.06, at: 0.08, wet: 0.35 });
        },
        score2: (k) => {
            k.bell({ f: N.G5, dur: 0.35, vol: 0.065, wet: 0.35 });
            k.bell({ f: N.D6, dur: 0.6, vol: 0.065, at: 0.08, wet: 0.35 });
        },
        // a new game: the dice rattling, then settling
        dice: (k) => {
            const hits = [0, 0.05, 0.11, 0.16, 0.23, 0.29, 0.37, 0.48];
            hits.forEach((at, i) => {
                const v = i < 6 ? 1 : 0.6;
                k.tone({ f: 700 + Math.random() * 700, to: 500, dur: 0.035, type: "triangle", vol: 0.1 * v, at, wet: 0.12 });
                k.noise({ f: 2400 + Math.random() * 1600, q: 2, dur: 0.025, attack: 0.002, vol: 0.06 * v, at, wet: 0.05 });
            });
        },
        // the switch to single lines: a quick run up
        singles: (k) => run(k, [N.G5, N.C6, N.D6, N.G6], 0.05, 0.8, 0.045),
        // the sfx turned on: a tiny run
        sfxon: (k) => run(k, [N.G6, N.C7, N.D7], 0.03, 0.3, 0.035),
        // you won: chimes running up and ringing on together, over a bass gliding up an octave
        won: (k) => {
            [[N.G5, 0], [N.C6, 0.1], [N.D6, 0.22], [N.E6, 0.3], [N.G6, 0.38]].forEach(([f, at]) => k.chime(f, at, 1.7 - at, 0.05));
            k.tone({ f: 130.81, to: 261.63, glide: 0.35, dur: 0.8, type: "triangle", vol: 0.06, attack: 0.02, wet: 0.2 });
        },
        // you lost (or resigned): a sigh, down
        lost: (k) => {
            k.tone({ f: N.G4 / 1, to: N.C5 / 2, glide: 0.6, dur: 1, type: "triangle", vol: 0.08, attack: 0.02, wet: 0.4 });
            k.tone({ f: N.G4 / 2, to: N.C5 / 4, glide: 0.6, dur: 1, vol: 0.06, attack: 0.02, wet: 0.3 });
        },
        // a draw: the same note twice, even, and a soft one over it
        draw: (k) => {
            k.bell({ f: N.G5, dur: 0.5, vol: 0.055, wet: 0.4 });
            k.bell({ f: N.G5, dur: 0.5, vol: 0.055, at: 0.24, wet: 0.4 });
            k.bell({ f: N.C6, dur: 0.9, vol: 0.035, at: 0.48, wet: 0.5 });
        },
        // a friend game won: a bright run for blue, a warmer one for orange
        player1wins: (k) => {
            [[N.C6, 0], [N.E6, 0.09], [N.G6, 0.18], [N.C7, 0.3]].forEach(([f, at]) => k.chime(f, at, 1.6 - at, 0.045));
            k.tone({ f: 130.81, to: 261.63, glide: 0.3, dur: 0.7, type: "triangle", vol: 0.05, attack: 0.02, wet: 0.2 });
        },
        player2wins: (k) => {
            [[N.G5, 0], [N.B5, 0.09], [N.D6, 0.18], [N.G6, 0.3]].forEach(([f, at]) => k.chime(f, at, 1.6 - at, 0.05));
            k.tone({ f: 98, to: 196, glide: 0.3, dur: 0.7, type: "triangle", vol: 0.05, attack: 0.02, wet: 0.2 });
        },
        // the stats wiped: a sweep all the way down
        whoosh: (k) => {
            k.tone({ f: 1600, to: 180, glide: 0.4, dur: 0.45, type: "triangle", vol: 0.06, wet: 0.3 });
            k.noise({ f: 2200, to: 300, q: 1.2, dur: 0.4, attack: 0.02, vol: 0.07, wet: 0.2 });
        }
    };

    // Each voice as loud as it should be next to the others, balanced by DH.measure as Dark Matter balances its own:
    // an ending near -19 dB, a claim or a cue about -25 to -29, a pencil line about -31, a tap about -40.
    const VOL = { tap: 1.8, plop: 1.2, line1: 1.7, line2: 2.3, won: 1.4, lost: 1.5, player1wins: 1.45, player2wins: 1.4,
        singles: 1.2, draw: 2, whoosh: 1.8, dice: 1.1 };
    const scaled = (k, g) => ({ ...k,
        tone: (o) => k.tone({ ...o, vol: (o.vol ?? 0.05) * g }),
        noise: (o) => k.noise({ ...o, vol: (o.vol ?? 0.05) * g }),
        bell: (o) => k.bell({ ...o, vol: (o.vol ?? 0.05) * g }),
        chime: (f, at, dur, vol) => k.chime(f, at, dur, vol * g) });
    const play = (k, name) => voices[name](scaled(k, VOL[name] ?? 1));

    // The context starts on a tap, as browsers require; till then nothing plays.
    DH.wake = () => {
        if (!A.ctx) {
            try {
                A.ctx = new (window.AudioContext || window.webkitAudioContext)();
                A.kit = kitFor(A.ctx);
                M.setup();
            } catch (e) { A.ctx = null; }
        }
        if (A.ctx && A.ctx.state !== "running") A.ctx.resume().catch(() => {});
    };

    // a voice rendered offline (for checking how loud it is): its peak and loudness in dB
    DH.measure = async (name) => {
        const rate = 44100;
        const ctx = new OfflineAudioContext(2, rate * 3, rate);
        play(kitFor(ctx), name);
        const buf = await ctx.startRendering();
        const d = buf.getChannelData(0);
        let peak = 0, sum = 0;
        for (let i = 0; i < d.length; i++) { const v = Math.abs(d[i]); if (v > peak) peak = v; sum += d[i] * d[i]; }
        // loudness over the part that sounds: the 300 ms around the loudest moment
        let best = 0;
        const win = Math.round(rate * 0.3);
        for (let i = 0; i + win < d.length; i += 2205) { let s2 = 0; for (let j = i; j < i + win; j += 4) s2 += d[j] * d[j]; best = Math.max(best, s2 / (win / 4)); }
        const db = (x) => Math.round(20 * Math.log10(x + 1e-9) * 10) / 10;
        return { name, peak: db(peak), loud: db(Math.sqrt(best)) };
    };

    DH.sfx = (name) => {
        if (!A.sfxOn || !A.kit || A.ctx.state !== "running" || !voices[name]) return;
        play(A.kit, name);
    };

    // ------------------------------------------------------------------ the music
    // 78 beats a minute, in eighths; eight bars, two to a chord: C, A minor, F, G. Each chord has a pad, a bass
    // on beats one and three, and a plucked arpeggio that changes a little every time round.
    const M = DH.music = { on: false, focus: true, next: 0, step: 0, timer: 0, gain: null };
    const STEP = 60 / 78 / 2;
    // the music, at the Svelte game's volume (0.4) of a level that sits it under the effects (about -26 dB)
    const MUSIC_LEVEL = 0.4 * 6;
    const midi = (m) => 440 * Math.pow(2, (m - 69) / 12);
    const CHORDS = [
        { root: 36, tones: [60, 64, 67, 72] },
        { root: 33, tones: [57, 60, 64, 69] },
        { root: 29, tones: [57, 60, 65, 69] },
        { root: 31, tones: [59, 62, 67, 71] }
    ];
    const PATTERNS = [
        [0, -1, 1, 2, -1, 1, 3, -1, 2, -1, 1, 0, -1, 2, -1, -1],
        [2, -1, 1, -1, 3, 2, -1, 1, 0, -1, 1, 2, -1, -1, 1, -1],
        [0, 1, -1, 2, -1, 3, -1, 2, 1, -1, -1, 0, -1, 1, 2, -1]
    ];

    M.setup = () => {
        const k = A.kit, ctx = A.ctx;
        M.gain = ctx.createGain();
        M.gain.gain.value = 0;
        M.lp = ctx.createBiquadFilter();
        M.lp.type = "lowpass"; M.lp.frequency.value = 2400;
        M.gain.connect(M.lp).connect(k.master);
        const s = ctx.createGain();
        s.gain.value = 0.35;
        M.gain.connect(s).connect(k.reverb);
        M.apply();
    };

    const pluck = (k, f, t, vol) => {
        const at = t - A.ctx.currentTime;
        k.tone({ f, dur: 1.4, vol, at, attack: 0.006, wet: 0, dest: M.gain });
        k.tone({ f: f * 2, dur: 0.35, vol: vol * 0.25, at, attack: 0.004, wet: 0, dest: M.gain });
        k.tone({ f: f * 3.01, dur: 0.12, vol: vol * 0.08, at, attack: 0.002, wet: 0, dest: M.gain });
    };

    const playStep = (i, t) => {
        const k = A.kit;
        const bar = Math.floor(i / 8) % 8;
        const chord = CHORDS[Math.floor(bar / 2)];
        const inBar = i % 8;
        const loop = Math.floor(i / 64);
        const at = t - A.ctx.currentTime;
        // the pad, at the start of each chord
        if (bar % 2 === 0 && inBar === 0) {
            chord.tones.slice(0, 3).forEach((m, j) => {
                k.tone({ f: midi(m), dur: STEP * 16 + 0.6, vol: 0.011, at, attack: 1.1, type: "triangle", wet: 0, dest: M.gain, pan: (j - 1) * 0.3 });
                k.tone({ f: midi(m) * 1.003, dur: STEP * 16 + 0.6, vol: 0.007, at, attack: 1.3, type: "sine", wet: 0, dest: M.gain });
            });
        }
        // the bass, on beats one and three
        if (inBar === 0 || inBar === 4) {
            k.tone({ f: midi(chord.root + (inBar === 4 && bar % 2 === 1 ? 7 : 0)), dur: 1.1, vol: 0.075, at, attack: 0.02, wet: 0, dest: M.gain });
        }
        // the arpeggio
        const pat = PATTERNS[(loop + Math.floor(bar / 2)) % PATTERNS.length];
        const n = pat[(bar % 2) * 8 + inBar];
        if (n >= 0) {
            const up = loop % 2 === 1 && bar >= 4 ? 12 : 0;
            pluck(k, midi(chord.tones[n] + 12 + up), t, 0.032 + (inBar === 0 ? 0.01 : 0));
        }
        // now and then, a high bell
        if (inBar === 6 && bar % 4 === 3) k.bell({ f: midi(chord.tones[(loop + bar) % 4] + 24), dur: 1.2, vol: 0.012, at, wet: 0, dest: M.gain });
    };

    const tick = () => {
        if (!A.ctx || !M.gain) return;
        const now = A.ctx.currentTime;
        if (M.next < now) M.next = now + 0.05;
        while (M.next < now + 0.3) {
            playStep(M.step, M.next);
            M.next += STEP;
            M.step++;
        }
    };

    // the music plays while it is on and the window is in front
    M.apply = () => {
        if (!A.ctx || !M.gain) return;
        const playing = M.on && M.focus;
        const t = A.ctx.currentTime;
        M.gain.gain.cancelScheduledValues(t);
        M.gain.gain.setTargetAtTime(playing ? MUSIC_LEVEL : 0, t, playing ? 0.3 : 0.08);
        if (playing && !M.timer) {
            M.next = t + 0.08;
            M.timer = setInterval(tick, 60);
            tick();
        } else if (!playing && M.timer) {
            clearInterval(M.timer);
            M.timer = 0;
        }
    };

    // the music rendered offline for a while (for checking how loud it is)
    DH.measureMusic = async (secs) => {
        const rate = 44100;
        const ctx = new OfflineAudioContext(2, rate * secs, rate);
        const saved = [A.ctx, A.kit, M.gain, M.lp];
        A.ctx = ctx; A.kit = kitFor(ctx);
        M.gain = ctx.createGain(); M.gain.gain.value = MUSIC_LEVEL;
        M.lp = ctx.createBiquadFilter(); M.lp.type = "lowpass"; M.lp.frequency.value = 2400;
        M.gain.connect(M.lp).connect(A.kit.master);
        const sr = ctx.createGain(); sr.gain.value = 0.35; M.gain.connect(sr).connect(A.kit.reverb);
        for (let i = 0, t = 0.05; t < secs - 1; i++, t += STEP) playStep(i, t);
        [A.ctx, A.kit, M.gain, M.lp] = saved;
        const buf = await ctx.startRendering();
        const d = buf.getChannelData(0);
        let peak = 0, sum = 0;
        for (let i = 0; i < d.length; i++) { const v = Math.abs(d[i]); if (v > peak) peak = v; sum += d[i] * d[i]; }
        const db = (x) => Math.round(20 * Math.log10(x + 1e-9) * 10) / 10;
        return { peak: db(peak), rms: db(Math.sqrt(sum / d.length)) };
    };

    window.addEventListener("blur", () => { M.focus = false; M.apply(); });
    window.addEventListener("focus", () => { M.focus = true; M.apply(); });
    document.addEventListener("visibilitychange", () => { M.focus = !document.hidden; M.apply(); });
    $End If
End Sub

' a sound effect by name (see voices above)
Sub Sfx (name$)
    $If Javascript Then
    DH.sfx(name);
    $End If
End Sub

' sound effects on (1) or off (0)
Sub SfxEnable (v)
    $If Javascript Then
    DH.audio.sfxOn = v ? 1 : 0;
    $End If
End Sub

' the music on (1) or off (0); it starts with the first call that turns it on after a tap
Sub MusicEnable (v)
    $If Javascript Then
    DH.wake();
    DH.music.on = !!v;
    DH.music.apply();
    $End If
End Sub

' ============================================================================ drawing
' Every frame is drawn whole: the paper, then the game page (stats, scoreboard, board), the launcher, the
' message and prompt, the toolbar, the home screen and the title, as the Svelte page stacks them. Positions are
' the Svelte page's, measured in its 450 x 800 frame. What is slow to draw (the paper, the title, the hexagon
' icons, the sketches, the board) is kept in layers and drawn again only when it changes.

Sub DrawFrame
    Dim t, aH, aT, aL, aG, aP, gs
    t = Now
    LASTFRAME = t
    NHIT = 0
    KTarget "screen"
    KBlit "paper", 0, 0, ""
    If SPLASHON Then Exit Sub
    gs = GameScreen
    aH = GroupAlpha(WASHOME, HOMEON)
    aT = GroupAlpha(WASHOME Or WASLAUNCH, HOMEON Or LAUNCHON)
    aL = GroupAlpha(WASLAUNCH, LAUNCHON)
    aG = GroupAlpha(WASGAME, gs)
    aP = GroupAlpha(WASPAGE, 1 - HOMEON)
    If aG > 0 Then DrawStats aG
    If GAMEON And aG > 0 Then
        DrawScoreboard aG
        DrawBoard aG
    End If
    If aL > 0 Then DrawLauncher aL
    If GAMEON And aG > 0 Then
        DrawMessage aG
        DrawPrompt aG
    End If
    If aP > 0 Then DrawToolbar aP
    If aH > 0 Then DrawHome aH
    If aT > 0 Then
        KSave
        KAlpha aT
        KBlit "title", 0, 80, ""
        KRestore
    End If
    If HoverX >= 0 Then HOVERID$ = HitAt$(HoverX, HoverY) Else HOVERID$ = ""
End Sub

' ---------------------------------------------------------------------------- easing

Function EaseOut (x)
    EaseOut = 1 - (1 - x) * (1 - x)
End Function

Function EaseInOut (x)
    EaseInOut = 0.5 - 0.5 * Cos(PI * x)
End Function

Function CubicOut (x)
    CubicOut = 1 - (1 - x) ^ 3
End Function

' pressed in to s0, back up a touch past full size (s1, at 60 %), and settled, over d seconds
Function Spring (e, d, s0, s1)
    Dim f
    If e < 0 Or e >= d Then Spring = 1: Exit Function
    f = e / d
    If f < 0.6 Then
        Spring = s0 + (s1 - s0) * EaseOut(f / 0.6)
    Else
        Spring = s1 + (1 - s1) * EaseOut((f - 0.6) / 0.4)
    End If
End Function

' scale what follows by s about (cx, cy)
Sub ScaleAbout (cx, cy, s)
    KTranslate cx, cy
    KScale s, s
    KTranslate -cx, -cy
End Sub

' ---------------------------------------------------------------------------- the paper, the title, sprites

Sub BuildPaper
    Dim x, y
    KLayer "paper", DX, DY
    KPush "paper"
    KFillRect 0, 0, DX, DY, CBG$
    For y = 0 To DY Step 10: KFillRect 0, y, DX, 1, CGRIDMIN$: Next y
    For x = 0 To DX Step 10: KFillRect x, 0, 1, DY, CGRIDMIN$: Next x
    For y = 0 To DY Step 50: KFillRect 0, y, DX, 1, CGRIDMAJ$: Next y
    For x = 0 To DX Step 50: KFillRect x, 0, 1, DY, CGRIDMAJ$: Next x
    KGrain 0, 0, DX, DY
    KPop
End Sub

' the title, tilted a little, and its two-pencil underline: a layer for page rows 80 to 190
Sub BuildTitle
    Dim sp, w1, w2, w3, x, y
    BuildUnderline "tmp", 300
    KLayer "title", DX, 110
    KPush "title"
    sp = 54 * 0.02
    w1 = KTextWSp("Dots", 54, sp): w2 = KTextWSp(" & ", 54, sp): w3 = KTextWSp("Hexes", 54, sp)
    KSave
    KTranslate 225, 123.7 - 80
    KRotate -1.5
    x = -(w1 + w2 + w3) / 2: y = 139.6 - 123.7
    KTextSp "Dots", x, y, 54, CP1$, 0, sp
    KTextSp " & ", x + w1, y, 54, CINK$, 0, sp
    KTextSp "Hexes", x + w1 + w2, y, 54, CTITLE2$, 0, sp
    KRestore
    KBlit "tmp", 75 - 4, 155.4 - 80 - 4, "pencil"
    KPop
End Sub

' the double underline (Defs' #underline2), w px wide and 12 high, with a 4 px margin
Sub BuildUnderline (id$, w)
    Dim sx
    KLayer id$, w + 8, 20
    KPush id$
    sx = w / 100
    KBegin
    KMove 4 + 3 * sx, 8
    KQuad 4 + 50 * sx, 5, 4 + 97 * sx, 7
    KStroke CP1$, 2.2
    KBegin
    KMove 4 + 10 * sx, 14
    KQuad 4 + 52 * sx, 11, 4 + 90 * sx, 13
    KStroke CP2$, 2
    KPop
End Sub

' a copy of layer src$ through a filter
Sub FilterCopy (src$, dst$, w, h, filter$)
    KLayer dst$, w, h
    KPush dst$
    KBlit src$, 0, 0, filter$
    KPop
End Sub

' the hexagon in Hex.svelte's 56 px box
Sub HexPath56
    KBegin
    KMove 49.65, 15.5: KLine 49.65, 40.5: KLine 28, 53: KLine 6.35, 40.5: KLine 6.35, 15.5: KLine 28, 3
    KClose
End Sub

' A hexagon in colored pencil, kind "p1", "p2" or "friend", size px, with pips for a robot's level; drawn once
' into a layer (size + 16 px square, the hexagon in its middle), named as returned.
Function HexSprite$ (kind$, size, pips)
    Dim id$, m, i, x, c$, f$
    id$ = "hex " + kind$ + " " + N2S$(size) + " " + N2S$(pips)
    HexSprite$ = id$
    If KHas(id$) Then Exit Function
    m = 8
    c$ = CP1$: f$ = "fill1"
    If kind$ = "p2" Then c$ = CP2$: f$ = "fill2"
    If kind$ = "friend" Then c$ = CFRIEND$: f$ = "fill3"
    KLayer "tmp", size + 2 * m, size + 2 * m
    KPush "tmp"
    KTranslate m, m
    KScale size / 56, size / 56
    HexPath56
    KFill f$
    KStroke c$, 2
    KPop
    KLayer id$, size + 2 * m, size + 2 * m
    KPush id$
    KSave
    KTranslate m, m
    KScale size / 56, size / 56
    HexPath56
    KFill CBG$
    KRestore
    KBlit "tmp", 0, 0, "crayon"
    KTranslate m, m
    KScale size / 56, size / 56
    For i = 0 To pips - 1
        x = 28 + (i - (pips - 1) / 2) * 10.5
        KDisc x, 28, 3, CINK$
    Next i
    KPop
End Function

' a hexagon sprite centered at (cx, cy), turned by ang degrees
Sub DrawHex (id$, size, cx, cy, ang)
    KSave
    KTranslate cx, cy
    If ang <> 0 Then KRotate ang
    KBlit id$, -size / 2 - 8, -size / 2 - 8, ""
    KRestore
End Sub

Function CellIn (size, q, r)
    Dim nn, corner
    CellIn = 0
    nn = 1: If size > 7 Then nn = 2
    If Abs(q) > nn Or Abs(r) > nn Or Abs(q + r) > nn Then Exit Function
    corner = 0
    If MaxOf(MaxOf(Abs(q), Abs(r)), Abs(q + r)) = 2 Then
        If q = 0 Or r = 0 Or q + r = 0 Then corner = 1
    End If
    If size = 13 And corner = 1 Then Exit Function
    CellIn = 1
End Function

' A pencil sketch of each board, all at one scale (7 px per hex side), so the sizes compare at a glance.
Function SketchSprite$ (si)
    Dim id$, size, q, r, i, t, cx, cy, x0, x1, y0, y1, x, y
    size = SIZES(si)
    id$ = "sketch" + N2S$(size)
    SketchSprite$ = id$
    x0 = 1000000000: x1 = -1000000000: y0 = 1000000000: y1 = -1000000000
    For q = -2 To 2
        For r = -2 To 2
            If CellIn(size, q, r) Then
                cx = SQ3 * (q + r / 2): cy = 1.5 * r
                For i = 0 To 5
                    t = (60 * i - 30) * PI / 180
                    x0 = MinOf(x0, cx + Cos(t)): x1 = MaxOf(x1, cx + Cos(t))
                    y0 = MinOf(y0, cy + Sin(t)): y1 = MaxOf(y1, cy + Sin(t))
                Next i
            End If
        Next r
    Next q
    x0 = x0 - 0.2: y0 = y0 - 0.2: x1 = x1 + 0.2: y1 = y1 + 0.2
    SKW(si) = (x1 - x0) * 7: SKH(si) = (y1 - y0) * 7
    If KHas(id$) Then Exit Function
    KLayer "tmp", SKW(si) + 8, SKH(si) + 8
    KPush "tmp"
    For q = -2 To 2
        For r = -2 To 2
            If CellIn(size, q, r) Then
                cx = SQ3 * (q + r / 2): cy = 1.5 * r
                KBegin
                For i = 0 To 5
                    t = (60 * i - 30) * PI / 180
                    x = 4 + (cx + Cos(t) - x0) * 7: y = 4 + (cy + Sin(t) - y0) * 7
                    If i = 0 Then KMove x, y Else KLine x, y
                Next i
                KClose
                KStroke CINK$, 1.1
            End If
        Next r
    Next q
    KPop
    FilterCopy "tmp", id$, SKW(si) + 8, SKH(si) + 8, "pencil"
End Function

' The loose loop in blue pencil around a launcher choice (box w x h): its border 2 px outside the box, with
' corners rounded 52% 46% 55% 44% / 48% 55% 45% 52%, as the Svelte launcher's ::after.
Function LoopSprite$ (w, h)
    Dim id$, bw, bh, m, x, y, rx1, ry1, rx2, ry2, rx3, ry3, rx4, ry4
    id$ = "loop " + N2S$(w) + "x" + N2S$(h)
    LoopSprite$ = id$
    If KHas(id$) Then Exit Function
    m = 8: bw = w + 4: bh = h + 4
    KLayer "tmp", bw + 2 * m, bh + 2 * m
    KPush "tmp"
    x = m + 1.1: y = m + 1.1: bw = bw - 2.2: bh = bh - 2.2
    rx1 = 0.52 * bw: ry1 = 0.48 * bh
    rx2 = 0.46 * bw: ry2 = 0.55 * bh
    rx3 = 0.55 * bw: ry3 = 0.45 * bh
    rx4 = 0.44 * bw: ry4 = 0.52 * bh
    KBegin
    KMove x + rx1, y
    KLine x + bw - rx2, y
    KEllipseArc x + bw - rx2, y + ry2, rx2, ry2, -90, 0
    KLine x + bw, y + bh - ry3
    KEllipseArc x + bw - rx3, y + bh - ry3, rx3, ry3, 0, 90
    KLine x + rx4, y + bh
    KEllipseArc x + rx4, y + bh - ry4, rx4, ry4, 90, 180
    KLine x, y + ry1
    KEllipseArc x + rx1, y + ry1, rx1, ry1, 180, 270
    KClose
    KStroke CP1$, 2.2
    KPop
    FilterCopy "tmp", id$, w + 4 + 2 * m, h + 4 + 2 * m, "pencil"
End Function

' the pencil swoosh under whoever moves (Defs' #swoosh, 56 x 10)
Sub BuildSwoosh
    KLayer "tmp", 64, 18
    KPush "tmp"
    KBegin
    KMove 8, 10
    KQuad 24, 6, 34, 9
    KQuad 44, 12, 57, 7
    KStroke CINK$, 2
    KPop
    FilterCopy "tmp", "swoosh", 64, 18, "pencil"
End Sub

' ---------------------------------------------------------------------------- text

' Text with {highlighted} words (the yellow highlighter), its baseline at y; align 0 left, 1 center.
Sub DrawRich (s$, x, y, size, c$, align)
    Dim txt$, i, ch$, hl, x0, w, segStart, sx
    txt$ = ""
    For i = 1 To Len(s$)
        ch$ = Mid$(s$, i, 1)
        If ch$ <> "{" And ch$ <> "}" Then
            If ch$ = "~" Then ch$ = " "
            txt$ = txt$ + ch$
        End If
    Next i
    w = KTextW(txt$, size)
    x0 = x: If align = 1 Then x0 = x - w / 2
    ' the highlighter under each {...}
    txt$ = "": hl = 0
    For i = 1 To Len(s$)
        ch$ = Mid$(s$, i, 1)
        If ch$ = "{" Then
            hl = 1: segStart = KTextW(txt$, size)
        ElseIf ch$ = "}" Then
            hl = 0
            sx = x0 + segStart
            KFillRect sx, y - 0.517 * size, KTextW(txt$, size) - segStart, 0.666 * size, CGOLD$
        Else
            If ch$ = "~" Then ch$ = " "
            txt$ = txt$ + ch$
        End If
    Next i
    If hl Then KFillRect x0 + segStart, y - 0.517 * size, KTextW(txt$, size) - segStart, 0.666 * size, CGOLD$
    KText txt$, x0, y, size, c$, 0
End Sub

' s$ without its markup
Function Plain$ (s$)
    Dim i, ch$, p$
    p$ = ""
    For i = 1 To Len(s$)
        ch$ = Mid$(s$, i, 1)
        If ch$ = "~" Then
            p$ = p$ + " "
        ElseIf ch$ <> "{" And ch$ <> "}" Then
            p$ = p$ + ch$
        End If
    Next i
    Plain$ = p$
End Function

' Breaks s$ into lines no wider than maxw: WL$(0 .. NWL - 1). A highlight running over a line break is closed and
' opened again, as the highlighter's box-decoration-break: clone does.
Sub Wrap (s$, maxw, size)
    Dim i, ch$, word$, ln$, try$, hl, j
    NWL = 0: ln$ = "": word$ = "": hl = 0
    For i = 1 To Len(s$) + 1
        If i <= Len(s$) Then ch$ = Mid$(s$, i, 1) Else ch$ = " "
        If ch$ = " " Then
            If word$ <> "" Then
                If ln$ = "" Then try$ = word$ Else try$ = ln$ + " " + word$
                If KTextW(Plain$(try$), size) > maxw And ln$ <> "" Then
                    If hl Then ln$ = ln$ + "}"
                    WL$(NWL) = ln$: NWL = NWL + 1
                    If hl Then ln$ = "{" + word$ Else ln$ = word$
                Else
                    ln$ = try$
                End If
                For j = 1 To Len(word$)
                    If Mid$(word$, j, 1) = "{" Then hl = 1
                    If Mid$(word$, j, 1) = "}" Then hl = 0
                Next j
                word$ = ""
            End If
        Else
            word$ = word$ + ch$
        End If
    Next i
    If ln$ <> "" Then WL$(NWL) = ln$: NWL = NWL + 1
End Sub

' A number that rolls to its new value (as NumberFlow does): the old one slides up and out, the new one in.
' idx picks its slot; the first value shows as it is.
Sub RollText (idx, v, suffix$, x, y, size, c$, align)
    Dim p, e, shift
    If ROLLV(idx) < 0 Then ROLLV(idx) = v: ROLLT(idx) = -10
    If v <> ROLLV(idx) Then ROLLOLD(idx) = ROLLV(idx): ROLLV(idx) = v: ROLLT(idx) = Now
    e = Now - ROLLT(idx)
    If e >= 0.6 Then
        KText N2S$(v) + suffix$, x, y, size, c$, align
        Exit Sub
    End If
    p = CubicOut(e / 0.6)
    shift = size * 1.2
    If v < ROLLOLD(idx) Then shift = -shift
    KSave
    KBegin
    KRect x - 200, y - size * 0.99, 400, size * 1.39
    KClip
    KSave
    KAlpha 1 - p
    KText N2S$(ROLLOLD(idx)) + suffix$, x, y - shift * p, size, c$, align
    KRestore
    KSave
    KAlpha p
    KText N2S$(v) + suffix$, x, y + shift * (1 - p), size, c$, align
    KRestore
    KRestore
End Sub

' ---------------------------------------------------------------------------- cards and buttons

' a white index card w x h at the origin, taped on
Sub DrawCard (w, h)
    KShadow "rgba(30, 50, 20, 0.38)", 18, 0, 10
    KFillRect 8, 8, w - 16, h - 16, CCARD$
    KShadow "rgba(0, 0, 0, 0.08)", 1, 0, 1
    KFillRect 0, 0, w, h, CCARD$
    KShadow "", 0, 0, 0
    KSave
    KTranslate w / 2, 0
    KRotate 3
    KFillRect -45, -13, 90, 26, CTAPE$
    KRestore
End Sub

' A plain handwritten button: the box x, y, w, h; size its font. A thin highlighter line under the word on
' hover; a click presses it in and springs it back. Taps count in space sp (0 the page, 1 or 2 a card).
Sub DrawButton (id$, label$, x, y, w, h, size, enabled, sp, active)
    Dim s, e
    KSave
    If enabled = 0 Then KAlpha 0.3
    If BTNPRESSID$ = "btn:" + id$ And REDUCED = 0 Then
        e = Now - BTNPRESST
        If e < 0.22 Then
            s = Spring(e, 0.22, 0.92, 1.04)
            ScaleAbout x + w / 2, y + h / 2, s
        End If
    End If
    If enabled And HOVERID$ = "btn:" + id$ Then KFillRect x, y + 0.62 * h, w, 0.18 * h, CGOLD$
    KText label$, x + w / 2, y + (h - 1.39 * size) / 2 + 0.99 * size, size, CINK$, 1
    KRestore
    If enabled And active Then AddHit "btn:" + id$, x, y, w, h, sp
End Sub

' ---------------------------------------------------------------------------- home

Sub DrawHome (a)
    Dim y, i, j, r$, w1, w2, x1
    KSave
    KAlpha a
    DrawRich "Close a hex, go again " + Chr$(8212) + " {two lines at a time.}", 225, 202.5, 19, CINK$, 1
    y = 236.4
    For i = 0 To 4
        Select Case i
            Case 0
                r$ = "Take turns {tapping two dots} two steps apart. Both lines between them get drawn."
            Case 1
                r$ = "After the opening move, the path must {touch an existing line}, at either end or in the~middle."
            Case 2
                r$ = "Close a hex to claim it, then {move again}."
            Case 3
                r$ = "When no two-line move is left, draw {one line at a time}. Then you move again only if your line closes two hexes at once."
            Case 4
                r$ = "When every line is drawn, the {most hexes}~win."
        End Select
        Wrap r$, 376, 19
        ' a hexagon for a bullet, blue and orange in turn
        KSave
        KTranslate 25, y + 8
        KScale 13 / 12, 13 / 12
        KBegin
        KMove 10.3, 3.5: KLine 10.3, 8.5: KLine 6, 11: KLine 1.7, 8.5: KLine 1.7, 3.5: KLine 6, 1
        KClose
        If i Mod 2 = 1 Then
            KAlpha 0.85
            KFill CP2$
        Else
            KAlpha 0.75
            KFill CP1$
        End If
        KRestore
        For j = 0 To NWL - 1
            DrawRich WL$(j), 49, y + 19.1 + 27 * j, 19, CINK$, 0
        Next j
        y = y + 27 * NWL + 10
    Next i
    w1 = KTextW("play with friend", 20): w2 = KTextW("play against ai", 20)
    x1 = 225 - (w1 + 34 + w2) / 2
    DrawOption 0, x1 + w1 / 2, w1
    DrawOption 1, x1 + w1 + 34 + w2 / 2, w2
    KRestore
End Sub

' "play with friend" (0) or "play against ai" (1): you in front, your opponent behind (yellow for a friend,
' orange for the robot); a tap presses it in, it springs back with a plop, and then the launcher comes
Sub DrawOption (n, cx, w)
    Dim top, h, s, e, l$
    top = 607.4: h = 98.8
    s = 1
    e = Now - OPPRESST
    If OPPRESS = n + 1 Then s = 1 - 0.15 * Clamp01(e / 0.1)
    If OPPRESS = -(n + 1) Then s = 0.85 + 0.15 * Clamp01(e / 0.1)
    KSave
    ScaleAbout cx, top + h / 2, s
    If n = 0 Then
        DrawHex HexSprite$("friend", 52, 0), 52, cx + 14, top + 26, 0
        l$ = "play with friend"
    Else
        DrawHex HexSprite$("p2", 52, 0), 52, cx + 14, top + 26, 0
        l$ = "play against ai"
    End If
    DrawHex HexSprite$("p1", 52, 0), 52, cx - 14, top + 40, 0
    If HOVERID$ = "op" + N2S$(n) Then KFillRect cx - w / 2, top + 71 + 17.2, w, 6.1, CGOLD$
    KText l$, cx, top + 71 + 19.8, 20, CINK$, 1
    KRestore
    If HOMEON Then AddHit "op" + N2S$(n), cx - w / 2, top, w, h, 0
End Sub

' ---------------------------------------------------------------------------- launcher

' an index card taped to the pad, tilted; the choices are circled in blue pencil
Sub DrawLauncher (a)
    Dim h, cy, i, colW, colC, playTop, bw, robot
    robot = 0: If OPP = 1 Then robot = 1
    If robot Then h = 430 Else h = 278
    cy = (167.4 + 741) / 2
    CARDCX(1) = 225: CARDCY(1) = cy: CARDW(1) = 370: CARDH(1) = h: CARDA(1) = -1.2
    If robot Then colW = 330 Else colW = 326
    colC = 22 + colW / 2
    KSave
    KAlpha a
    KTranslate 225, cy
    KRotate -1.2
    KTranslate -185, -h / 2
    DrawCard 370, h
    KTextSp "SELECT SIZE", 22, 34 + 15.84, 16, CINKSOFT$, 0, 1.92
    For i = 0 To 2
        DrawSizeOption i, colC - 138 + 100 * i, 70
    Next i
    If robot Then
        KTextSp "SELECT OPPONENT", 22, 200 + 15.84, 16, CINKSOFT$, 0, 1.92
        For i = 0 To 3
            DrawSkillOption i, 22 + 84 * i, 236
        Next i
        playTop = 350
    Else
        playTop = 198
    End If
    bw = KTextW("play", 30) + 36
    DrawButton "play", "play", colC - bw / 2, playTop, bw, 56, 30, 1, 1, LAUNCHON
    If KHas("uline100") = 0 Then
        BuildUnderline "tmpu", 100
        FilterCopy "tmpu", "uline100", 108, 20, "pencil"
    End If
    KBlit "uline100", colC - 50 - 4, playTop + 46 - 4, ""
    KRestore
End Sub

' the loop around a choice: drawn round it from the top left, one way round, as it is picked (picked 1, at time
' t0); the one it leaves fades out (picked 0)
Sub DrawLoop (id$, cx, cy, w, h, picked, t0)
    Dim e, p, a
    e = Now - t0
    KSave
    KTranslate cx, cy
    KRotate -6
    If picked Then
        p = EaseInOut(Clamp01(e / 0.4))
        If REDUCED Then p = 1
        If p < 1 Then
            KBegin
            KMove 0, 0
            KArc 0, 0, 200, -140, -140 + 360 * p
            KClose
            KClip
        End If
    Else
        a = 1 - Clamp01(e / 0.25)
        KAlpha a
    End If
    KBlit id$, -(w + 4) / 2 - 8, -(h + 4) / 2 - 8, ""
    KRestore
End Sub

Sub DrawSizeOption (i, x, y)
    Dim size, picked, id$, s, a
    size = SIZES(i)
    picked = 0: If size = LSIZE Then picked = 1
    a = 0.5
    If picked Or HOVERID$ = "size" + N2S$(i) Then a = 1
    KSave
    KAlpha a
    If picked And REDUCED = 0 Then
        s = Spring(Now - LSZT, 0.22, 0.95, 1.02)
        If s <> 1 Then ScaleAbout x + 38, y + 53, s
    End If
    id$ = SketchSprite$(i)
    KBlit id$, x + 38 - SKW(i) / 2 - 4, y + 70 - SKH(i) - 4, ""
    KText N2S$(size), x + 38, y + 70 + 25.06, 28, CINK$, 1
    If picked Then
        DrawLoop LoopSprite$(76, 106), x + 38, y + 53, 76, 106, 1, LSZT
    ElseIf size = LSZOLD Then
        DrawLoop LoopSprite$(76, 106), x + 38, y + 53, 76, 106, 0, LSZT
    End If
    KRestore
    If LAUNCHON Then AddHit "size" + N2S$(i), x, y, 76, 106, 1
End Sub

Sub DrawSkillOption (i, x, y)
    Dim picked, s, a
    picked = 0: If i = LLEVEL Then picked = 1
    a = 0.5
    If picked Or HOVERID$ = "lvl" + N2S$(i) Then a = 1
    KSave
    KAlpha a
    If picked And REDUCED = 0 Then
        s = Spring(Now - LLVT, 0.22, 0.95, 1.02)
        If s <> 1 Then ScaleAbout x + 39, y + 46, s
    End If
    DrawHex HexSprite$("p2", 46, i + 1), 46, x + 39, y + 31, 0
    KText LEVELNAME$(i), x + 39, y + 58 + 13.86, 14, CINK$, 1
    If picked Then
        DrawLoop LoopSprite$(78, 92), x + 39, y + 46, 78, 92, 1, LLVT
    ElseIf i = LLVOLD Then
        DrawLoop LoopSprite$(78, 92), x + 39, y + 46, 78, 92, 0, LLVT
    End If
    KRestore
    If LAUNCHON Then AddHit "lvl" + N2S$(i), x, y, 78, 92, 1
End Sub

' ---------------------------------------------------------------------------- the game page

Sub DrawStats (a)
    Dim y, lw, ave, wleft, wright, n$, w1, w2, w3, tot, x, gap, mid, robot
    robot = 0: If OPP = 1 Then robot = 1
    KSave
    KAlpha a
    y = 30.86
    lw = KTextWSp("WINS", 14, 0.84)
    KTextSp "WINS", 20, y, 14, CINKSOFT$, 0, 0.84
    RollText 0, STW1, "", 20 + lw + 8, y, 22, CP1$, 0
    wleft = 20 + lw + 8 + KTextW(N2S$(STW1), 22)
    n$ = N2S$(STW2)
    wright = 430 - KTextW(n$, 22) - 8 - lw
    KTextSp "WINS", wright, y, 14, CINKSOFT$, 0, 0.84
    RollText 1, STW2, "", 430 - KTextW(n$, 22), y, 22, CP2TEXT$, 0
    ' the middle: plays, and against the robot the average and best share of the hexes
    If STPLAYS > 0 Then ave = Int(STTOTAL / STPLAYS + 0.5) Else ave = 0
    gap = 20
    w1 = KTextWSp("PLAYS", 14, 0.84) + 8 + KTextW(N2S$(STPLAYS), 22)
    tot = w1
    If robot Then
        w2 = KTextWSp("AVE", 14, 0.84) + 8 + KTextW(N2S$(ave) + "%", 22)
        w3 = KTextWSp("BEST", 14, 0.84) + 8 + KTextW(N2S$(STBEST) + "%", 22)
        tot = w1 + gap + w2 + gap + w3
    End If
    mid = (wleft + wright) / 2
    x = mid - tot / 2
    KTextSp "PLAYS", x, y, 14, CINKSOFT$, 0, 0.84
    RollText 2, STPLAYS, "", x + KTextWSp("PLAYS", 14, 0.84) + 8, y, 22, CINK$, 0
    If robot Then
        x = x + w1 + gap
        KTextSp "AVE", x, y, 14, CINKSOFT$, 0, 0.84
        RollText 3, ave, "%", x + KTextWSp("AVE", 14, 0.84) + 8, y, 22, CINK$, 0
        x = x + w2 + gap
        KTextSp "BEST", x, y, 14, CINKSOFT$, 0, 0.84
        RollText 4, STBEST, "%", x + KTextWSp("BEST", 14, 0.84) + 8, y, 22, CINK$, 0
    End If
    KRestore
End Sub

Sub DrawScoreboard (a)
    KSave
    KAlpha a
    DrawAvatar 1
    DrawAvatar 2
    RollText 7, Score(1), "", 145.25, 97, 40, CP1$, 1
    RollText 8, Score(2), "", 304.75, 97, 40, CP2TEXT$, 1
    DrawPie
    KRestore
End Sub

' A colored-pencil hexagon that rocks on its turn, with a pencil swoosh under it; the robot's shows its level.
' Before the first line, tapping the other player makes them go first.
Sub DrawAvatar (p)
    Dim cx, cy, swy, robot, spin, lost, w, ang, a, k$, sa, e
    robot = 0
    If p = 2 And OPP = 1 Then robot = 1
    cx = 57.5: If p = 2 Then cx = 392.5
    cy = 85: swy = 113
    If robot Then cy = 76: swy = 122
    w = Winner
    spin = 0: If TURN = p And w = 0 Then spin = 1
    lost = 0: If w <> 0 And w <> p Then lost = 1
    If spin <> SPINON(p) Then SPINON(p) = spin: SPINT(p) = Now
    e = Now - SPINT(p)
    ang = 0
    If spin And REDUCED = 0 Then ang = -18 * Cos(PI * e / 0.6)
    If lost Then
        If LOSTT(p) < 0 Then LOSTT(p) = Now
        a = 1 - 0.65 * Clamp01((Now - LOSTT(p)) / 0.5)
    Else
        LOSTT(p) = -1: a = 1
    End If
    If p = 1 Then k$ = "p1" Else k$ = "p2"
    KSave
    KAlpha a
    If robot Then
        DrawHex HexSprite$(k$, 56, MLEVEL + 1), 56, cx, cy, ang
    Else
        DrawHex HexSprite$(k$, 56, 0), 56, cx, cy, ang
    End If
    KRestore
    If robot Then KText LEVELNAME$(MLEVEL), cx, 116.9, 13, CINKSOFT$, 1
    If spin Then sa = Clamp01(e / 0.3) Else sa = 1 - Clamp01(e / 0.3)
    If sa > 0 Then
        If KHas("swoosh") = 0 Then
            BuildSwoosh
        End If
        KSave
        KAlpha sa
        KBlit "swoosh", cx - 32, swy - 4, ""
        KRestore
    End If
    If GameScreen And spin = 0 And w = 0 And ND = 0 Then
        If robot Then AddHit "av2", cx - 35, 48, 70, 74, 0 Else AddHit "av" + N2S$(p), cx - 35, 57, 70, 56, 0
    End If
End Sub

' the pie jumps to the scores, without sweeping, as the game page comes
Sub PieReset
    Dim i
    PIEC1 = Percent(1): PIEC2 = Percent(2)
    PIEF1 = PIEC1: PIEF2 = PIEC2: PIET1 = PIEC1: PIET2 = PIEC2: PIEST = -10
    PIEDRAWN1 = -1
    For i = 0 To 8: ROLLV(i) = -1: Next i
End Sub

' the share of the hexes each player has, sweeping to new values over 0.5 s
Sub DrawPie
    Dim t1, t2, p
    t1 = Percent(1): t2 = Percent(2)
    If t1 <> PIET1 Or t2 <> PIET2 Then
        PIEF1 = PIEC1: PIEF2 = PIEC2: PIET1 = t1: PIET2 = t2: PIEST = Now
    End If
    p = CubicOut(Clamp01((Now - PIEST) / 0.5))
    PIEC1 = PIEF1 + (PIET1 - PIEF1) * p
    PIEC2 = PIEF2 + (PIET2 - PIEF2) * p
    If PIEC1 <> PIEDRAWN1 Or PIEC2 <> PIEDRAWN2 Or KHas("pie") = 0 Then
        BuildPie PIEC1, PIEC2
        PIEDRAWN1 = PIEC1: PIEDRAWN2 = PIEC2
    End If
    KBlit "pie", 225 - 35, 85 - 35, ""
End Sub

' blue from the top round to the left, orange to the right, in colored pencil, a graphite rim
Sub BuildPie (q1, q2)
    KLayer "pietmp", 70, 70
    KPush "pietmp"
    KTranslate 35, 35
    If q1 >= 100 Then
        PieDisc "fill1", CP1$
    ElseIf q2 >= 100 Then
        PieDisc "fill2", CP2$
    Else
        If q1 > 0 Then PieWedge -90, -90 - 3.6 * q1, "fill1", CP1$
        If q2 > 0 Then PieWedge -90, -90 + 3.6 * q2, "fill2", CP2$
    End If
    KBegin
    KArc 0, 0, 27, 0, 360
    KStroke CINK$, 1.6
    KPop
    FilterCopy "pietmp", "pie", 70, 70, "crayon"
End Sub

Sub PieWedge (a0, a1, f$, c$)
    KBegin
    KMove 0, 0
    KLine 0, -27
    KArc 0, 0, 27, a0, a1
    KClose
    KFill f$
    KStroke c$, 1.4
End Sub

Sub PieDisc (f$, c$)
    KBegin
    KArc 0, 0, 27, 0, 360
    KFill f$
    KStroke c$, 1.4
End Sub

' ---------------------------------------------------------------------------- the board

Sub LayoutBoard
    BOARDW = 430
    BK = BOARDW / VIEWW
    BOARDH = VIEWH * BK
    BOARDX = 10
    BOARDY = 430.5 - BOARDH / 2
End Sub

Function DotX (v)
    DotX = BOARDX + (VX(v) - VIEWX) * BK
End Function

Function DotY (v)
    DotY = BOARDY + (VY(v) - VIEWY) * BK
End Function

Sub DrawBoard (a)
    Dim t, e, f, sx, sy, cy
    t = Now
    LayoutBoard
    ' drawn again while anything on it moves, and once more when it has settled
    If BOARDDIRTY Or t < BOARDANIM Or BOARDLASTR < BOARDANIM Then RenderBoard t
    KSave
    KAlpha a
    ' a resignation shakes the board
    e = t - SHAKET - 0.5
    If RESIGN <> 0 And e > 0 And e < 0.6 Then
        f = e * 10 - Int(e * 10)
        sx = 1: sy = 1
        If f < 1 / 3 Then
            sy = 1 + 0.05 * f * 3
        ElseIf f < 2 / 3 Then
            sx = 1 + 0.05 * (f - 1 / 3) * 3: sy = 1.05 - 0.05 * (f - 1 / 3) * 3
        Else
            sx = 1.05 - 0.05 * (f - 2 / 3) * 3
        End If
        cy = BOARDY + BOARDH / 2
        KTranslate 225, cy
        KScale sx, sy
        KTranslate -225, -cy
    End If
    KBlit "board", BOARDX - 10, BOARDY - 10, ""
    KRestore
    If GameScreen Then AddHit "board", BOARDX, BOARDY, BOARDW, BOARDH, 0
End Sub

' fixed noise in [-0.5, 0.5) per line, so a line keeps its wobble
Function Wob (i, j)
    Dim s
    s = Sin(i * 127.1 + j * 311.7) * 43758.5453
    Wob = s - Int(s) - 0.5
End Function

' A hand-drawn line: it runs a little past both dots and bows slightly (Board.svelte's stroke), in page px.
Sub HandLine (e)
    Dim ax, ay, bx, by, l, ux, uy, o1, o2, bow
    ax = DotX(EA(e)): ay = DotY(EA(e)): bx = DotX(EB(e)): by = DotY(EB(e))
    l = Sqr((bx - ax) ^ 2 + (by - ay) ^ 2)
    ux = (bx - ax) / l: uy = (by - ay) / l
    o1 = 1.5 + 2 * Wob(e, 0): o2 = 1.5 + 2 * Wob(e, 1)
    HLX1 = ax - ux * o1 + Wob(e, 2): HLY1 = ay - uy * o1 + Wob(e, 3)
    HLX2 = bx + ux * o2 + Wob(e, 4): HLY2 = by + uy * o2 + Wob(e, 5)
    bow = 5 * Wob(e, 6)
    HLMX = (HLX1 + HLX2) / 2 - uy * bow: HLMY = (HLY1 + HLY2) / 2 + ux * bow
End Sub

' line e, drawn as far as frac of the way (the pencil drawing it)
Sub DrawEdge (e, c$, w, al, frac)
    Dim ax, ay, bx, by
    HandLine e
    KSave
    KAlpha al
    KBegin
    KMove HLX1, HLY1
    If frac >= 1 Then
        KQuad HLMX, HLMY, HLX2, HLY2
    Else
        ax = HLX1 + (HLMX - HLX1) * frac: ay = HLY1 + (HLMY - HLY1) * frac
        bx = HLMX + (HLX2 - HLMX) * frac: by = HLMY + (HLY2 - HLMY) * frac
        KQuad ax, ay, ax + (bx - ax) * frac, ay + (by - ay) * frac
    End If
    KStroke c$, w
    KRestore
End Sub

' a move's path, dashed
Sub DrawPreview (m, al)
    KSave
    KAlpha al
    KDash 5, 6
    KBegin
    If m < NP Then
        KMove DotX(PA(m)), DotY(PA(m))
        KLine DotX(PM(m)), DotY(PM(m))
        KLine DotX(PC(m)), DotY(PC(m))
    Else
        KMove DotX(EA(m - NP)), DotY(EA(m - NP))
        KLine DotX(EB(m - NP)), DotY(EB(m - NP))
    End If
    KStroke CPREVIEW$, 2
    KDash 0, 0
    KRestore
End Sub

' a loose pencil loop around a dot, in the mover's color
Sub DrawRing (v, al)
    Dim x, y, c$
    x = DotX(v): y = DotY(v)
    If TURN = 1 Then c$ = CP1$ Else c$ = CP2$
    KSave
    KAlpha al
    KBegin
    KMove x + 10, y - 9.6
    KBez x + 18, y - 1.6, x + 12, y + 12.4, x, y + 12.4
    KBez x - 11, y + 12.4, x - 14, y + 1.4, x - 10, y - 6.6
    KBez x - 6, y - 13.6, x + 6, y - 14.6, x + 13, y - 5.6
    KStroke c$, 2.2
    KRestore
End Sub

Function IsLastLine (e)
    IsLastLine = 0
    If HASLAST Then
        If LE(0) = e Then IsLastLine = 1
        If LNE > 1 Then
            If LE(1) = e Then IsLastLine = 1
        End If
    End If
End Function

Function IsLastHex (h)
    Dim i
    IsLastHex = 0
    For i = 0 To LNH - 1
        If LH(i) = h Then IsLastHex = 1
    Next i
End Function

Function MaxT (a, b)
    If a > b Then MaxT = a Else MaxT = b
End Function

' The board: claimed hexes in colored pencil (crayon), then the lines, the selected dot's moves and the dots
' (pencil), then the loops round the picked dots. Kept in the layer "board" until something changes.
Sub RenderBoard (t)
    Dim lw, lhgt, h, i, e, v, p, q, s, al, anim, isOver, rt, nt, r, c$, lv, frac, cx, cy
    BOARDDIRTY = 0
    BOARDLASTR = t
    anim = 0
    lw = BOARDW + 20: lhgt = BOARDH + 20
    isOver = 0: If Winner <> 0 Then isOver = 1
    rt = RobotTurn

    ' the claimed hexes; the ones just closed pop in
    KLayer "bhex", lw, lhgt
    KPush "bhex"
    KTranslate 10 - BOARDX, 10 - BOARDY
    For h = 0 To NH - 1
        If OW(h) > 0 Then
            s = 1: al = 1
            If FRESH And IsLastHex(h) And REDUCED = 0 Then
                p = Clamp01((t - FRESHT) / 0.4)
                If p < 1 Then anim = MaxT(anim, FRESHT + 0.4)
                q = EaseOut(p): s = 0.4 + 0.6 * q: al = q
            End If
            If al > 0 Then
                cx = 0: cy = 0
                For i = 0 To 5: cx = cx + DotX(HV(h, i)) / 6: cy = cy + DotY(HV(h, i)) / 6: Next i
                KSave
                KAlpha al
                If s <> 1 Then ScaleAbout cx, cy, s
                KBegin
                For i = 0 To 5
                    If i = 0 Then KMove DotX(HV(h, i)), DotY(HV(h, i)) Else KLine DotX(HV(h, i)), DotY(HV(h, i))
                Next i
                KClose
                If OW(h) = 1 Then KFill "fill1" Else KFill "fill2"
                KRestore
            End If
        End If
    Next h

    KPop

    ' the lines; the last move is pressed hard (but not once the game is over), and drawn by pencil
    KLayer "bpen", lw, lhgt
    KPush "bpen"
    KTranslate 10 - BOARDX, 10 - BOARDY
    For e = 0 To NE - 1
        If DRV(e) > 0 Then
            frac = 1
            If FRESH And IsLastLine(e) And REDUCED = 0 Then
                p = Clamp01((t - FRESHT) / 0.3)
                If p < 1 Then anim = MaxT(anim, FRESHT + 0.3)
                frac = 1.3 * BK * p / Sqr((DotX(EA(e)) - DotX(EB(e))) ^ 2 + (DotY(EA(e)) - DotY(EB(e))) ^ 2)
            End If
            If frac > 0 Then
                If IsLastLine(e) And isOver = 0 Then DrawEdge e, CLAST$, 3.4, 1, frac Else DrawEdge e, CLINE$, 2, 0.9, frac
            End If
        End If
    Next e

    ' the selected dot's moves; once the other end is picked, only its path stays
    nt = 0
    If SEL >= 0 And rt = 0 Then
        nt = TargetsOf(SEL)
        anim = MaxT(anim, SELT + 0.4)
        If TOV >= 0 Then anim = MaxT(anim, TOVT + 0.15)
        For i = 0 To nt - 1
            al = Clamp01((t - SELT) / 0.4)
            If TOV >= 0 And TGT(i) <> TOV Then al = al * (1 - Clamp01((t - TOVT) / 0.15))
            If al > 0 Then DrawPreview TGM(i), al
        Next i
    End If
    ' a dot just let go: its moves fade out
    If OLDSEL >= 0 And t < OLDSELT + 0.15 And OLDSEL <> SEL And rt = 0 Then
        anim = MaxT(anim, OLDSELT + 0.15)
        al = 1 - Clamp01((t - OLDSELT) / 0.15)
        nt = TargetsOf(OLDSEL)
        For i = 0 To nt - 1
            If OLDTOV < 0 Or TGT(i) = OLDTOV Then DrawPreview TGM(i), al
        Next i
        If SEL >= 0 Then nt = TargetsOf(SEL) Else nt = 0
    End If

    ' the dots: out of play half erased, gray when they can't be tapped right now
    For v = 0 To NV - 1
        r = 3.6
        If v = SEL Or v = TOV Then r = 4.6
        c$ = CINK$: al = 1
        If DEAD(v) Then
            al = 1 - 0.87 * Clamp01((t - DEADT(v)) / 0.4)
            If t < DEADT(v) + 0.4 Then anim = MaxT(anim, DEADT(v) + 0.4)
        ElseIf v = SEL Or v = TOV Then
            c$ = CLAST$
        ElseIf isOver = 0 And rt = 0 Then
            If SEL < 0 Then
                lv = LIVE(v)
            Else
                lv = 0
                For i = 0 To nt - 1
                    If TGT(i) = v And (TOV < 0 Or TOV = v) Then lv = 1
                Next i
            End If
            If lv = 0 Then c$ = CGRAY$
        End If
        KSave
        KAlpha al
        KDisc DotX(v), DotY(v), r, c$
        KRestore
    Next v

    KPop
    KLayer "board", lw, lhgt
    KPush "board"
    KBlit "bhex", 0, 0, "crayon"
    KBlit "bpen", 0, 0, "pencil"

    ' the loops round the selected dot and the other end, fading in and out
    KTranslate 10 - BOARDX, 10 - BOARDY
    If SEL >= 0 Then
        DrawRing SEL, Clamp01((t - SELT) / 0.1)
        anim = MaxT(anim, SELT + 0.1)
    End If
    If TOV >= 0 Then
        DrawRing TOV, Clamp01((t - TOVT) / 0.1)
        anim = MaxT(anim, TOVT + 0.1)
    End If
    If t < OLDSELT + 0.1 Then
        al = 1 - Clamp01((t - OLDSELT) / 0.1)
        If OLDSEL >= 0 And OLDSEL <> SEL Then DrawRing OLDSEL, al
        If OLDTOV >= 0 And OLDTOV <> TOV Then DrawRing OLDTOV, al
        anim = MaxT(anim, OLDSELT + 0.1)
    End If
    KPop
    BOARDANIM = anim
End Sub

' ---------------------------------------------------------------------------- message and prompt

' Centered in the band between the scoreboard and the top of the board; it fades in and out, and all but the
' start tip pulse as they come.
Sub DrawMessage (a)
    Dim band, w
    band = 310.5 - BOARDH / 2
    KSave
    KAlpha a
    If MSGOLD$ <> "" Then DrawMsgText MSGOLD$, 1 - Clamp01((Now - MSGOLDT) / 0.4), band, MSGOLDT
    If MSG$ <> "" Then DrawMsgText MSG$, Clamp01((Now - MSGT) / 0.4), band, MSGT
    KRestore
    If MSG$ <> "" And GameScreen Then
        If MSG$ = MSGTIP$ Then w = KTextW(MSG$, 17) Else w = KTextW(MSG$, 28)
        AddHit "msg", 225 - w / 2, 120, w, band, 0
    End If
End Sub

Sub DrawMsgText (m$, al, band, t0)
    Dim size, c$, y, e, ph, k, f, s, cy
    If al <= 0 Then Exit Sub
    size = 28: c$ = CINK$
    If m$ = MSGTIP$ Then size = 17: c$ = CINKSOFT$
    y = 120 + (band - 1.39 * size) / 2 + 0.99 * size
    cy = 120 + band / 2
    KSave
    KAlpha al
    e = Now - t0
    If m$ <> MSGTIP$ And e < 1.2 Then
        ph = e / 0.2: k = Int(ph): f = ph - k
        If k Mod 2 = 1 Then f = 1 - f
        s = 1 - 0.15 * EaseInOut(f)
        ScaleAbout 225, cy, s
    End If
    ' the switch to single lines changes the turn rule, so it is highlighted
    If m$ = MSGSINGLES$ Then DrawRich "{" + m$ + "}", 225, y, size, c$, 1 Else KText m$, 225, y, size, c$, 1
    KRestore
End Sub

' what the prompt card shows now: "reset", "start", "over", "resign" or nothing
Function PromptKey$
    PromptKey$ = ""
    If PROMPT$ = "reset" Then
        PromptKey$ = "reset"
    ElseIf RobotStart Then
        PromptKey$ = "start"
    ElseIf Winner <> 0 Then
        PromptKey$ = "over"
    ElseIf PROMPT$ = "resign" Then
        PromptKey$ = "resign"
    End If
End Function

' A card taped over the board, with big buttons. It fades in (after the game-over message has had its moment)
' and out.
Sub DrawPrompt (a)
    Dim k$, t
    t = Now
    k$ = PromptKey$
    If k$ <> PKEY$ Then
        POLDKEY$ = PKEY$: POLDT = t
        PKEY$ = k$: PKEYT = t: PKEYD = 0
        If k$ = "over" Then
            If TURN = 2 Then PKEYD = 2 Else PKEYD = 1
        End If
    End If
    KSave
    KAlpha a
    If POLDKEY$ <> "" And t < POLDT + 0.2 Then DrawPromptCard POLDKEY$, 1 - Clamp01((t - POLDT) / 0.2), 0
    If PKEY$ <> "" Then DrawPromptCard PKEY$, Clamp01((t - PKEYT - PKEYD) / 0.4), 1
    KRestore
End Sub

Sub DrawPromptCard (k$, al, active)
    Dim n, l1$, l2$, id1$, id2$, w, h, bw, y
    If al <= 0 Then Exit Sub
    n = 1: l2$ = "": id2$ = ""
    Select Case k$
        Case "reset"
            l1$ = "reset stats " + Chr$(8211) + " are you sure?": id1$ = "yesreset"
            l2$ = "never mind": id2$ = "no": n = 2
        Case "start"
            l1$ = "start": id1$ = "start"
        Case "over"
            l1$ = "play again?": id1$ = "again"
        Case "resign"
            l1$ = "resign " + Chr$(8211) + " are you sure?": id1$ = "yesresign"
            l2$ = "never mind": id2$ = "no": n = 2
    End Select
    bw = KTextW(l1$, 30) + 36
    If n = 2 Then bw = MaxOf(bw, KTextW(l2$, 30) + 36)
    w = bw + 16: h = 20 + 56 * n + 6 * (n - 1)
    If active Then
        CARDCX(2) = 225: CARDCY(2) = 430.5: CARDW(2) = w: CARDH(2) = h: CARDA(2) = 1.5
        If GameScreen Then AddHit "card", 0, 0, w, h, 2
    End If
    KSave
    KAlpha al
    KTranslate 225, 430.5
    KRotate 1.5
    KTranslate -w / 2, -h / 2
    DrawCard w, h
    y = 10
    DrawButton id1$, l1$, 8, y, bw, 56, 30, 1, 2, active And GameScreen
    If n = 2 Then DrawButton id2$, l2$, 8, y + 62, bw, 56, 30, 1, 2, active And GameScreen
    KRestore
End Sub

' ---------------------------------------------------------------------------- toolbar

Sub DrawToolbar (a)
    Dim i, x, tot, rt, w, en, active
    Dim lab$(4), alt$(4), id$(4), wd(4), ena(4)
    rt = RobotTurn
    lab$(0) = "back": id$(0) = "back"
    lab$(1) = "resign": id$(1) = "resign"
    lab$(2) = "reset stats": id$(2) = "reset"
    lab$(3) = "sfx " + OnOff$(SFXON): alt$(3) = "sfx " + OnOff$(1 - SFXON): id$(3) = "sfx"
    lab$(4) = "music " + OnOff$(MUSICON): alt$(4) = "music " + OnOff$(1 - Abs(MUSICON)): id$(4) = "music"
    ' back: not while the robot is moving; resign: only in a game you are playing; reset stats: once there are some
    ena(0) = 1
    If LAUNCHON = 0 And rt <> 0 And RobotStart = 0 Then ena(0) = 0
    ena(1) = 1
    If LAUNCHON Or rt <> 0 Or ND = 0 Or Winner <> 0 Or GAMEON = 0 Then ena(1) = 0
    ena(2) = 1
    If LAUNCHON Or STPLAYS = 0 Then ena(2) = 0
    ena(3) = 1: ena(4) = 1
    tot = 0
    For i = 0 To 4
        wd(i) = KTextW(lab$(i), 17)
        If alt$(i) <> "" Then wd(i) = MaxOf(wd(i), KTextW(alt$(i), 17))
        wd(i) = wd(i) + 16
        tot = tot + wd(i)
    Next i
    tot = tot + 8
    x = 225 - tot / 2
    active = 0: If HOMEON = 0 Then active = 1
    KSave
    KAlpha a
    For i = 0 To 4
        DrawButton id$(i), lab$(i), x, 741, wd(i), 44, 17, ena(i), 0, active
        x = x + wd(i) + 2
    Next i
    KRestore
End Sub

Function OnOff$ (v)
    If v <> 0 Then OnOff$ = "on" Else OnOff$ = "off"
End Function

' ============================================================================ data
' The handwriting font (Architects Daughter, by Kimberly Geswein, SIL Open Font License), the pencil cursor, the
' walnut desk (an SVG filter, as in the Svelte game's Defs) and the BMG splash, carried in the program so it
' runs anywhere QBJS does. Each ends with "*".

Function ReadData$ (which$)
    Dim s$, d$
    Select Case which$
        Case "font"
            Restore fontdata
        Case "cursor"
            Restore cursordata
        Case "desk"
            Restore deskdata
        Case "splash"
            Restore splashdata
    End Select
    s$ = ""
    Do
        Read d$
        If d$ = "*" Then Exit Do
        s$ = s$ + d$
    Loop
    ReadData$ = s$
End Function

cursordata:
Data "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32'><polygon points='4.96,21.80 20.10,6.67 21.84,8.41 6.71,23.55' fill='#f9db74'/><polygon points='6.71,23.55 21.84,8.41 "
Data "23.59,10.16 8.45,25.29' fill='#f2c12e'/><polygon points='8.45,25.29 23.59,10.16 25.33,11.90 10.20,27.04' fill='#d9a514'/><polygon points='1.50,30.50 5.95,20.81 6.85,23.41 8.57,23.43 8.59,25.15 11.19,2"
Data "6.05' fill='#ecc89a'/><polygon points='1.50,30.50 3.37,26.43 5.57,28.63' fill='#2f2f34'/><polygon points='20.10,6.67 22.57,4.20 27.80,9.43 25.33,11.90' fill='#c4c7cc'/><line x1='20.95' y1='5.82' x2='2"
Data "6.18' y2='11.05' stroke='#8d9096' stroke-width='.6'/><line x1='21.79' y1='4.97' x2='27.03' y2='10.21' stroke='#8d9096' stroke-width='.6'/><polygon points='22.57,4.20 24.83,1.93 25.97,1.93 30.07,6.03 3"
Data "0.07,7.17 27.80,9.43' fill='#ee8e9a'/><polygon points='1.50,30.50 5.95,20.81 24.83,1.93 25.97,1.93 30.07,6.03 30.07,7.17 11.19,26.05' fill='none' stroke='#2f2f34' stroke-width='1' stroke-linejoin='rou"
Data "nd'/></svg>"
Data "*"

deskdata:
Data "<svg xmlns='http://www.w3.org/2000/svg' width='1600' height='1200'><filter id='w' x='-5%' y='-5%' width='110%' height='110%' color-interpolation-filters='sRGB'><feTurbulence type='fractalNoise' baseFr"
Data "equency='0.002 0.03' numOctaves='4' seed='3' result='broad'/><feColorMatrix in='broad' type='matrix' values='0.35 0 0 0 0.155  0.25 0 0 0 0.1125  0.17 0 0 0 0.0825  0 0 0 0 1' result='tone'/><feTurbul"
Data "ence type='fractalNoise' baseFrequency='0.004 0.9' numOctaves='2' seed='8' result='fine'/><feColorMatrix in='fine' type='matrix' values='0 0 0 0 0.1  0 0 0 0 0.065  0 0 0 0 0.04  -3 0 0 0 1.55' result"
Data "='lines'/><feComposite in='lines' in2='tone' operator='over' result='flat'/><feTurbulence type='fractalNoise' baseFrequency='0.0025 0.006' numOctaves='2' seed='11' result='warp'/><feDisplacementMap in"
Data "='flat' in2='warp' scale='45' xChannelSelector='R' yChannelSelector='G'/></filter><rect width='100%' height='100%' fill='#4a3a2e' filter='url(#w)'/></svg>"
Data "*"

fontdata:
Data "d09GMgABAAAAADNkAAwAAAAAWBwAADMQAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAABmAAgUQRCAqBmSj5bwuDLgABNgIkA4ZYBCAFhBwHg1MMBxviRbMi2DgAoECPjaJUbs4RRZlclMl/lRDHGMccUmlplUZIabx6MTkTQyidg713z36tVEgX7On6nIP1TIyReC7PPz+O/9be9320GSeYCWxUApimOSkUOXRFV3fpDA9z69+ikq0ZMSpGrFgxVgwYGaNSlLQCsfJjcndWnhcm6rWKWf/O6kPvPCf7pa/0y9L09mDB9JMFmz+sIQAw/dJToB2HXQCQZnqSelw0BnY5YcfrgMOo91SGw7ENTubd/1Cvsc1d4lIPcPLm/9NZWgl76wByB1g0kaW78xFVeT3PpPy/HY3ItLuyLNtLYC8A/pkJ0OvTZ0pn1sq+24kcoIrwoA31gG26Ll6d4tvVEUkK2Bu0LmQ7KIcMYWqBSgRByAqvg3p2HpCL6luk7r8oKuKq+aLqft6q6cbvf6o6ldgGKe6NixWUtpRmo2gqOgj12iJBSPAS06GZszM6kjyvFyIUWS6/KBnd6zGabfuIvAoLULAuwSo7wxBAP+9qwDP9dvKzqADT6glgf3XOdco7HmxtA1qivaiwN/+XAy2bdaLtoFU+7iYVe7hrYRe0IwRI0wBut3gAUXPj0PqM2O5LIpLZ073em3vQRVyRUCQRKUSJIqNou1gioX75EtM/YoOdYuBpSxOxRfwuErTnuymf43NsFk7Tf+Y9xJM/ts9uu2z3tRWGKO/s3UkAUbjRFjJfkJxfuvIG8y2786vsrk+z65Z1+gEIrSQYROLRMTfUdkAxTOHxpEEBLAYDaA9CeElkXA/ijwDTjXowvJc/KDQmQgGbBQ2tEqh/OSAU6Ys0nrx4YsQRf4Ug2fMk3RVMgwIJpRc2tgU3P/RMbxiDMNkOjODCGDkZxHDu0bqUTs2B2RBr7kJ+FxOoQHZcXu+PI56v"
Data "+bkluO+V9VQv00W4q7I8Vv2AYa5TPa2cinc6pkOwxrE69oxKZSj6vWySrKflZGmv8zE9r9TTIhuBYMwgjhyzk5zzBe5T1nbNCXO3n6kFIEESEIQOTSSZybmxAs5zoQCAFqlkiCR2zesvbLRMlcBkSsiyE/0k+GVLXrA/4Gi0TSx7AbSmiwg8t+EDoO+Ftp9jvIwt+WDOkcL1m8lNDEUFYwkABjHFHEGAgDIYcJLMWsGkFSCrLGfzhUI+lpeO3prO/S0ri9YEACo5DfnhAuCpBDkF9GLWiZyYNVwLyZ0plOLuMhP3mwYgBGf4+euPHs0zieCeVTCHPlKqgh2RlfOxOcD/VhfRYYzxbiu7joC1EIQYD9fjk+1c/DOc+LLriz0ALbHfGJxTXJvn7Xv0DYZgaXoVJSOEElImprqlcIs60gcNW8WqLwSclOn8c/z0ZsMdXoW1dL6TiPoqw9g0w7vMqfbS/llmYFSU5fXQCB9FwElgvc98xuSNIGjTwhgzYLAq2aQ1931/9MErkVBFe/dksk5CMguHDbEiuF2ZWcyXSmcHCnfySryL0XVjzPRxoEwTs9Pz92JbgLcqXoyl04WSSE5fn78MHI9VVaYwRfcBwJwkMbIEnwr3citB4EQnI7oNUnQPCrbZhG4up2zPZjxfPV1NW1mbIhcgrzw0w2jXAU/HPihD3uMrGws8bQkM0Jr5Stv1DngIITaTlGOVBlWAE0LSY242AwXkgU8iIEKUrN24mGhUUSX7fHDvG8jn782mZx+lNI3rUcNGOtEQPDOJ0UzPKZtW9uTzdxmZW+4p7X0xxkgWU+97fPLWCJFElsvQmFWL4ioC8vHfoNgIWiORnB426iA4bt5DUpQiZrACvMVlecsudRDYV3316lYIldlUZKeYm6uoTCEPdgEnRBLF2aMaN1cZNur+IAjTm+myLPk5nFPmrbiRmJL3YoRuBjAhvEx5Cg40IcD9BezffPv2+nAThl1NCyS3am/sG1zq"
Data "kTlSH+fSPrtIQM7GTTusJzkks5Dn3Pr0ODOQUYmH/1/Qu7fPTIHd1ZbBUg3FpZvnxLjTsi1fmmGD1RFGu8osMzB4lFZnYyp4DmQt7Ar2VPOpSe5G+TiWdWiMWSzlvRTJuSfdEeTMsIayFS3z41ovp31djCwW05GhjUAyxhuqxqtSlj0JecOt1wCPCcmQ6xYif3hyQmLXDhGwtllllmHY45btPV6idoi0FaBWECS01fhy2DCiBtwCnSLveRl5K8eMURnAY+5M5HJc8zZ69Zvnvqm/JNPVB0Fgf3xlH0Dubo0ID7RVKI7BaotDBeyRAih+Z5iyuyWihk1jzKlSoWCXMULt6TZeDXy6xmYG2AcWIhQuHfD02iHIVUxLt33eOSe9CMEI9Qpue6qZNN8hrkue2ijLaTv0W1VfNi+dc5db9HKRSKHNjjsz4ca465vk+rzLXk3rELJGUo8a5W9Q73tzFBXt2jlGV/o8LZjToC+0tFBs1ZIUkQzZyMyqtqjPPUhM/cB48NHUZvQYGza7DEtgABYBv2SxqzlKw+kgyPRflLjbl710UHsaxfTvUMyw4a/gYK6o16+lE3bZkgkGB+h7WzyUJejPqUt17D6A4mYPDwLRUJlMwQ6xoo6t4mEB8KH/APcL2AptcCvAHbKmUxSyBfpQoitQjxCSnzsBEryqxi+pFvJZqcWK7Q7E0JI6JrOOXOYbk/Qqdr3FHgGUg6LcX+LU3jcH+c2JCVUYNtxG+Axuu3MCo015Re8qugjaQdrTMrbGGILuSJjFUq8CY55TjHEfzHUHbe94Rrbi0Tbu7VNYJXeHec48m7WbaIw5Zjpk7r2Av9KQnoGSc2HlwF6UlwGZe7m0lcj9Dv381zKc3Cy/NazA81XpAOS/M2bCxCaKqtvxYgPj7RnaPsGrsj59MgiCkw6fzlZ7iQSJ9INzA3tKoeA7v7w3s9seePQOJ5ksixmz2Aiv3ajdXqNocaKCEbSwMUGJ7tKxDzEInv5L"
Data "6IcIxXcJRPLj22jPXS8TCd9fyRVj8G3mpVLrZyFh1ZhL5Oe8640XvHalxi0xmy07rcQcIU8fxOTmgCOhJSrq8cJC3LAYViJj3pREsHvOOwWNnmLlP2dkLR3birFM7fEWRS2Zp4s7hZZWiDu2IxF0hTe8wjvoyNWC2+UuTzWNGTZQmEbFVdsIG/CFczVNtEgl2emkV7LrIUZIXw+xy483KBoCvttmtYMbY45MlTqIh+0iS+OioegwvMkwr9UDgVYuO66dGTgaCtbf7mO+VS/gHdSQFc1BnDIR618cY+zqBXv4Yf3bfrGdbcp/X63xmWsGFjGCLxblN8x+bPUyxzX2KTvdcjwSBUG/TiyRkg59fTErci7VlxTOIPn+U/Yfxo0x0tE+dTjT+pWsC9c9Ce6czTo82YgXijv2LPj+a5CPCZm4AokZN/7QrS6+KXfU6nLXPjWmUQnel0boJ4R+Bbl7a0reW0/rYbzNHIazqnddGcO+b3ptNS9YiU5RZ2D9FwMYLxS4dfnKb/cNQW7zCj4OUFI2/5Vf9op7WqcISbiJ42pVW9xBLw6VpJkKlxuTfKkUpt+5yZ7rWdy2H2+u8bglEjPZevder7B6ImBNAkuAd/47yjHahdeDiMweDpjqOWcGRsKYVaHAdhxpr++35senIxWPI4mAdHqXAKeGLQ6MjzqMUGqdBX5xX3OJJtIjRGQRwZCGlKuHTSnr82N6A4DzvxkFeP7R4fNBC4l5DCcqKZXkQ8iIsKJxxJLWNtvSVeZ/WnPKqgigZSt47cIgHPCgFwiYmXFjfLu9RS5uMwOWQFLOPurcey9gyDADtPa0F3n1lHYXALdq6xPkyJGsRf1rTuoYAR+rZQ3Iv4PcvlzwhGdLJ4JujIKVCQi3VnYC0ajE/feRmaMPylTEhyFCFQGLwlF4FcBqKeyCsJvVt2KdH0upX/Wug0OFo8fqcCAhb9MJLV9pkj9lMCzsVTlj26x1TQaqLzzRqvYrGjh70J2e"
Data "wBjXmiTL1P0tHiR0P3dj2PWxGqjSg7Foj5INXOO+T9WPWTMRSIe7PivwESGdIic17lF2L1W0sYz7GavwEeno5crfoCizRCz/xNO/C6Y9v4FxrwIcPSiCgHVk1uHGiDaO0Z+yh9m0erwALmk4hJzlsTWIfIG2COeL3J4+WARkRPPDfJGPQI9Qyx1oGnLjtiFaMgmUY9ULCG8VSJadSgCZcL4wNahoyC1GAdWMLakrTm+vfwFN6BHaz9Kmod5OhJ044YdVAdiCDfRdrlQ6OCNTtDoDHADDDqE4+jzad32oAU/q06yoxmohzH5DLwrrUwDfgEoXVN+5imAzkQBw7oNiUWYj8qTILm7jK3Fqyi5xXN4OAXwMvZM11LOOYYdCko2VM+Luy2WNrhunwBMkt+91MOwa5opI3sMfy7m+ytgK8HDjjBpd29lbRMD4yUBEDS7VeIgAD9ucaAaqgZFtvqr5Bu4MAU/EkHe8B2/2SzFRKdlnfdFfv8aB5flQJt+s1WOkW0YQJFYCP03Fngx74Xd8Ovyha5INqmwMdIFYFTiY1OI7jGLJytadbt1zaqJOdLbuPPjR8u1wc0W8zqzCGji/Ozsd2qdNG7RWeuPOm+5sNXUmS+XeAQTjUWPaF8aidT/x6WDX8KWZqGE+RtvjVgEgt6mSdRC3uQeorqlcpTls2CTg5Eh3TmJX3VdimJVKvZ7+fx7CJvNVkObhwS115bTUC5eVbWtvLGiTV7sP2qrnrl2LVtr6xMqtwBzNS+u7nk9z6uRUE0DKIlTJ3XDi41ev1s9ogztX5xxL0WXay0PhwpUz4drubN5ava3Oo1EgUHaqZthXtYUFVWmc68FShk92HsnC0PrBvLSchH6ELDOFWJg0Md6qKgm5/o7K0yRNmT9LEclxD5PniAT+iEtzVJVmst9cupkMyHfwbS5XtoZ25L1nLXZBhb18zLabDx+q+CT1MpaYLSc2ZLFoTSBAhl1bSUPiOqhzHQpzF8RHDnvd"
Data "B4Wk/JsNFxdAOvR62loG3GKr51eYZtsXh9iSJjJOx8ywRWTaSZ23cuypY3xVhb2aSWnXPDWr/ErNLuleIg9Xmkm/VMhb9uMPN2GBW0TstJUlZMRnhKJvk2Sxh+RjyT7Dcixsu3ww6YysPwecwkug3/XTTTXkbOqOugp8APhJFmKlqpRy0OMOGnZrxowC5NvyPvh5MwCeEikfYquc1Equ8SoPsNuP3pmnpuymenrtmsrwfHV+PjYh5xILmQX8ff3bvHB4Ln2nBkTRm0c6KXQPsIza5Bq1OMwE4alfLNVDOV5EMA1dsSjua6NkcL3ZgVgsE1d+xl7dQuhh6BTcDpOFMbtPReJSUlwc9sq8P6oKffeF4eKSqjBtzFRIdDLSl2hPEoNx6MKM/AyM52c1EbwQVmHD+kzNpRhjIZ+2su2vMo6xqxSq8anWQdpVN6NVyAPhxskmQPq1jYR0pJE1h2DrTkQAyn/8du6L6TY99qD8NQjJopNG43bj6q1asF1FzwxJWBQsbqhSzWZFmXXSYY6xZrEp3FDxScBHOggSIHI5x1MPr7ntjVLGAMqsbXtUs1nTc3iX+wNMlaITdi9Qm7IQhkHBbZ0iTayy49jp4yHqFXNZ84zzoRkY7mn3pK/u4xTmWAdc0UYEk5tJiUkp596ZjvMZEFeXwZvvRln732kOA1PInWGYQqSUUSfUnUXjLry5AT9ZOGM3u/xz0eEBrIHTt6qheRrarGrJs90rjFWYSi9KgZNWcL7PFRRGOy7DGNvgzflZEB+F0IV8DUaBUPQ0BATzulDne+qt9Y4xb6FYKiiQQ8HeBmLpYjrcr4X9fRLMIwLmYnr2/LwwQTw3U+QQE4N4zL6fAtl6IR8ES/UiKaKLRt33N2jP9ljg8Ya7He+ucD87wuk+fjjQFhEt2eM87AFelc7FhrJDarBaw8eDwrEp/mUos+iZAf6JieZHMkwHO+HpokMHrFskkcHKpPV01C3hfzX3+5RicdTNYnKk"
Data "gSVGv9WwaaXiakXIrU60qO4NuK2w2mYiO+GWaMD977x/u3TKPa/VLQVCmLtqbAhBbAtI3wX/Ud7bySbGKBfs4SykzUUrc3HfjW4aY5JXM9XuZvpSg8VVIY3rLycDr8z8Vd5fvRbfTF2VZac1wK+5Ol9Kss9Q/8XJl6p4yTI2YPNwgbOCtS/KVlOpZoLppCWi73MPDPhc2WEaEEitO6ZNuPEJbue4dHNTUSeMJDHlYzOcZshaIwdcvpdkeqr1DUoNxw2V3BA/XGzHi3PRtHrdNie68AlUI40XUD4pIuX6jHmOZpzb0yMzRR8Uhhk1u4hm61eIfaW5Wc8M1ajVhBA/WOTGoTPDSWdeS+YjZPnZeMxAqy9nEtXzXwOQ5REEUS2wXOI1eOkVypUSBBWBaScuRaOnExvKMTMiRdN3x1oFeiyqKqmZlEQPGMEtanUHhDY+iy93q1Szfqgdv4dGkeGl7TkU6vK91BPnZajaZGZRlARkn6ZsxpGqDSLCWLljd4TALB/MQlJcM9hrCoksjmJSrE5lxz2KEJ0+G3SADX58gA5Mm5QIb+0Z+Z+Ms2AMkT1TkVI/QmQDOHkp5D573PkwMAhozYKYfeGB3LpHyZHDgQG68mxeQAGctldIiWpGUAb0DVyFsH9ZVDr6j9j7N4mHEX+FqVjvqILrUQxhWnheYrW+/pWlETSk80ME1zEixktDv6H0NQQDO5JZRaAdEAen73ylR1Vq9PfDZJKxwI6GC8q89P3j6IWrEn68vBzbSv9sjdFV2WbqBTQqBXbXhMVOdai3bOn6Qqb0xF3jFNBMFgwVE+w94hoG1bVsqUqsX7Lgbdyu/eC0mJ58RKxnuqqIVjOpSNAU1Lo+0Z+Eg9kLpycN8tu7AgpkOQE5gPcpgNVDz9QWZLRyD5fE4fVsmyS9McIYD/8FjomyhFnEjkFZV2qpNwu4fzANZDJjH004VNhg7bWQOiZ2kftKe7icXrsqICCX+YQrunAxyW+KFu5l"
Data "6cJ+8yVMrJ9IED5T9XLhv8AHwfl7NCllbWGWNQ11U1mIGG7Wgo0CXoJjfTAulU0Lo8cmY2wXeDYb4xiXVw7fNwULwrIK3lJbxgugqFZiePLCqi4G0g2cVyK5BP+sbNI7+uUEImIhA5wrpTKnLseJGHf5P0x9CJRUEfbplIQQqZ7JSkuZ5lsbZmvcBtqCY1VGF6tBVhidQ7FZigcMhSnevmVFngLn6tzsw7OOzZ27YBoc3tbSXY6joGKizOE6SVVAIThKg7qglbAmaCXECWNoONJkEoSSAjhbxZEH/a9O/HouoVlgkFSU2XSu6kmrcyiOnVdD2nBSOVifWsTjBg6X9+sWTNuWohwJczPzRbkCcO9TUrGrlTgZ0mXnv/iSmpIdrFFxeD7RRm1JQzSmZAntU5ND1POSubM0y5VuSnBY9aqnqxTfgvlERjBszNoFLIQVlGhDhHH9VY3+kRByE8o9oz1MvCyCO2Mz/ip8dPhjESo8F5sFuCKk0Y9248qTYMLbiHyCaa5gjnSOwISFZ2hSXzrJvdz98sm8gTcz0/EuHd/CQ2enGrMTSsOn8qfQ6W/p1M5q0c++uFX9Valz9GwpWQIYHEQoJ0vtSbHanUkuIocB72K4Kl0VUwIVWWj6v3NEu2HWYBtEkhwiJU4q07vi/LrKpuAQv45GlGjtYc6/dSZqsBWTq0zVglgVElGQMrA5onhmrP44Nj9isx+D8W8WmboIs+mzKEbyF9LacUx5oNNUDBQGEyQHufz9V0KjqaJONxBQlI13+ZQuzqv0D4KNNcz4v20GocpAScmaeshg4N6bXs7L9yZVs1z9vmyFR+7VDGVv1M5LMeZECIuEWsbEay17x9HVlH/A38dV1OJ4T3ZwVuyw5KzciVefOLP6AslWYXYnukhR0nftUlHF/uhkcU18sSzdfap33FheERjODd97pG1JlDcM2HtJ2yQMjoxMeBzw+ziOND7wAIliLItgAEM7X4u07OO5THwPl38s"
Data "k+vmROAJtACQ+XAiy7CnzvuYkBVIjXmy969JZJfyDCiMmw690KQwcH8ziEHhXLYU9ivcjtcie4gmgkSGQiZkkybVsGOnkoWUKIkDvYmsxeEfYTlY0BF2TA+HBZhUNUmvslFlZKiHZyenM4fWO1KydV4DYEBkJlkphS6iU+D0dZHohBnWOYPumLAadvAg04CV4Hak9Aa2ZZbXy62GJvd3pcGtIlYrcGbV5mXIoqsSbgr0JeIvevhuzvyPTQ13Je5EtDM33hVVjPSuSmqvT1uWG1DUGqJlN+IzkSupRvrSkOr6MtI3ARDXkuSOiK9ZOfjCfXOrZFmCIlFoqWv7zMGdtuLZJQnC1JL2GzcWpzZFCSXh+gBZHiUuh0n7nCEFsgY+5f+0atfdwVfwtUzzuNT3Af4LDMwPJOtX8VuTcpX/oKGqpqBWda+qRZx31WFbHjiqtotyAnI3L4h4eqUnrl9s+sFYppxboz4LtCuspOlVmOQG4dJaUog9UlwkeYT3xN5UxqYneJIHAjvlVY7OAKgBtfwPZBOOTmH3ZI2gf0vMM4qCDms5Vxbw2zUczzDmbN5AUCa/LEJx9o+aRa0AE6RNdaYb47PNopbDscJyffTdshnYyfmcHOIZWlmWQd5rqEIhmxzGTEuDJ3FZVet8gztNvxzUVFo5k++4Gz7q0JiK9qrakrWJ1UojP66ZyPpx/A+0LzdIH1BJLoIYebdMNZEHcg2d3aBkcgU+YlMh0C6B5pOdHFJsjHEnqxgbFdcXhthU/ju1Fp1E39MfsotKZ7yF9a4wgcItXVSCW5wkXUpyG3WBR1IhSj1XD2bQddhpjLr70HwMBY6lanSUglnIhHZaO7ODlgAhoZWw0WYishK3tYzwAXvyG6IegQAvww8VaY1Zap1j0lw73Ml3a3bMdRkD86DQEXWUEzZPV9WYuGS105AaW6z+7dI9+lLh9VCo/jJSeHvLa4kO41l08dgrikcc8jVkKZ1yOx6s5oh7qT6H"
Data "UkqS0YiICTXCCc+FO8lZS+fPRCT+HZDkisSV0KB2aCmsngytDEB2qazHY0NboId1kPAL46CGRGFTB478CpvOQnSjjikoYLsJ+n0o3Ig3kBH5kAI9pGaIPrzhbCm+jGALzonEG1l3dzHRF9My13CnYsBOuBOugxZAG6FtsMZkdPn9TjUgKshvkVrRJHuNNiuIIeUx3hTHNscVR3+mcD2yKnVj9PXqRCUBXorChmeGFqV2Gb3Ms7R3VdHAuR8y4YSirUTiO/azn+SYRWw4uwBM3gqzIEk14gGxgB3swZWi9an93feDzdL00ZiuVNyZfAdOxGF6yOX4+kxCz0seWzRRUYexYTyY9MlCOuXKzyvjsv2/XW3YGXpoZj+NIEJaQHFJ+DQLIrZocFukoWKGSkfz4apgaeJQNsOO9AehVt2BmDNbLrzYsfjcgoPU15uKqFItHISOdixWN8/O9k6b40spN8/cunLdxnuYkGcvOixpFmOzPzvWGtaSZ9QatMADOf4YbkO0kTLjw7UBO9Or+fPnVcS78hJb5PMqaUWwO3hoQWQw8pwNnkn0sih2lY6orab8P0IPz+F8F4JL3Qu4b7XBw1lNvQbPbvxUa4be1N5qKIEzxjaMU+CjvhNFKzdHZjo4Z1J6/S5jhDFpep7+4BYARVAPq0jXf+uNzAD5OKnh+54S6mMvOiVhiO9h6xNqOnygw10xnNctPcOO648JHIn99nQSovPcj/Z1WVtLO5ZyPnrxdHpfVkHq52aLjvF/ugTHWHonG3p2Kb5pUnB3NlUL7tPWBQdYKCLSLCM9Q5DaHCmiAqL/GVYCz+ssnJKQo7y2liJbX0DD/5+aVhpXl7RfODPcPfXEn3rJIG2U7REb0Igbr0KniPdFLaPFnEuLnSKvEiZH5UvPg8dPfBDpZWYh/cY0biFS+PwiDj2HycFboFbkbFzJeQvETHiTgkHqqIBAogaQZksw/fmOJTpRGuHcItI2h/LIT6kiLMBr4aJw"
Data "8THlSIqOnvMQidwUuVaQDx8M5u6g0UpU8ZheFYCTuOZF/L7oehpBKtEmDVw1zT31ZdPl3q6bF6Ris4N4jdgY8GlLxAbdjlQFDjOZ6GfMI6SL90onx4fPvj3tWNqioKzoUM/zuPxP/3BsMy981NGx/mkIybNpOQiRVe6WuyBS2+w2QUxt3QgyuPLo3r7EFqC6uzTErDZEJDfzUD/cTTXlXhvYSaOPVqGP/vWCs/4lX5CtTY9XKRWsCHoKYFDIHFnTfjU39/o4llRDbBuT151ZOLg6cVtU2bNBmkaoi98q8DmegnAR+QP1D5EcvWLXvZaoV7TFuFZSKfk2S4AhrqDwMjbvOv7bo9qlK9CbCFY4gLzFwR2U2VXMMEL6FroBH59DGyQV4BbRdlF2Ff4nQaTF07XOaPAt5DVpG+F7KGQ97QxpZeWSqlWNw7oYOgtsXBSrHBlYakfmIMrsCD4sjqoOb1g4eRZyK9KL385YNaL4JbCEHQ5rTxbNhf4jNaGXnD+ng+lA4Ge/wiBdc1NEOByXz4jZNWT7pfv5T5l1hUAMofukx7HXcXk04iwSA+lFA3U6n4T5Ta/F6kL2xTnBpi22jh7eWNjdnAmjIiKUZo3OynSk5zO2hFITaY7j8L3wkhWaxASKFfttYkIJyupKKx6dFKoxYHMhbqek5gMQGaADZLdoWI3clZJZG+8LM2je95bLLBp9RkJnerCV795Dj52PKTqRdQOnOupV7Cw3RRaf1WmswTUpIQUyBRYPrnRn8MxMhBFv4mQyujxkk4skdqk8SJlAr9FPydTkUz4E776wZa2CzZxRYfoS7WB7I4rjU1EoLdbQkcUFb09gD6J3jhEaWDB6mEO8wF+mdMkTzJFUU2L62vzkOvU6KjxXjBhMKal7JN8ww5mA2aA61BIyMEOaUML6+O2Js1XTwZ9pvt1O3G2s0nAvvZTdyGcVU7WiGmdhXUxyollJ7eegkPyFM8ULEZYi1yA7D2r8LDLTvzcG"
Data "SJ3IwKaybhIV+DIQsZxsFeWWC5ZHaxuMIAx9ZKyIoW27Iu0yBjpcYmtUlDaAbe2aZ4hKSqC65qxC9aWm2LFLmECz7ZyQpkhi8tj/x/qhTXCaCK6jYDcsX044ZtAIIhodVWx7isUb4yM9P4vop/sFDVlgCXVfsEF6daMuK4o8q5zRaeRbQ2+kpSbLwSvCQDqvMx1dctpMyN8q7EO2ZrDLYDOhTnh+f/tiGmsYD99cuCBXUxIgsynqtmYCRAtov4Q/gn5fFISrUR4VzJKqeLggRne36D+w/cyoDzNi+krL4MBs02Do9OBgAeatrJSwmvaon6WcF8haYAF27BKklTwCexv4ic2mQwjPRM+9oPcAPNvlamU+BB1u6ka3SIJGkZ/Dc7An0Hp0R6Y58r0tnEaeKmy0/+5L0uopXYr+AXkBnGdesAd9rIJ+OhAEfQvzoknOeQiylKrAfLNNrW2ORmyAdoEG0gBvWZ4YXg5raS8WBWOxZjN7vZ0731JSLx/OU3hk+mKImd6GON5GhNHhIy0MnQ5uErks6vyVXjHzRznVrwmjei8PR7R64L5UMHK960yfSFInJrsU08mG4+vmY6cFDpM5GpYNvaEzt5Kw0VcJHCHsZUhR1KsVEI8URP3QWWl2xbfgkCF2N09g+k6J6i0y5+imF5fkGB0piIWduRS5Lawy6X1gQpWDpEgPB5OHZ6nL+1Q6tSwyxZ84qWw7CwdwwECE2uUozgQXgYDAZPPPC5TRIN2USerkKODwHb+FZrmFkTHgYekIi7i/wsE2MxPUP/0OwSbGNVTn9IRqiIKPH3dC3Ngd5f1h9EpXYpa2NNxNikjD79bJ0gGifp0+xVSukuk+S5BxtIJw7QrqH52IHLQTW5SBLS9iSxmtN9PZ0zpOMZtd1Hk76JGgGdIYH3Qmz7MqAoUborTKrTE0dWcLL8JDTI3+obVU7Q8YY3eHf2Mr2D/O4assqEIa2FMM+Z+idg3EuBwaOPsWbXwKSTdD"
Data "HPZWBKJpr6HmRTC4j0WIBIzpZAvMYCrAa1WHlNI5omwTS0XSF0XszhReW5CWhtQixzhfU82IElBdGnkEF0h1/vxSJ83FQYJedgPpVDphWVhJw2jcFIk2xB3uM4Z5MQw1GRbXXfTbsz2OwBR4QjFYTmNY+FOu5vFJoecyR92bVFTfOOeif+UCVU1gtjtGmKVsfr2w51i0+w8Mu4vqGRdlBhM34mF7ONn8PL5vXJSRhSpC5DsjnWAdKO/dnJn/6nx3TfW6018dy185HqXxJbKOElcQGFdn/eytUkxB7UCNBQ5dQW3wD9hyB6Xy6eD5JIeAeNbFKPA8vyqx1ay6woCALIelb+c/odaeh7+LPZr+aVjO9mgCA8yBVYTwc3J18ddN2tMYmRGeWYXVEil1lEHPdIkRuRj3XiBPM92a3/tDmWATUnG5bIKD1UyNzUFc9CIAuW2kHFewGNPMeJL9F41O2bA8wI6B5GWgfaL0+89Ui2HmUWxQTxFmRUZ+vnbBHOOELX45IzW/BOuTqzJrY6eCKgOXGgGiuRomFPCuwcyLg/8dNIaPqPMgWLvj6yEynYaq/ITIw7cJ8xatztkU25ji/kxum16NXt68/rWCcrf1cLYdkUfwcq3b5oMlsaIYF3I05KXGim+ln4pxBy+wzqhGNhKZ76hirXpHxEGQa+DRKMC6L9KzWyNQNle6y94snqsBPVJ6bur59/L87JM8xaPDvxg4TiZnpCGdU0ByQcsHOVQgWhinTNsoQGqxBsB/H8Uhdu+7CFUj89WMaw6OxlIU+otCKpmzoyVJLbxBnOIBqoPx+xiNgHu084g8bMnyLK67QNG/5U9Zg3V/9eZdViyOqIcfBCcavUkDoeyukyufYA2nHjdm26Yc+eJ0mPVx542yXDQqNGTtQkuVAEqqm5g+xXRcg0JmDD3tx/yW+2cNsbUnBT7ckUtFuUPDVL6wmPZIMOnbAsLD4EYC4m6zRBBFmUPEY8kmbM+BIcI/A9Nu"
Data "1kArutwvJ/4d7El/rUy3RtdyzOyyduo7jGTGjApCyPKbrENUlhtiIaM2KEYXFxxg9EGm2IgathT+KziKouhRX9SK5dB4aDusoqDzoKEeg54PLXEh2gT1v/9HsgSp2k+NybOwGGksZZBREGKWKLvqqBEeotRQmkA0cKN0keXpw7hzoRiebH5CBpJImUNuPmfx0Qy5/DBFXoDMETaDG4jbXSAwhljVINfLluDpjHv876fub2NLCFKZJGB4pCL1qVtPRCKDlD6DxSIXooaPxZon0daQtdTQ0jgk4uFPEUbkzdPCrSTp4Rlvqv5T3kp5WHHQv5I44TWeqHHhj1d4GkTZasj5oSKIaxqsvp5z+10R2LwmlliKtp5jDsKDoNWHkVDtq+T9fVg3omszHzvr04pcKCymNKZQ87IRHQ6j1IggzWGZZ8t+soVad3CExcJayWnYlnm+4B79clpxycbvJ/rxRqWJjpLMJmOVK08KKG3AyYjkEP2zsonvgrbCMEMMEBQsiN2nVUY/Pq+IGggS6sqrudVZ2n3CCMqKx2LQDY/iEvwXrbhD9KiEuacLjZPuxv9KOqrcWpb8n6AjdFYMz46x4ENZagvOQHQR0jCqrVLMQgYoLLhAxi6m9M+FJj4Fons3g0mZiJTGeGTnLC33ge9dXS8/nFjLQ8m3VOFzJ1djweLlIuKEmCan7E1NmqP4hMXCclJ7Mun74CyBADEPxI9uQMJqAkjI8KnZfA4RUowtoDgzwhvThIihLC7xTCtUhKgUAeJLczOR2hnATuG+a8eBv+h4PDeSx6G6o77ulwe+nB/DewzDEvCUEVH8myMruvYEvZHUo0tC5ieROWJtJKYoZmBLD7pBRgbZxlz/fADX1XOhadeoOREkcZDlTBdJGxsth29qMyEGsNkRxJpAZCPuBqEEBXtHYb/exUk5NZ9h2pCT9JhLs0urQlorY/q+zuj8haX2/10NiV/0v0jPml9gffH9PQdZFSEH0u+GAs1x"
Data "093NkmMtMwjsnWwrZ/JdT8NjHSpElKF35psqNTHd0Tk8xf7MUiFCErQ1fi+jCDu9HPLPIwib61PpA86BiXPFrWWMFtk3Wk+fHOWDrEM9Xov8eW37+PMRigIX+K/dfS7Bcs6HnR1x+TxsC/Cz2QLYUht2IYxeGjCshk+keArDdZKYlLup5XJ7Str8zMQc2gHlcZSTJJDkKmw5KRFFtw1h+JJ4Rc79MCK4XeUZJv5pxKadRH6PHlNF8d/xsom2ImSLfFQQ0unrDPwT7425GRhrjfUk96kuPkZmtJKG437iyj8YRJ0aKxpW8yrCEOZlDOnAXFnYulfEGuXRVPyRyooUgt1kjhCPS4V95XKRv65MmTJHiWy4YkMf7byi7p9PaG3pMmn/JbyTfeeV12UmfmILLlRnciJbGtm/oCxhRkdIoM4gDjLY+dRTJ+6E1GRZooaX871GVXPxkpWYqPBK5VeghU8UpKCQ3EfCEs54DavxGmxwmrKkb02QOFSTJ2/3fkWGULL58df+4ZN+Cc02flAGL/LlAGJaG7OSIveVg8OQ5+QMHik2OvkAsxgbGdsbBt/UUYTeScmhL1It7yV0Cn1n7dQz1S2K5TmepWnh3d685hhdu6UelI16Hm9W5Pn5xcc15j/DCm80gJPc9mzJU29mMGB9JS6/y0VF6kKvakrrBWgF4+90sv2+kI3ykn3IxQXIWyeC+ey86oRNZo5dgn2BSy6VpfPt5mJ1m6ZpS3FJTjVpTM7TpX73QljlIMnTI5jTU+ADbUb0t+byGMWRGdKUcSXCTyi+W7SLtBRpA4J8j8+cyvYA8mOK+scYH3Tw3unoZqQdaUGUBSLf+Ynm6bPpx3g/pov74uyH+3AoTxRgpfPGKS/HYdyRA65XsksCItBuw4m7VPIrgbNGlwI3OvzyhzBrRS6UuIf7K7YUPW+NTCx5OJql2zDu452bIDsd3bo7ozwekYlhy1wJ/rQuR4/P0QkSd75xPsFMKlGYbHgC"
Data "kfx+mKy/zF3pHUzzzDQaFTMa4hxlz7x29LtHDV/du1gCPp/uWVLG3CaRoFmuHEZHO1Pbnmyfg7PoSKYQ4mma07QvqpI0ksmOs4ZzXBfA30+KIKoPb/+0X9i7/xihdzzviqk51C4vFPsEltdn8jtoGv6huTg//cefeJzX+/4SOh3rMaINyQIG+cqRFdGu+otXe48KdrbuRXykXE4VxrFgJjSlRjxMsWGc2HxcGS4f41gMb5LN8xPAQXPtdN/5h2QTMK6eXUIkuwN9BuC1/T+JN7kmE9L2/QyyMZMOYejI/eKM33gAL+6qFj8iVwO6YMsOzRdSyQpA/XOCbAKsh1iKO7K0cB1hwZFMYeqhYAfmIZgDLpLfJ1e/gho+lKC8nawEVAfmmaTPCg6wDwpU8flTSWb00ieaHz9TFUD2zz9kFDD43T+NDxTtDvhSnDTf1mJMrb/m/rC7IjlluwkokkluQSFwbhBv9lPR7juHBif12vrYDPw32t1ViPIy1yyibjNo/+Umik5+mPifaWfEIUqJfxHZGTy1nor2YMCy4qQjaosxiy0a+G0U8dgMqJffIcZHbfero6LdHUPpScP6Rwfm3xPHJKk8sJFGtJsAjtrtnm2Gda3bGNs19F84zvV19VzZlh+WbJxXWJqkwaTHadkV9mkLjimLdacb+K+BW8b2SqQnBn7UHvyiPNYjaIydEPtvAmQRXI09X9qlfToTUK+8Hi+JmgD64mOj9mGX8vFanqbOAiFOoUDu59J/A0CfsRUKZOcHagc4WUqOb/o8ff/Ou8f/2xYAdp6PetYMiPmv3ywWPrTGxs6TyVOSasw51p2dDwNeJLQTZyZa0l/xMHugk6nnXbd1FiKw3u8H/HlRaleh5r+EdBc6ZDGQcdz5vJj5BXU+507uYo1Tb+7Mh3mR9z2968cgrH530wZjVypzG843Cc8LnLyxsM24FsvPASxLAiBPIcxE2f0aC+ju3QMzz/pL1819hPT2OobveN2r"
Data "HHdet2812SALdICwsxswR9hjXUUI9NzFL4AyPUu3D6Hni+Z+hC9aT+31OdP63qLN+QGHeyhXx1lzMRE7tJAACMBJD2D7k2vudD6MPv+V2fH0/8qXmvP+yDG7qBNA5n1rCDSDXWAIrGQkZ5gPa1tOYw6rDTk6NeXQGoBmsKv+SuKLsKKLSeZTHvSs6PnScE0OQDPYBYamXClRU8yZAsf1+khAGJbHrQFoBrs6X4n5v6+iNheuXDo0EECMbbPjhMxiUtJvaBwcmNafHD3va5DUF0di+mb6/+6Nn9cbwFZQQJUHvhVetPGVgJ0e6I00Tb/sftBm8xI2TY/XN2K7QHwTYUoT0J0QtuIlAik1uEUDZTmwDs6TpBAaxsoFjM6kMA2/NuRiALbfsvYSXqdithM2RZ2aCW0ToF+f+C/eTNDmgcgiAXYjRN7+MG6vEvaSfyVFi1w0ZqMx9tdjWCMRhTCMgv16ccuJ36k43UlogVS8jrfRV3cxUvuAno5Ogbh1ErFVYZ8Uf1FA9gkolBIfBOQk1B4lsltYMa5eKmFnY5YAMBDpLdG/EMlY+QfLGmwHZ6gdhDZgLgFuAdirWtFNlFIikDUGr1DAzHrkogGhNJKVRJ37qI3EzD9o8Yu2THSeYOcMrrlYnY3RwHlS7XypdD7kMxQKsOmhz6/RF9j+ztsqVh+X/8fCPZxyUDMAExec3Tj5QJzpqIaRQhGsDTdMrK4X2SkIXYm12mDyah50GGPTTW75mjoNcApmJjcQGgzeNWfGnO8RWEQFyX12G05DBEGoigTiXmXNeUxi115IcAoiyA3EByN2zfdjrtcjClFBUiLRhtMQQRCkNGzOZo3YjSSyRrGXAnFPwJTA/JJsIVz6/AZLbxoQhgmQZYw4ezCXMVzC8CagWmqCjSuAnruxhX+pAEI9xE3SmRBnAJbTcKuqaTYwALgn+iYDQhF+BhQxxAwYm1MZcLGGMhBkajOQosUiIgKBPdRoX7duligssE25"
Data "Vn4faucGam2o3kZNAVQtCXQysdN5ULna4Zcrlcv9RqU6ZEKN398qlMdG1RDrlfpwdsfF1GvSSCSCWvgaRbmtI4WLiBl7/qKmG6KZo73da2RJl8NBc5iRPDsOKNigSbPuzPEsigQq5lalhkJclN7KDcp0Yr1uRmYW23RZsl+jcn51snmra79auaZ6E1SgTMGXfxbU/3eDnnDQMLBw8AiISMgoqGjoGJhY2Di4ePgEhAKIiElIycgpKAVSCRIsRCi1sNT+aEWKEi1GrDjxEiTSSJIsRSotHT0DozQmZhZWNunsMjg4ubh5ZPLKki2HT648+QoUKlKsRKlNppvhB8s9MtOQedb52mZzXTfNEm+8tcAKs51022vrfeO9dz7YaIefnLFTmXLDKvyi0lk/+8OvfvO7x6qMO+e8Xaq9sshlF11S46nn5qjlV6dBvUYjmrRoXsCPyw7tOnV5YpLJuk3Rq8dhG/TrM2DQMy8cccVue1x1yzV77XPQIafsd8CYWbb50VHfBwrme7nx72XBh+GXGe/AFwAAAA=="
Data "*"

splashdata:
Data "UklGRorBAABXRUJQVlA4WAoAAAAwAAAA8wEAnQIASUNDUMgBAAAAAAHIAAAAAAQwAABtbnRyUkdCIFhZWiAH4AABAAEAAAAAAABhY3NwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAA9tYAAQAAAADTLQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAlkZXNjAAAA8AAAACRyWFlaAAABFAAAABRnWFlaAAABKAAAABRiWFlaAAABPAAAABR3dHB0AAABUAAAABRyVFJDAAABZAAAAChnVFJDAAABZAAAAChiVFJDAAABZAAAAChjcHJ0AAABjAAAADxtbHVjAAAAAAAAAAEAAAAMZW5VUwAAAAgAAAAcAHMAUgBHAEJYWVogAAAAAAAAb6IAADj1AAADkFhZWiAAAAAAAABimQAAt4UAABjaWFlaIAAAAAAAACSgAAAPhAAAts9YWVogAAAAAAAA9tYAAQAAAADTLXBhcmEAAAAAAAQAAAACZmYAAPKnAAANWQAAE9AAAApbAAAAAAAAAABtbHVjAAAAAAAAAAEAAAAMZW5VUwAAACAAAAAcAEcAbwBvAGcAbABlACAASQBuAGMALgAgADIAMAAxADZBTFBIKkcAAAH/JyRI8P94a0Sk7uEP23bXTrLtu1YqaRACJCGEVDqhV+nFAkqR3osi2BUQKUpTEBSkIyCKdFAEqYJgoTfpvYQQegiBkF7WLNcfc84xxxxzjLWW7/t+3x3R/wkAsx1R6NvBrqEPkP9zwcZdUeDNgNGvhIYv2iUwWQBjbeR1WmDjgNntQvvZLnBAAH1s1BvFvRbYDTkrMmcduywTQH37eJ8S19EQhqDaM4HhOrt8xL9nUfZph8J+EA9MdxFZfpxNXuHf3SD77BJWcTNgfILA8BubVJO4dxBs2wqFPQyY3yCwzIr2CH3EvXX22SWsmcB+ybPiwin2gBPc"
Data "m2qb2oqotnjZAGpkiCslxB5rudfXNstR0OdLgS1fVISFH9ljPPda2qVaoaAyEsGmI8V1K9AWXXiXH2uXH1DQr4BtFwkLe9mikcq5W4E2qZgrqPfAvn5/C+tfLzuEP+XcGYdNpqCYF4KdK94RFfawg9c5zv0M9gxPF9M+L1tBq3xR7bEDbOLcDJtMRSGnRILNB4sKW9jhC86NsEeph0LKqw22ny2q7XYYwrlW9hiOQu4KHNwsqMKqNmjGt4IqtihxTUhjgYelL4kJv7dBhSyupZe2xXAU8UrgY+0sMRVUZc/vGtfOetkh4JqITpTgBPRQhITT2YNdXNsFdnwdBXw/Crg5QUxp5dibxbW5tjgooLzGwNH1QsLJ7A3h2jt2eA0FPAh4GnhWSHeDmXuRa6/Z4ZCAvga+xj4SEQ5jLj6fY1J1GzRD8W4F3raTRXQ1gLWAWxxLK2ODX8RzJpA78I6IcCBr8CfHLvmw11ARzoME4PBCER1g7juObQf2N6FopfbAY++/BISvsvYRx+awV9UpnA+Az2E3BfQHa69y7CP25qJoFwKv6+WLR6rPWPUifr3EXFy2aHYBv7uLB39mrOQDbikNmZuHgj1fmmMwSTxFldiCI9x6HsFaZKZgniUB1zcIB+cw9iO3LvuyNgbFKncDvgf8K5ysWLZGc+tPYDz0nmA+Bd5HPxANfsVWd24tZW0MinUp8L+VLJo7pZiqrfBqJGOh98Syx1cA8KZo8BOmyjzmVXfGhqBQkyNBiHNEc9OfJcdpTql12PI5K5TspiBG7z2Cwb4swUZOZUSw1Q+F2hdEGXpNMGd8WJrIqev+TPmeFcoEEGedPLHgyyx159ReYLoDivRHEGlnwexmqY7Ep8Vs7RHJgUChwBixYBuGIjL5NJaptijQuxVAsD+J5TeGvC/yqQtTfwikuCWItsQxoRTUYAd+45JUl6UGKNABIN7y90SCKxiayaXciiytEMhUEHFzSSS5FdkZyKWbJRiq"
Data "WSSOjSDmQSLBL9hpxKWDwPBPKMzTgYKCr0TyJJKZyGc8WsVQfIEwMiqDsLcIBD9ixucij8YxNA1FqbQBcQecEcj1QFZgN4/6sxOZIYxhIPJKT8WBI5iZy6Mm7ExHUX4LYm8vieMEM8M5lFWBmeB7otgJon9PHNiZldYcSgli5h0U5I0w4cECcRxxMBKTy5+DwGrgTUFkVQMXcJcwsAUj/jf48yMz76IYlY7gCobdEMavjMBuRlRVRVRVNiaz4nVBECPBNUzKFIXSmJF5DChSsVRcVCzLziKnVFQsq1b1ZqULinEZuIpdZUHgMkbet0iVJElWFDRWFUWRJUm2pDErR8VwyMdlgDGiyElg4yVrFFlFqqoiq/SelWekCwoxpRy4kEsFgfPZqFxAT5YkBelLkkLrhi8jO4SQVR9cSd9DgngUxkTwHUqqJClorSpLTpnKbmCziSICtRe4luWTxYBjmYADNFTJKavIoiLJFL5nZAuK8HNwNZtkieF+GBNLzamSpCKziiSrZsaw0UQVwUZwPfuKAYcx8ZEJVXLKCjKtSE6ZrDMbP6AAj/nzJGgmJ2CCGM75svAKkSrLKtpQkRTVSGnAREKOAFJjgKMNLiIvYIMQcAALlQoNVNkpKWhTRXIqes8jmFiE/C9sCRwdU4j8CDoqhH9YCLqjo0iSgraWnbKKiJd9WYjLFcAI4Gf074iInwZwAhLuiADbMwB/oyJLkoRWy+mPs61BVCSngnuAxc+Q/7OAnx0fou6RypyAloUi+IOFdSiraHHRswGN6oWFxrzQ8BdJsgARFfy9eoh1YQ/49ytw03cOGj/tywkYIAJnLav8q20rQKuVDbHRYBgU0/iOJYioPpgdaNV45P7JktyocRiJlwfxASYLAFdbEzPzVhFanJv8bqIPkJdd/KTAEkS88VGIJcF3uZdeBXj5Rg6aPNeUD7BeAEVV6fnW2VuAVqf/GesPFEMT/0otsgTx4dcxFgxC3jtfA06Grkfz"
Data "RR/xIegk/3AGrdKjb0po8dOTY4N9gLK3V+9LsiWIeWe6B1LyvcC9D4GTra8i1Q1leQAVH/HvaQUaCd2+f4pW398VA6Te4ZtPHjvW3GGgffXfZ5Yg4t0vO0TQGIS8nwt89J6oIOU77XkATYu4hxPNRXxZhFan/jUnEIjDNz1DRCw4EEsCkPjbPwWWIGLGkFLmjvFunzcfYv9C+spnPIBB/EsOIkrsM+toFlqcd2JZBSD1CXrtVCYaZl3qEuBnBACtN1+1BvHxllFtg4heRM5fjQQu9k1DS3dEcQBmcA/fN4p9c3keWn5i52tAHBK/KUNB4qL0PZVKEAD4fLvnqSXa84MiCf7kXGZ94KH/QrT6cRcOwHbuXfbTKTMkHS1/snu8N5CGxU17WIwUi2+9XbG0EQA0W3feIsRbI1v76rRHzr8OPEw6hgzO8LJf8EXeYW+Aqu+vfIRWP9rwQ1Ugja706fMCpJ77ZHCVUkYAXpO2ZFqDiPv7lASADZwbCTx8Kx+ZPFTddpCQzrujwZ8UouWrv24KxJHNr6HlPyeEGQHAK99ssgjx0vuV6xbz7SfgYJnVyOrzfraD9kVcU+WiO2h17vcDgTiqztd5yKLzXs8aBADQadJ5axDzU1SFZ/sDOdD8JjK80N9u8C7HZKekoNU/jakLxJU7HEV21cmtgwgAIj/ZZw2iKjllbt2uCPafWIxMn6pvN5jDJ1WRnApanTu9GxCHNZuQh4yf7lmTAKDUoLm5liCiIkkqlwoage0r/I6s5w+3G/zGH1VxSrKKVi99py4Qtx9wFO2YP75XSSMAqPfOz9YgKrJTUlXuDAHbd3uMNlwZbLPQ05xRJUlBy/d27+IDpNFDZsto250jmhIABLw+4LoliKjKTpkzU8Hu3rPQnpda2AuqPeKIqjhltDxvXLsgIE0aNuM+2nzdW22NAKD8a/OtQURVkhSVHxvA7jUPo12do+wFL0q8UCVJUdHqFS/VAdKoL6feRh7mzZoU"
Data "agQAzbtfsAZRlSWJF6dD7DYoC228qYyt4C0uqIoko9VFu5olBQBpg7EnkJ8HPmpAAFCu2qg8SxBRlSRF5UB6NbB3yBK0983mtoKv7adIkqyixY/7V/QF0hJTFz1BvqYvHkMAAOU7XZEtQVRlp6zaTWkP9m54Ge0uTbaV12/2UhVJUtFaJeNk03AgrrP0APL475nhBAAh8V9mW4KIqiQr9voI7P1uAXJwd5SNoNRF+6iy5JTR4uK7nUICgNQxZeUz5PWN5YMJABxh/a/kWYKoSk5ZUW2zAGxdbjPy8f7LNoLEpzaRJUlW0Vo17Z+qIUDcYe9h5Lr697qyRgDgGzEvLd8KRFRlSVLssdvXVq1SkJfqZB/7QBuJPVWWJVlFizNPvxrkC6Tl5h7LRf7f/udVhxGAd4kGx59bgoiqLMkqezfKgZ0/lZCjBxPsAyNYU2RJVtHigtRvwoDUN+izY2koSOXy3gZePnoA4AibevuJJYiqLEmyylZuQ7Bxxd3I1yfd7APzWFJlWVbR6nP/tPAG4s9T76NQc5L3RxoBgHfl3dcsQURVkRSmuoGNOz5E7s7ysQ3sYEeRZBUtvrN9KBD7J+67oKJ400508fU1AAD/SX8/sgQRZUllZwzY1/EF8vhggm1CzrEiKWixc//mKCAOHfHwKQra+XBDOAEA1Nlz1hpEWWFlFdg3Zi/y+dkgu0DVe0yokorWnv6hDxCXTNqcpaDIc/+uE0IA4DNlZbolqEhsHA22T68M5PaSAJtAqyIGVAktzf11QiiQlo0bkSah8IszRseUMQKA+kuPW4GqpDLwIAbs6jsXeX6qpk1goHWqjFZuXdAJiCNfOKSgi6j83bAsAYDfpEX36SFKqmVSW7Br5SPI9+xBNoGplklI/9LKN4HUUb3ughx0KR+PfiHOCADip2xXqKFk2VCw69Bs5P7yUvaAjRbJKq2i7yaUAdKSzb9BV/TZ4PoEANBl1m1aqmTRV2DTwOUowssN7RF0"
Data "2hJFRroHP+0ApN51e11Gl/XXNlUJAKq+NSufCiqKJdvAprXOohgL3rUFxKRZ4VRpPJzSLxBIG3ZZga5t7ujOIUYAUG/EHzRQVi24VNYmQ3NQmGtK2gGaFVkgofmv+jYCUp+2Ix+hC7yuVwIBQLk+31JQJXqZ1cCWgctRpJcb2wGG0FNlM+cHNwbi+v02oKv8cOxLBADQqNUBM2hBV7BlwzMoVulTO8BMapJK9lPr0kD8waQ0dKXVORNiCACCOxw0Iau0RoItPyhC4f5WzgawmZYTiX8A4oSpm9D1vjSlBQFA+CoyRaK0AuwYugFFnNLKBgEH6Kgy0Tkfgtjp6+6ia57/4/QqRuBYTYSUDgTaock1FLP0KXsQk0JFUYjWg37YlLWX0ZW/s25MoB4kFlt2Nxps+EERCntLJHPQNJ+GpJLkVdd8sODbS+j6/7voVZ3Qa0SySqGoNbAfuh5F/rAjc9CLRhGS5kQBQFA6uokFe4cCAAwkUiQKg4D9JtdQ8F84WIMJFArJogEg5LG7gLhBU0chkYvNTQX2PyhC4e+NZg1+MiepRJEA4L/VfVilSZIt2QzMh65HV/BhR9a8DpiSFRL8EgCgdJp7UUux4lIYc02uoov4hYMtKJtsRpWJznsBQGy+2/S0DrD+QRG6jPsqsQV1M02gRHQ3SJPnNnUCxiM2oiv5tBdb0EMxUaySpAa6VeOB8bap6GLO8WUKxpkodNuWA+PjZXQ5D1diCuZ6BI6UYCt8O7qiT3sy5bPTA5AaB0y3TUUXdUEQQ1D2ittX2AKYHi+jy3qmFkNQ7bm7NwJYjtiGrmzOUIbgZTdvEbDcNhVd3OWB7MB7bt0uYHmcjC7vmVrswBw37kZZhsK3oSucM5Qd2Oq25dUHdtumoou8NpSZUkfdtT7A7jgZXeZrTViB+Pvu2RRgtuw2dKWLPmAFmjndsc3AbOOr6GKvD2UEerhhl0oy834hutxXmzACn7tbSlZNYLTUOnTFi8Yz"
Data "AmvdK7WoAzDa+Cq66Nsj2PDei27VcGD0/UJ02VPbMgHlD6IblRPJRsl16MrL45mALkR33J3sKCaSzqCLvz2chfZEtwI8AIOz0eW/14mBLkR/g9sXsBTdwuleln1Gon7g9tU8jW7iXzFWfU6SHe7uDc5GtzGtEzs50e5dwFJ0K7/294gkHEY381hVD0i3J+h2ZvbxdPjMQrd0gZ9HI+Eguqmn6nowXk5HtzVvmMdisoru7Iogj0TU7+jmXmrm5mWVp9E8Bd3e4pEUxrpTal0Ko4rRHf45zEREs13uFO55s1YIWegmdJNvNDPwSuz0zdFMJHaDEKW7W0c1K2dQ9wK6zdJEAPBL7HG0EE27RbpP17SJBIC38tCd/qXxZ9cLkab7hIjPD/RYgm60IslI3a3SypKsukWqLMsqegxQVWRZdntkSVJUtNL9QkRVliTFnVFkWUWL3TJEVGVZcVNUWZLR+tyK7kgdZFGVJNkdkSQFWcyP1FR0M0r9wQKiKkuyu6FICjJ4Z9/yDxyaGsXuBZSe9tUv/xRbhoiKpLoTqiyj5ceX/zQ+EQxfQzdD95XZP/2UZhWqsuI+KLKK1l6dNvHTICB2T7T1vpiwLN8SREVW3QRZRivzls15MwpMuy/aZqMX7LACVUlxB1RZQfrXR49uBlTdGwDw7jdqpkwNUZZdP0VSkfbFj3pUB9ruRnC7Vma0L/X6Jp8WKpKrp8hI+d6HQyPAfODgd3u5Gys1tRG/HdzBFAA0Hj6bEqqSa6fISHdjx1pAsfWEnYhZZd2MDZpaCiIWLvow1hQAtO19kwqqsiunSkgzZ3xrHzAfNHyJhIiYW9HNOOcwQsSUSZ3MAUR2WU8DVcmFk1UKT/onAMVGc/5G/ZxoN+OCFxGisuLLAFMAUG82BVQUl01W0HTh0PJAsezs22js7iDi/rcogHfiSnMoqa6ahGaLp8YCRd+ZN5DUDULc38ccgG+DfaYU2UWTFTP/VgGab59FcrcIi/bU"
Data "NAfg6JNtAmXVNXOiyRW+QHOqjFRecXMQU9tTAKh63QRKLpkqmZgJVNegab333B4sHE4DypwyocqumKyQfQJUVyGloLvuD8p9aEDIPjKUVBdMUolmA9U5SCv4vhuE+S/RgNLnyRTZFUPSBwFUpiG9e+4QFjWkAZ3IVBdMlYmO+1DZ4uZhTyqNi4lQcr1khURtCjS9zrt7k6jAHBMqv67yqpgIX6VzkUpeRTdqCp3xJiROqX/09ONVEYm68UwJGrCfSmYZN+o9Kq2R3Onk0rPvGwDAbf7hoFoOKuuojAN3pA5S7kCl6/0fVCKJQ1fHlgdt8NBDKu/OAN3Wj8z98Aq4JSEL6WwNpzL0hReQyMkb+a/XA4Cw0crnIoIXnpvY2hn03Q6AHqco7A0Eyt049nxpIzAbM+4Wz07Tgk5FJPL4kuC+QLmZpv4NB9pdySSeXPs0CmgG9Plb5tZFH1rQLsvoQGsgdEcAOt4i+7MsiKV4d0d/oF5n2RNOZUVRgwYn9X4MB3cHYraTzA0D+p159GRBbbC2/KirXMq2ACL7PUHEb3zB/YESPxv82cwXKLZurPcWfy5+EAHW+7/2m8StwAkzws0BRM3Ar8GkuwIBWzXJLwYAxRdWKrP0viZz2k/e0cUbGK0x7xGnyubhsQkUAJIC3CQIOYBPR0QBxfjl9xG/1JvBlceLkoDlMu+f41KZJ4h4cKK/OfPuC0S0CAeKSUtvI3Lp4kflgHXflzcWcgrx1OZaVoU8dh8umaE6Yucj1P2CM87fX/UDW1aZeY9TiPdPfmqNY5X7cAgsjlh/phANv+VKxry6YN+Sw49yChGP/jnGix7AsId3HroBzjvpX1gSuW7PLSTdw5ELH5cDmzdfncspRLxxfnCIFy0ICgyafvbYdReu6PSJkx39grypBYR/d/kRmvyDhqzYoWBrZx/gYMKkVF4hYvqF2aV9/ano+763ddf1ey6XfPP85l9eAPpe/j61dyVnonkqkspe2jfV"
Data "gZdBPf5WbCCzgYiPb9wZVjrCi5LWp9zmQ/v3P3aVLv+9/9gEhzfQ942IWHvnRj5SpYOsnx4RBlxt+GMmc4rMCiKqmc+Pt00IDKakH7t8zepVKa7NrpWrN4z1Bgt9g0KrfHTjeTZSp6HKbBX/+ooDuFvx05uMIUu6+XfSZlaoGO2gpZs4beqUmTvOPpJci+IH/y6fPHXacLA0OLZC0j8PHspoKQ2ZqYz5VYDPJbr8LjHlZE2bn5v3T+uGjSODael7h9ZsOfSdxT/fEJ56/IdlYwc1rRbiAEtLVW5Sb9id/FwnWk7DydD5UWWB47WWPLZGVaSiQkNnpmoDw8zkQVUqVapSgpZx6dHjxr/RZezkXzefuZVaVCyGYikt+fzmLV+M7fvxuAl9wOqIKpUS687OyEdWaeTlFRUaFsuKSs+5+zU/4HyZd85QUySnrKhIKKF9ELG4qAi/f6FVq1axPvRIvfyDqlRu2afHhHmzNh8+cPxxupMnz9Izbu4/tG/unJl9e79WpVoZPx9gsGTNNq1avnRRKSpUkWEaioKEqiw7JZVKxsLaIEJHhy3F5lTJKcsq0rcDYcHv/QcObJQUZ43psNK1m7b+eNXqvYhZ89atXbt29cErl3QvPinIN9RR8/IJCzIv6V7+bfXaVXsRn21YN2Ng06blS5cJBIZr1nhpcP/3kyW0o8F0EvOKLDllM5c/jARhVpt+j0x2SgpaaytdFdMmd375lVc6vOjFBGHr11uCvre+V0R8nG5sbI/pX04f3TgmjjTKWx8AIKBz1yrAdPSrr7zyyksDflJktK/BIiu0ilNSjeSdXX1AqKFDThjJkoKWZ5W3G+nat0aMeKdDg5qMiNC/UYN+74wY/tFZ5KCe47hViKosqZr0xbVBwO3WPUdExakgg4XV+GFYtOyrr7/o8frrPeuJqmP317u+8c3MafuQo3p1FOsQVUlSLowvB4KuMPKsoiCbL3OHMO37kdpRH7SrI4ASzbqOHjly"
Data "5MiPP9uGPNZriIw+fAnE7b8JGc2vxC9S58Z5CxYsWLDoq/79+w/o5cOLuMH9+/d7a8HCBQsWLJh3DPnOGOaPFFbTFGQ1q7wIzB7YNmPC5+anvALgoOIA8H9/0ufmxy/blowC1atawAriRi8xtXyCzGZHiYd29qkzZ/9d9cOPJpf/du7MmQsofj34kR3cGymioYXoerm2BtMYwtv1xDMYWfaozGAJ02qI5o1iSgWFRQ+vXL3yoKiwQPIAFRYW5l6/evXKs6LCQjp4LkwsA5Hms0e3hsckVArz9vUuXSkhrs6Ox489OXmPbr8fk5AY6+fj4xOVmBAzLfWRRAGPB4nkhVwKaT+WK1kCTJYMHv3QU5N3pklQAJgMCOpwvsgcrhNInWdo+uHCIKDrPzYLEXMqeFC+1uyvAZSbXXhuCj8SRuB5NFs4ww/oV72B+LycB2UUIs4G+o6qh00VNxHFfDR7uwNYGn4OF4EHpbWMk8Ha+WbwXLAYWqLZ3yPB4ipjwJMCHSZ5WwQDU03gYiE49pqZDsQ+IcFB5gg9JFRDgkOIoOolE9hBBC+hyc+AMCKuw+FH9+++XynWz4MUEd9mQ9q9x7NrxvgZQdRlEydFsJpM/QqMfTveLkLdIumnhhEeolpdHxairuxckmAENdPIsB//miF5MhjHrkLyK11LeoCSvkbyZz2NYICJZB/eeW0jy2lv9Go6mj78oo+Hp/xYJ5peEmQAC8mwE+9eRPK3wfAlCWnOK+XRaXcFaf5iFHyR7DDvPiNL9Teomot0j3Tx3JT9VkW6XxrAALKM0nxzHCDrDIY/IvVPPTVVjyLtvCYG3r8SYT++NUDi9NIGb6OF0zwzNa8h/as19eBNsoveXBtGNhj0yxZYgT/4eWDaPUArlxhEHycqiGfHUbZSy8HjFrG1nCg30mA0WruljMflrQy09EZVPfiSCDtZV6JszZcHTlzy15mMfETEiFCGSt4mSi2rF1VsER4p5WEZoqLFKw16"
Data "kc2m51+h6ktvTl7/R/JjGYkz7p3dPO+dLvWjghl4FYnbgK5jEVq+L9ij0qMYrX7QTg92EP1jLii8fscRs9ecuJZTiJY+u3do7Yyhr1Wr4GvBJCIlSS8k2zpsoFc63SPyK1o/2+Arov0GXgFxDV4fNWvn/tQMZLr4+fUDa8YNa1m9jA+F34kyyujNUhior1cpzyOyloFdBh8S3Swf2bTzyPmbztzKV9DOhRnn9ywa269JlWCHUVga0UFfHe8UZKc5ekJKn2dA6aLXn6j44XPkatG9E9u+mdC9dUwYVJGIOoFuSCpDzTwiryOLP+jBTySqgnzOfXRmbxFRO70V6IH7w0dvNlERpxBRVUjyY3Ucp1lQ63pSujKBo/TmEBXzq4goTy/kEQvYzANUeJHscxpOMTjjdaKeEMkPaG3yAKXtI5tKQxLD/mCdvUj8/G1a5x2en60LyM6W1JlLJIthBGgdF8mkl1IonQHPz5BZZNhbZw4JKvxyqiTv6Z0lw1d/8Fh1mG3ifZ3KaUKQkLSNDph5ZY6nSq4018QiHThPonJLLSJqouN72cxiTxVGzzGxQG+LEAqJmupEZJnoXDXZQzUTNpmYT4HfVNo4TXSD37nz6A9XrOBv/rwAx00s0NtGonILnUSNdXaiyU6wgwuFC7u+0kH/tbqBHTt2MHy575JixVXZPqpjB+NXmwZ36NhBv+Ooc3xoFXPfxI2yGq/LQpBUks50FsHn9lvav3tlsLBGUqch/Te5Fnc/HjCocZI30C/TfOCHj22XnTAKzbbS1HwqhCKF5B2dHWYySgZepXKamWtdWjUDFh2N2rZu/ZsqC8+ZOaJF67aRwGJ8u+bfSLb6AD4x1UIzD0kVMewOoPKoFGyict6bidz3k8oCyyWq1Ol+UGQ5k9tWjgGmE1vutFE3WnOJZDE446lkhMNPVDLLM5A1IAFsWKJOw57p+ZJw8qSNDZpWBBsG1N2i2KSoJq05JKokhvxYKtgQqj6lkV3B"
Data "suJ+EWDbqIq1/ikUiZIxKiouEOwaErfLHl8DjLLOKYa8GDqNAA5TibJKfh3s7RPfaE9OvhCy0t+vHgb29jtsi04A35lqJajCyprdNHba4Scw9PHz9Xr/yD90D2yN9fLz86MDAF7h1Y/e5V3WnfFhpYG2j5+fr+PtI//QPbS8rI+fnwHUl6zqRaU1wGYzt8PMFYsBX9V8Z6o+wHs07oVYlN1RL3HtpRvXbypIPf3a9es3D2zuHUgFALz9RtzK4Zf6ZGclH6AcUm769ss3rl+/ISP1x9eu3zz8rpcOfG9VPxo/AsAvZlaBuSJBvKaJfGbmFQCf6xRwqUWzASBwypljT5HRe8eOnTjSzC8wwAwA+MXtSOZTxpUBwWDeERQQPPPM8aN3niOjl4//meQLEPbMmqhrNN4DaJVrZp7ObKJCfslkHTRwzsyV0gB/0MAhluS1hYSdj5H1gtQ7t7c2iCprAgAcn5yWufNgR3Uw7R8dOfzc3duPkPXc1GEhsNcS/7+QYnYjgAFodoHORiInv1SZaJPGcdZMYQzA+wU08utZ8XPUgSK0aXHu44vDS5UKJgKAAadzuHLz13Ag9woNqbwlOScH7fp03iuyBb6/I81FADDT1CJNX5VEUfiFEtGjYCo50QBwmgYmR1qQl4P2Tn98rUV8WSKAl/8q4Mb1xYFAXjHmu2cPC9DemaoF45DqWwAwy9RUzcdI6pQFkRlNJS8GADZTwX9D6fFQKb4/oGoICUCPI3x4+F0QkPqVb7Ixvwi5/QfAW0g1tToAfGWqn+Y9omKeORUSrKe5aga7AUD4Eyr4l19jfmmd11+pHkIA8MZf9stcFQOkCXU25CHX98ArTjoTAaDUX6a6ab4VRbFMotYBAPhMMnPRD8BxkQ5uaiRzTbupXTQBwOhkm/3SCEgbDHmGvN/aLA/pjgOAd9DsLi/NBiInzySFRKmp8X9oJjcOALrn08EfnnIP8f7ARAKIW2uns8OB0P+FWSjA328i"
Data "3aNVAWC4qXGgXU0kIcdVmQRHakqlmVGqAwBcpyTIp28mGQEMOG4XZV4cGPu8vBZFPg4AHDNNfa6pkCIKlIieRwCA11kz2FczqFhgiI/eqWgE5ZbY43JvMPbuvhKFfqw8ALyIpidqBiKpKvNNJckqDwDQ1VRqEAB4pQoNMeX9UgYAHe/b4PswMG6+CQX/OQDACFP7IzTTiWSFa0UKyfMITak0M9nlAABeyhEb4q4uRlDvb9acn/qAYfhn2Sj4HRGaxaaWg3YaUTHfilWS3Aoan6tmcJoGetsj8yo/EBeHG0DQRLZutgTjjqeRn8V77HGgJABAnSJTkyhIKtdkhQRHarwvmErRgaH2GK5wBM/2MQAY6GToUCIYhi9QkKM7p9ri79Kg7Ydmk6M0FS+TIddVmSjVHwCgSb6Z3AE60M8OBXG7eILqHCNo9ZyZnwLB8IVzyNWX5tjh7zDQlttuaglohyOpKvMNJaLcOE1ophk8pgddC9krjKnwhCeIu+MNoFU2I7/6gOF7T5GrC2CWDbYFgG5rND1VZyiRxD2VxJmggXdNpUfrQZMH7CXCIr5gSnsDaJLBxIYA0PdbhXx1NoFB7C32B92gTaaOheqMI1M4Jysk+KVOgmwGtxhA+OeFjBVVAscWvmDhBwbQOJuBNWAYcQD5KvcGGMjamWZeoJ+EpjeCNjGZDDmvykSXvTVB503J7xkAVPitkKnMKICy9/mCOMMAXpIs2+ZtUOk6cnYqMPewvx8YBh80N1GnM4oEJaKMMhqoJ5nBIwQAVfakZevJinVXfQDgFd7glwbwoVX7/EE/7gZydp8XI6qelHn97RJA+CKaPg66nxKpMvecKsmTkjphKaZwAglA6YjJu6/fvPLLwBzrrvkCACzgDX5l4PObNVmRoB99GTn7pB4w8vPn/yYnn/ildVk/IC1/29yHepOJZIV7skKCP+jAK+ay6hFp/fx9oUKBdck6sIA3+JEelLthyVTQL3MZOVvQBVhZ"
Data "AuDvD2Z9/kLTR0C3dhqRpHJPlYlueOtUyDeFh73NaOMZ2Ar6G3iDH+pB5fsWzAH9oL+Qs/m9QXcIA8uAZic0P0mvP5Ih/yWilBI6XpvM4Wp7tDTw3c4b7KsHH9I77aPncwA5qwwF/bYFtmiYbe4K6A8hUmUBOFUStY0OxFPAebZ40QACdvLmaphewgVqTUF/InI2rz8YH7BDYiqaH6lX+wmRLAJZIcHDeoE/UsCFgTa4HGwAXms4g+t9dKBNMaV1oF+/iDOZL4Px+2iDxg/R/H1fvaZILKEAVYnoQYAONKKBe6uxh2ONwGcVZ3CWHiyh1FAv4gryNb0jGFd5xp7/kCKkOAX0BxGpsgjQSZTXQi/4exrofNNBFniLAbmjEcA8zuAgva/obPLRcRxHvj5oCMbBvyNzUb8hzUdBehUziWRFCJJCgqf0oAYVxOUNibwvMYDFvQlgfBZfVunFH6byAug2LOTLn1XBOHQHshb++m2kus+h1xKJJVUIqkx01iDgOzqI4/1JLrOAUn8CqLuVE1fzNDhSB1bTUGrrnULt1Sd8KBzrA8YV9yBrLS8i3bzKoOs9hkiVUIxOoqKuetCaFr7EGuKskkZQYkIxB46PeYS6+0N01tFQ6+p0zNeRN35RxIFDHYCw3SVk7hhSvgj69ZFYkQUhKyS40yB0I52skeUIvC4xgtvKGwG0O2i3y707nETD96zyvoT6ysRm8203IQII++cie83W0inqaVCTTFIFocpEKaX0oDeVk/WBtOQdVvBMOwII+8ZWKe8EN7yPxhOtKpVmgLjYu8VyW13qAKSTkFki8J5C5aZDz2cqkSqjKJ1EOMWgwiMKhyKAOKGQGSycHmoE0Ha9ba4NLA8fZiPhZ1aVfEiAuytDq2m2eTYsAggbb0R7ALxHoyfoRxUSyeKQVKIDBjDXXEZdII8vYAfxYAsCCGy43Q7qnFblIXQFEjOFKf0Aavc+b4esAZWAtO99ZPh7E/C9uZxyBrUV"
Data "IgmFqcpEj3sZ9DQ3GEjrf90sminM/pwAIKD5ataSX60LADX+RfsgTgaAsJZfoczWs35VgTTiO2R6iffUD0JJvI+buhWq51iKpKpA0EmEmwxgvZlpYBjY2Qsm4DcRbCHurEgAEFJ1WLrCSvb51tVjAQA6paKtcHUgAPjVrPLl80JWCnfXSwTiwbeR7cVlnj6pC1VfMoBKaWbag36iTKTIApFVon+MPjBxIUCv9Pc3LznAq5xvYApjmPIBCQCE1e6fXOy0SCosXNSgfDBoA3/IQZvhha6gW6Zy52vOQovUAufWFnF+QJz4ezEyvgzCggF6yf/01oM3TGRHGTRDYlkViCoRSQMM3jAxEXQ/uIV4BrTRWawhHqxBBAAlE6v8/PTRo4fFNDIePsrYXj2hIhh2uIrm2cPinwI0ABBSqeKwtEePHuTQePrwUdr9rjEJXmByUhoyvwy0XRGlnfE63pfITvnpBZ4kUiUUqZMINxrAj0QH/TThuxGN4gvYw0fL/MgAwDu0VKmQun9eOHfuTEpeTk7uk/T822fOnetdpmSpUB8wLrMpD3mAeGOInrZUqVIh0Ssunz3/LDcjJycnN/P82XPnrkwIK1mqVAiYbnMebUiA+PhdDbxCVFQL9MtmEymyUBSF6EG8wVyi8QAAiVfQZog3P/IyYehwOCC4YnR0dHi5mGBwOIDce8xdpGoLVPbVNNJ3OLwiK4ZXiI6OLu/lcDgcQDVhRy7aDHG2JuQxSV5FPccGJJZQqKpEhEsNxpKc9wWAxNtoP8TUMYE0LPX99C5Stgdizl/xZCxW/icT7WkClwOA9+8kxfF6gfeJFMGgk2y9QR+SHwCgwnXkAmLGxwG+7PgNfKAgXxDzNpX3Zsc39o98tKsZ/BYAKuQRXCytV7mISFIFo8hE+K5ek3yCQQAwBXmB+PB84zAm/CLmPUQL7YOYdbp5KBMlyn125xna15TyCkBYMsFA0PXZi8ROFK2kEn2mB1uNTgBAW+QI"
Data "YnHWhEpBFvkntjubh5baCVF+NqVGuFWxL1/MRVubwgMA0IGgsV5IOpEiC0dRiBYbbDHaBBB+n+AcDxBRSulbMSbOl05AXIUXzhSj1fZCRPX5jOjYKEoRcRWrrypCu5vDEQC1VKOmenGZRE4UrioRHfDS+81oJ0AdleAAJxAxL0+aX69p9dDSYUEGYaE1mjZuuNaZq6D1tkPEgoLH/Ro0bVAmLMggrHRoRONGL98qypXQ/hQOAMQXmfoTiSXxoJMIu5vJ7AHwMxL25Yd+YdrjJzfe7N6zZ8+u3zxLK0JmeaCvPsm4PLR7z549uy54+vjxU+QmhbvxAMvNOC4QyYqAFIWon5ljAIkKgVqHN7blB7cp4FqAl02dJZJQRBLRR2b+BeiHJHU9NUfKQntLCoVURLTIzD4ol0mCrTw1OANi81yZBWaWQdksou0em58hNt+VWWQiuxF8gMTnHZ6a6xWiclyZ8SZSff3vkp0BTw1+D5+7Mn30ftW761e+wEO0CpoaNHERVImov07cHb17AZ+gh2gNNDFo7iIoClFfnX6ofzg0w1P0tF59g0l6F0QnqyTnSur0Mdge8NhThJOSDLJiNHCASBKRhKS/gW5Pgx0l0j1Ga2sbFMTqtCCSVfGoTqIdeu8Z7HwDPUb/tDDI1wtNI1EU8chFRL/qzTc4luI5ktfkmyj5kER1CqiYaJLeXIN3TnqOcEKKiVJkheLBIqLPzMx85kHakupK5D6ViSabMX/B4cEplCxApyiUgpSzmxaO7No8up1Kova2aiV4cIyNnhFJ3Mt+cHTX7DGvN4oL9ALdd5D0d9CfTa27J6UHtbyKOjCLSOZWburZX5a817thbAiYXUL0vcF6Wmo9T0rFa7SkWnoVCknUnGK+qPl3Tu6YPbZTs+iSQHsh0Q96byD1+p4UWEsL39JLIMI3K738ztRNf6VkKDbLenBi68IP+tRLDHSAxT/T+MgztJHazQCdSkVEXUC3RETtHiPm/3w8"
Data "9TljSkHK2V8XjurarEIoMBqYQvSj3oeeoUnUHoTohD0k6qdnHBLZpOPIWVsupBYy8MucT7o1jA/0ArarFRMt9Sh9RO1ukI5PMtFsM4bewQlNu4/75rdD9zMtAHsORtJLkR6lj6k9K68DM4kOUiIMiWrY9d0F608n5yqc+JFoD3jEsJ5eDYkkM8oi48DoRh3e+WLTX7czFJttJvrT4APPllpHr0wGCTZmxDggIum1N75dduD884c2+ZVoh8H79Bp4lMqSNWDM2DuitD28LxDNNJhLLTfes/SUqI1NbBubS/SFXvnL1O4He4Zq65XLJBoplp5IejdS73Wk/qCkRwh/0Ct9k2iTWL4m2gL6nek98hCd1YMXFJLUEKHMIlpn8Bq9K4EeldH0rvrrVZVI8mKEtd6gP70B4FHpSy+7vF4NotxooXxNZTo1pb5nBX6h9tygpkxUUShriDYZTKOWH+thmWtZfC4JdhCJ93miyZYVxHtY5lsWcJdoskgSC0huB3ravPcQ7RJJPyQ9BJ6mRZZBe6JHYQJ5n+iw0RfU5EQPyyjrXiRSagnkXTrzqG0N9rAMoBdh8BKRLLqyt6k1AQ9LzCVacn2Dl12BowYNkHozV6lUmqsAW2lhW4MqBYJ6h2iLQT2VWguXYaxVfpdchu+p9TYonyWoUURzLMuv5DK8ZhXsdxnGU7vsp1chW1ArieZb9iTMFdg5pMvr3ctZ1rxH115fpbsCn1FLKSG4VURzLRsHwkv7sLsvEFqhW+ONleIrd4xWsr/rIDW1rIXongyqDuSWAfi0XSE6WOr6pPhbJVUV3PpKYJYBAEfvZ4L7idbtEoJbSXKrhBFSLhLcaB9goo4ZgAZ3xPYVrVO+gltFkuxvUFul9DYIbThQZATqpwvN/yilTiC0xksek2SWN4B1lNoKbS2Q+n25fOmSfadOPKWBl0/+u3bJ0hXtSKBFocjgDzp5cXQqi6Fkv30KFpNgK6OpdJ7XEFlqOMHAvWeR"
Data "wZw/10YawftCm0zneQQVHBksgMpf3UNELCSaazSNzkgQWWcw7HZKQVYfrQw1gP0iC7pOpzwVFW9Pi+NbQNftBahLaTqdl0V2O8pggYos32lt8KnIYAs7ShFi7rpW/IoZl4zGZD8aTaZyM05kb4L+JmQ8p5Oe70mRTVZpZEcZRJlCxMPDyvDI8dKGbCQlO2LUg0o3EFkTvcXIfF5rHVgrpqrfBAIAHKeRHGAQnUMB8f6sKryJeO8kmiQ7bNTwAYVbDTQDvheTkqSzAm2Y00BntZh6YTXNxyqFd8CwDVJBLNjc3osj9b/PQNNFRAeN4EMKQ0E7I1VQtTUBp+2AQ3XWiOl1bKmB6+bkykbtyCQCRDzxdigfSg05oCBFSSU57280ytylKJ0pV0W2EG15J0JozXXed5r629doGJGskCE+nFHdfjVmpCJdWSHB+UZNLphJTwLdec9LC2y1PbCW0BrrwBpTbcAw9AGRpJpBLPy1o6+d/F/dXIy0VZlogxEk5ZnoDrqDlLwKAltpk+5CG67ne9bEOodRVZkMqZ79uIxdoiZcRSsloj9KGEF/hWgi6C/FHDHJSXZqJbCuWBCnAzXOEp0oC8avqCQqJcT0ebXt0HzNc7RWUklwIgG8VWj0/E0wnI9PygkJO2nW2uNMSc1KUTlr6kG5LQSH4sC49AMklRRaiM7tr/mwVW74URWtlhWilSTw8mq9tc3BeAmeATEN0NS5b4vPAQCC/hAVvmoA8PYFnUeTSgFhdB4ZWnpxbCQ7db5NRwZVmeh6OAlAt359+/bvBITRyXhaUKs18JctRmomobBGEUDswL59+w6sCcTvIalqEeLTZfWZKN1nP9pxPpn5UYhnBIW17fOiZrK48isS0KyTS8Tk/gElLQtbcPDQX/uY3LtfJnrWwoqQfQJ7UZP0xAbLvQAg7C9x4dteVhxD4lu791n+5+EDs0OscgC73teJ8GyEBR+hwM6UAQDYaYMBAAAfosDyy1rQRyab"
Data "CGw6rGJ6BRkeLEct8qTIsJom+hFz3zk0S0SGX9Pr7UTy9ozwtOYzMjwUR2sNCu0nLwCAfcx1AwBokyY0ZyytN4uQfC2Id6UJvNmGzpuoPScsrK6JzWBsBmhno9DwcDAV37lotraAqmaZwLwt1Sh8XKTzp7jmaWA7W3fLa6o+EByeiKTw8QU0+w2I+C0ziE/+bm0ieruKugPFVVxBE3yYqTdAOwNFh8nvmQj6+iKa/tdfSLDRFGL+/j+XBnh5a6H9vptoWE9cuFoDVYsZ2gTaepki+l7ndQNUD6wIcXhrof3fe1PR/LMaIOYyN81pH6Xc1qZISNhAD4XcWgO/sCO/rKmbgiJeYQYRH6fc1qZISLUriDpx1CejzX8ybrz+p6MNPxkdrhPw9pjR4h3fRsf/nTGj2RzXCrSVPx8t4HEv6JR+c8xo43Hj9T8dTXFsJ/j/Adxv3Jj/3Ce0O43/wS858l/c/P/573/++5///j9Z/v0vbvF3xw/+537yQ/if///38/rt2zLdxmRrK9sw27JCZAmW6rRrY227sgKp26ZVq1at6bZp06ZN25b+7PlHRjRs11aM7asfR9FnPb9+YNmHLUIZ+QutPuwrjE4qWlxQkanwZu8u2X81K1NBUR4+IjzDh7+/n8DCXstwmijCbqPVuQzVHL07A0V7xGVAxPw9vfws+8M6bC+IdWhdNCNRHx93ooAPuxKIeHGwr+1SwoUwFDlRd1UmitnVQLzYy264WgTVsvlQd72EonY9EH+JtxkOFsBfyIPIpTKK2xXBtD42exbHvcnIg/5pKHKXBHGml63wdwfnGhVzoNzPKHYXBdc6bIVj+BZyAe3XKgU9ErjBYau8elxbhPYbpqCHAjc47IRnS3CsB9pvNorfdcG1tsIZ/IpPs99c9GTgFFthR25tR9vNRc8GdrXVzVKc+hBtNxc9HekJdsJ1fKqVb7tv0eOBe2yFg3nkdxjt9g56QLCvrbIqcWgG2q2F5BFJKW0n"
Data "3MOfjmi3ssnoEcFJtsLPeBOabLu16CF5VNZWhfU5sxrt1gU9Jfi2rfBCIFf6od0CrnpOznnbChfyJOGx7Sah5wQb2Qu7cGQP2i3yqSdlus1SI7nxGdpuGnpSLvjYCzfzon6R7cLSPCpKXZvhG3wIOou2ewM9Kviu3XKqc+FbtN8hD8tqu+FfPHgN7VdT8rCcsh1OsV/4HQ6MR9fyiOvzuIztnI1ttwU5cMjF+Neq0y1bt+F4qy6fTLtkXVFV2+HFEJsNRQ5EPmPi6f6148aIcXwXq7YA972nWYYd7IcL7FU9iwcdkcFtHcNBoFZt4x/Al5a9xgF83VZ/Iw8mWne5NYjVBYBTVo3iwf1wG01GLvxi2aky4HYNs2oqD/Bn+zR3csFx1qrs6uB+VSm0aAoX8C27lLyOXAh/YtVUcMOC7lg0mQ/PqthkEfIhsciivER3DP6xaCof8KCXLXoiJxoqFh0Gt2yvRaM5gePtEPmAFz3Q4gXu2XyLXuOF1NwG25AX3ax60z2bZlEHXuDlUObeR1EMds9+tqaoKjdwGWt1CoUxxD3705rHZfmB3djyPYweLe+z1pwGjjyOYuob9GyVzbBmDU9wE0utZA9XK7T2Pa7g++yUTkYP12JrlLp8yarKzEr0cNXMteZWIF/wmC8jA9Gt2yqA+Jto7RLgDE5kI+6xe7fTNzjEbHBISEgwP4PKDkxFi9tzR2rDxD50UULr1eVj/RirCu7dN32Pr3cz0Orz3kypTODlIAY+QlflU1T5iH9bJf7RwNTtFCZwmXUNipgo+EdEk5CXR12c9Ei2bvZRmcDXrQo+g0zOWSqiz7lx2MWZDGzd9ZnBxr1oi+Yhk8l+33usrgexFuh3ngncas2rKhNSO1jhsRoArIVAg3wmcIQV5e4hk1+B52oT2AA+ZSOvhgWrkcljJTxXqdG28NrDBP7jTe0NZDIvCTxWRc3BFhCfwQROoxWfwcZw8FwNB5tALzacTSn9g0xuA8/V"
Data "RLANrGYCr5WiMhGZvFfBczURbFT6GhO4iMYLMhvdwVOlTgA7wYtsYC9zweeQySXgqXrSFewFX7HxIMLUYmTySrDH6nOwm++/TOBmM68hk8424LFS14TZDOrnMoEjyCIfsjEZPFeI15vaDD5m43kNot+QyaN+Hi0sGmoz2M0EHvYieAeZzK4Kni3EqTaLTmcCPzdKymLjQ/B44RR7wSA2lJZ63keQyV/BA4ZT7AU/MoEXgnQmI5N3ozxiOMReoVeYwGWaViobncAzVtTEVtBaZQI7A5S5gUx+Bx4yvBJiK5jOxsMo+AGZvBDgMcP59vI+wgRuGIJMOluA5wxfsBXUyWUCC9kYD560ffaCd9lg85C3Rw172gt+50VmZfCsHbZZ1ENOvA0eNqW5vaAvHzaAizBVFBdf7875nlMWXLIKv7cZLOHBw0hXocncbxj9es5ze20GAfoOzbboYRmblUrmQFdwFVhOttc2EQD0sAg72gxaS7ZbCK5XiRQXCH6waKHd4Au7nS7hoWqqWnPKYTfHfns5m4KHyv+mNblxdoOkXFuNAU8VrLcGX7MdDLPT3+C5mmnRWPvBVvtkVPJgDbBoDQfK37XNG+DB6mvRVg5AD7usB09WP4su+nIAFtvjThkxDHLX+lh0058HwVdt0Rk40d2q0e7aOxbdKsEDaFVsgznAi05WrXDX5luUwgeYxN75YG5UKbboip+btksIvodYK64P3EgssAibuWchd4UAVbIZGwX8CLpt1Qb37FW0+BYvYChbfwBH4IRV2N8tO2jVTX9ewCaW0hO58r1lzh6uxVYxzECrr/pxIzKVof7AlbctQ+W78nzxd3m8qmxAy3cBN6ATO2uALy9Yh5i5ZlCN0l4+nPQKtlnG+nXr+b7u5wuFaP1KjsBCVpJDOROSygAiSg8vXebl1WJ7uYhjeBJwnpFXgTOwkQ2BukYdeQL1C5iYCdzp7XnJieEKjGPhbAB/yj3xuJwEvjh2W5dfF/gD"
Data "Gz0uczkDCZmWjQUeveRxeZE3MNiqXcAlrxMeltuB3IE11jyO5xN097DMBf6UumFJT+CU44RHRa7LIXjZiu+AV9DFo7ITGLrHDkyndz2EX7DFg6I055PfaVrOVsCx+Geek83AJ6ibS2kq8AyGeUwKavMKRtE54sc32OQpmQncgl00cqoD58pc8YycD+BYzBMKHwLvoF6WJ6SwGXAMBpnbDPyDVsUekGHANVhh5nFFEcBwz8cC4FzZFBNdQQjwtqdjpYN30JZsEQgCOj/3aKwGmryBL0guBQoDWmR4MFaDCHyOGxW3AHFA4imPxTIQAtTJNvgMRAIBSz0TRe+DIOA9vYM+YgHol+aBuNoUhAE/a7IqgWigwipPg3NaEAgkKg0Rh4B4ANoe9CRI6+qAhTyCrogbQUjgNfC0pyBvXV2wlEuw4lGkoAAcL+7Kdf+cJ8bHg8V8imgAwgKAuLHHCkV00lWQbm57Nwms/9ui9JL2sO0ai4orsgIAicPWn88WzMmVV87x+yyrp9Yu/aBLzQBg8rvLZ6y8sNVfKJ9ePm3yDPm5wxEMAYB3dPsR81bsu3BOkFe/c7iAwLLDYhCsw2KwpZdDlPA///9HGRoT7Y5XEGa0axoTutOZ4/Zm8zGL4WyzOS6o8s0x/A9+wZH/4ub/f8+d+C9u0bpbV/9zvz3B2+c/eC/4n///396lY2OoltALjo2hG+XQC42NMVneoHRsTExsSXOlY2NiYktCZGwM5WhvCIuNiYkNgZDYGLrlITg2Jia2jLng2JiY2DLgHR0TExvBTqnYmJjYshS8Y2JiYqK9ISw2JiY2BEJiY2JiQ8kcUTExMRV9IDw2xmxFfyYiYmPMVvTV842OMRntqxcYGxMTU9FBITomJibGH0JiY+iWd+gFxcaYjw0AgF1SLsW8vORf22rmKrlU85/Eadpte5CfS573/NjoQM1WKTdX/sncDik3V1kalFqYSzcvtwH86czNVebDQiWXakFamRlK"
Data "bq7zgLm5Sm6u82+on5uXW3irNDMb5NzcgsfNzU2X8nLz8hrBPmdurrIAFii5uYW3ahIlZOTn5hW/5LhYlGsyL/f6uk5WRU7592l+rsk856uauOXXcvJyifNyrs2roJmk5ObmOd8z168oLzdPHgCLlFyqBWkVNS/tuJ2Xa14ZCwDHkPqXAPATUparAsBYpHuhGgAcRETcau4IIuLPodlIvQWcQURcDWuRsrP8EkTEi16mViIinoPmiIjPw5n5A7XXQ8y8jLqt4DQi4lpYg9p7NUiqK4iIr3s/QKobSljS+RFS7QUAnbKQanoHAJiD2uwqZhLSUfsurEPKxYkA8BlSngEAR+jhMIAfaRVXAXgfaV8IBPhHs8XcIc2GUs/pNYdTmpWwmlZh5GLNOYepFZrT0EzztBwzu3VwsYnQG3ot4V/NKlilg1dKEVRzarp636ODO/0t6IuUewI0KETKhQ0AZuvgER8Tf6Du27CGVmECwEikPd2iJ1GWVM6lhlM4Vp5H2JNsLdLCAyVZwdn0YtItOIDU9xPgRLJRyEL1ApvgYHpYBWYi/dRgqwrotbAMI7l0P5KkD9LDnebSaRVWprYIafeCdmhhCwKpNUn9YuswAb5F6jOMjg8YSj5keJpmgV7qUNNv9C0B+zUXhgwlHzBLgy9Y8zP0eHOo7uCP8jTTBw7VfWNQSRMpQ4aafbMPLOMRbidIyLACl5joBp2HDTU78DsVEXE4Lb+rmpQPBw81+cYbETBJk/XR4KHEgz/K1nxCgFeCjILOo5nkIUPNvtnHz3Fac3TAUPNvVTVaB6Y3atbrnQKaQXc0U8Fs2eeaV635BQhDnmrqAynZcaD5PZfwIwPHH2gJTjFD9ZxmLq3oXM0IoLpRsw9M/6n5kQSXGM1BU8eAZsmHmglAm9YOzSdWBOp8aSrorqYjM+HPNM3EV1BLbzxSy3ymwXetO6z5hVqO5k06uzV7zO3R7CbC1/U6IRshDzSTrbk+dyH5giVZ"
Data "iCjX1ktfaPa7qSUMppkqcY8njxcsNLl4ZjCHJA0e8dPUL9DIThqHOupgH5LXYcO/x46dHWbiqGaDNcN0vD77bqHx0rqwy4pdepLOvShNmTs6ElHagoUmv5vsD3BIkzxvIfni0TWIKK8EPYpFkSTB0RUIy1d5yBOK+eU4tP+YBmcAQMAF1K7JofEvDNHJbkXQ1ScdEXGaTXxSkLQPgX90BdLwA0RXt2hwq2YdavfdJ6KYXw7gcw3F4sWlLDoZQi8zguQ9OYdY5drTshz6rW6BRm4NMAu1vzdDOjBRgzkNCLzvaabY5TJRD4Jm+Tmk2RJZZLIG3wJ4A7U36jyzJqMsQGQaHcR/vK25WImNUUjRldoNozV4y78jajPjG9CCbzV4PRqqc6wlUjS4CR118iolZut0KJVlHXRRKOEX1uDNstTyIklGCiS7HJdguwa339AZAs2owXoNXglLkHhwkz0/+EaDRw+hdg6Utyi7HABA92eUnpU3yLx8xeTlDETEWXr5V8xeP1BKCPlXzN74J4RPsU81+pvAisA9GtxWp4gDjl+Sr1y5cuVqMUP+UOK8Rv9CCTN5V8ze+DtEA9Gf7bl2hfhysoqIOMDgZ/AxCcM1l+EHzRkfbx+TXmDZfi786+3tY9ILrDljG+hDkFrGEgi+pMET+RYc0fzMAjh8fHx8vIKSmYKGBUaFTcHMCW9vH5NeYOxD7hVyU7PYYD2Y7qXJK7dMcxpoEoQ3akBYr+Vjvb80v5o7oNnEzkmguVxzFkwv1/xrUJo9WGXUBayBxFsafYNJJo5pVtCqmKcZpKfvuGkmuAFp/drHTMFYo3Fg6jiwe0qzwmBn+XiT5edrCsKXai7Fx8WbjfMmMOl3T2+hJrluTDxxTL2Hmun2+kST+ULFeOK4xDOaVdBc87xBTLzJGC/rylzXmwNWQe08c/Mj4o3jYobna96nVfK+Zne92Hjj2KqpZszuNue1V+8vL3PnYuPizUY7ACrEm49p8FAz"
Data "1UDOLzCL2huwXKMUmC7MSvSlFGzwlgal/ALi/GLUdrZXKw068wuI84tQ+56eWpBfQF58t7R10E7nUqB18Eq+KWd+ASlq5Vq0YK0G1fwCUtWaP8xBfKYmMx7MKQWmi9IrgvdpqcB0vhO1nQxofwk/amhKlawq80hD92oJe3md1NB9WlGPYkYYA/ANIhY2BgZgoCmavwP1uoqGJkvwhmY4UKBZnAjeV5H2rRBrHobTK7YM3qDXGewFL9IbAdTSmfA5gfgZMAGjLbuXQA8mcwDWIq4DNgoSwPsytZ4AcJTe4yYAP9FyVvK9q5lu7oHmVQCYS2s8kGWaO61ZBWs1/9KBj2ktA3pPqO3R7NGDBurfXmZOadbAas0pElig97r3AzpXa4CVn1HqCbs1f5jbq/kdvtUkG5ROSY/Qi8rRW0urKBG8r9AaBQBwEGWqavbaWABYjDJVtaCS93WUZfzc3B2UFewAANDvoqzIJhXnqQ5g4gnKCr5AdBJlGZfC9yjLeJwStD9SrMgmFfnaUACAZqjIFDGN2m8oy7jLAAYngX4jWZEVbAHHUZZxGSxDWcYTRI6fUJYV7OhIRtmsIt3+oiRY+8LWPEU2jT1gM8oy/m5uN8oyboZpKMt43QBe7gD64ekoyzgCVqFMFbNiwPsiyuaV4qMvgjahdhLV2hVAW7Z2EtVaNf0hvnZSUu1Spryq1kpKqhWiAd8atZJM1qrmBSZ9qtdKSqoVSJRYKympdlkoVzspqVYiLYAqtZJM1qpZArSBtZJo1qrmTSuydlJS7TgjQt8atZKSagVBYq2kpNrloGztpKRaiUTgk5SUVCupBCTUTjJbq0YgWB9bO8l07VIQWTspqXacubjaSUm1I6F07aSkWlUcBoSOyrWSkmqHQXTtJKq1qniBo3KtJPO1qsD//P//BK/TuuV/7m0SjuF/8AuP/Bc3/3/++5///ue//19TVlA4IGp4AAAwtQGdASr0AZ4CPm0wlEekIqahJxNs"
Data "ENANiU3ff5bo+aP7L5Hv2gjfjB+meoAfhX+mcEg/gH4V3HU5P73vJZT9O/ov8R+4vtmcq94Xtn75+xvij/q9nXwX/S8z/oL/v+vn/bf+X2Nf1f/Lf+T/Mfv/9A/9F/rP+x/v34w/GZ+wfud/u3/U/8nsH/nH+L/Z33j/+H+1fu1/v3+4/b3+xfIB/eP9x/+vbG/8v//9zr/G/+X2E/55/mP/J67f7gf9D5Q/67/y/3T/7XyO/0r/Of/f/Yf8j4AP/V6gH/X////09wD1R+n/98/uf6//r986u+b7//c/8p/i/8L/2PM59B/ev7t+0X9z/9nwi5e+zDWe+V/gT93/d/3h+K377/z/8L4t/GT/Y/zHsC/kv84/1H97/HP5Gvk//B27ey/6v/mf6n2CPYP6V/x/8b++P+8+Gv5j/v/6L1O/gv817AP9E/sP/S9cv9p4SX2b/Zft18Af8c/u3/c/xX+q/dD6bf7P/y/7P81vbd+df57/1f6X4B/5D/WP+p/gv9F75v/59w/7if+73K/1s/735/nDXhK+tlaBW4XzKX8Z4gs/zY2Dsmn27fecSsEePc6GEbkwnMWaWsuJFftbFDKZcXDk+QgxjkdJsEdO1LZWDb+mJ5Xg6JxtY4qV++xs5Y0Zi5Vl75ZPfBFGLJuqWFc0TjaDqkcnAS7bg9Rbjcs7yE09sGeayKs7ziGta+rSyBSswVQPQUCiCikZzH2G+HJvmmgHRNtkk572PpUDN1YBBBHr06VZf43lyqjuzspe5ooPiOhU+Sil23XOryFq0eEY9k6aU6OP9fkEgtPbC6lOhNcPks1MTeSZwg0akN341+9zRoxNaVBZifrQrqJTM6nj5oNhv0qt/exkTQoLZX197E5K4SQQw3gSa8LOJ1FSjFUDrzDRifbJX/Swd2cgwhnswGovkoZpKtbMY9+qXQV1TPvd992cfMMPO6Tot8iAP/SzSMzGo2NL/+EbHfXXfThVeun3+x9uutyuTbSt"
Data "IZrhEOrRdEyx0os6/PdENvrWauSNUrwtNuM8py8DEXwP+l0hgS9LFhCKz2egWpVNNhRBDEomX7n+b/2ACe8tXuI45pDUSv+l7AP/uyUbuyopSe1Ly6wd9BAcRVcHcQv5wQFH4Cj/83+oPo6P7MIVjuGArhWaJbKj640vz3+JUEEjpc2tm4biJo0C+uljPueZLIO7z3W7Mb18QiLLS2rkGmGVwb3t8S7W668iP0EC6D4XDlyNAq952XRBoXvWsSX/tf9fmg9tf9/dC139QolNGtb/6BsqvTafndP/xrRSqdWVdCP//x8AwVHG0kStY/OHIXRFs9rjt+0oAZzU/9bfL2Mk9hQWmZut8U8gXnfu8bOKWNtGvCggffNc+J7LJ2aCMYGvhFkwer/Tc1TlxX/+1iYcK8Jgqfnrri41xPcyVvm7+z4MvafrFH7Iqrd8FSzA4zDU4KIJOwyIpLAPNszA3j3ra2iELOBAX3/mpO+QwyViqDle9Q0rk8ckXTTo1pqTGzKJHlLyXQNznunyjJYg5eE9StzmwJAJ33lSueWE9RjMeVZEBebaOxelRjePpewm95Jd+Vg+TZ5fcQ3brdzGJcZVNClkydLH0016kSy8mMSLS+DO5ywCwW3x7/g3fZwRv9P7PLx6r3/9NGRRPmkK+bp6n3pFdgfKC5BaidjfLUffcyG2ZxY8M/eUAkObGKDsiT/cN1MfgxsN3r8etF52oypRPidL2UYfdTdgqyfTgy4ATOuVgkqztW60j3/3OiC5D+ycwrgvbyOAa4Gls7n0NakHJTgiNsf2l1zatql5K50L5mQFiFwwlufwtYBcanxIsLeAk4ypp9uNjekN/v7WFpI8UUTeV72oiFqQ4rLUG905MKCzRqpYw8Gdvff6N0+unfNcJZMgBseBu7tj/3e/0EcF1xK40xrEleoRjFpcztYGIppRTyOQY2j6E8VK/1Xr4kNc0F6NG4ocDPaytHqi9YffqgV/w5FKZ1Dc99cP"
Data "NjKZizTaPrGhQDNHFkmaiimkiNJDY1elAGTh+KqrCygkBa/8B2mR+0hcPZ2dovAP13yIIR9q/6U6Qq6fuIgRIflOxnCYBdCvIfmGlKt+uiAuvv7hceYgwVQ2XvyaPY7NYQd0zERBjp6jIUbtkavk+NmMpugBIiLjPkvzldKtOjmPGAXUkZ1GhT3+8d1LHbDAs7rtszTcFDEItEfl5vg5sTVnqW2Ak4WzAC3cS0Nj48+8P1XsF6SjIF+hd1JGy9ukwr7+M6VaJs4p6+ZPMu6kmlaf7zicRQ4GUmM28ctW2N3b0WBaWwiSQ05CnsxGkKzd6xPAWaacmbsYDqR77iXKJlcHnXMm0lKz0/LxfYgcxgiolVs9vi3avV+tChts1eTdHTj5/9x6u/3ngcVrUblT7vSK2ZMsE/ZlOZjps45f1R8wwqO0CR+LAr3DQX8y75oUPNq2xAVbQeicL1YTcT6yizFmtHdqi2we2apwV9oCVT3MsTrhqd9KAKXJoaEzwy2+p3Mprs6izIOhpXT+9GqkBK01sBQn55ONoGIgSKYBHdaV1E19xg4V2FhHLWUTiQRoc4i27Z5abJUR8JiIZNuEmknQcQof4qV+q2aeY05Bk8/KhLnSCQ+hoxj3QV7zhEoh8jFT9UaxMddCa86fZa0+VPNA5L5Deh6SbR6Oriiqfv84jTelho6B8UkpjJyT50qqTO78zSuMyz7YwTowseI0mHz8SdDb0n3pORQSj/Gi3Crvds/5otX/OwCpRAWVtDHppWcHO8Boq/8GKJtZA72AHZWXk8LcH4doGoyfpYJSyt3fksNhabe5bMIE83mgekXCF4k7D3kscEVSvW2XeHSYdsKxN9lqRqhFA6OBAOzPiSGlRA3r4Wxy3FC8egwQ6VNYWkCOvOGR4xrL2NhciUxKm51wDsy/MxMyrGDh4hyriYlV0qzmWJJvHVYmokYODoXwX/oMeSM1CpEJ+0Fq41lEMNCfB4HpIO+JnpLuTvgW"
Data "1UMttqx44xCAJZVGdvfJm4vJAaOMAHAkVZ2bJPIBaf5iBC7T8MqYnyM/ko/LC9i4U1pV0aIS7Ip3rEoOD+wiQFJJ2kihExk0qWDWjuBaORjY3u4dqf4rVwqV7kZ7N2y4nSz24x5n9GcnVyhneqQYpmaN3OttnznfBvnDdU7wK1s6nnE0fUzhr1+VT0gRwiqKdQNBxDPSCjHrP5HS1q9jqVAL/eR0tavY6kXC/3kdn2r2OpFrX9KQ0r1tuPVtuPVtuPVtuPVtuPVtglmFtB9xb77ropHdkuujHj2r1t3UjeGkhCQeSa6964KzfRnjyQr4XnsZknQrt3D5ftpXdIKTbabc+cQPtmVtYJmb1TdfSmzyF+Vrt5LwYjtYeY36b6M8gqT69dV4dvpVp0dRUMP87+LpI/Hak5xcATzyDkv4fRzWkJCiLlOiur0y4twFytQqmhLRjs921Fa4gojO81wnyK/iEFoLHrTVDlhsdZtVjOVxFEx5dwCilQ33c3fEPoWXrTPXznrToUA4PNmZklTF+lmypffONwVs4+6BKWeuGZNUU84sQjCuMXrN6qeSDquBW9Cb46ovyjzVns10Bijmh9CwuHIuaQ/Y+lStqJBfiq2M0PBiJO42ZQUrdLsNND+QoywSe/Y6W0YxAHrNji403tIDigPVqLWiiYKrAgJrNPJ7x2xMfNtVTdGOXIzbS3/D2ibNpWSIQHLsqT2PEMNvFtq59IVjw277qUGT4LbOElxJYiaMe0EISY2ueRHwQiEId9cZTyjcNLyx2USP99IXOxfgY9YMjMwLI8yqG5w3j9P+/+k+4ZcuSZfnK6eZZdcgb8L/H5V4WDkkFBAoC6d3su9Sq0HXtcSAoISqq+FDzDc+FIJYpBigORuhZfEJTq6YxdkZH/7lmtYTNKVdAao6P19IPuBfvFZqOfNiLpN592bUekUtrY90oK9et6GmTI7rn7yCs3zyzeEYIhAZjzQg5CErknXwZmiRbCM68F17"
Data "SUPviz+wfQjsKErwXXwXzfaQb1+FKTeu9kUe8SIqkjeX9Q1INKNccZpSuLESSF1opvGUQYBoCHa7aGCPFEGs3shjQZCxCNce+keYDRhoYdPvNkfXxk4Hjc+QBpfdOl5fdex8C3wrIaqcnLtZBHwYBlSeakh5gptGbtbbbG3MkOm5OoelzTB+obMpESKjwTldpspXcjG7AHthstr7operJFY4hrIvs+LGKGpZTxb864NTyVU+pQnbROJOlJqIeEmmVnxwfKpT5IhboOddQkyKeh9EJjIjUeIEJJo3AuHT/zc7SfB/SnaComwl7risdWQv1fwNVZjQZ3pvfAxUxkp6SWUvgyrBPXW5pyU7o6j5h79gcdWNcLDTrCeRkLR2yEXMnX0BzUQYWlhXmYbr2BxeQY3xXBryHlcQZH2Xoa7PR27QqFMV6rRsdFjHu5hQkuFdZi+x7H8YPSOU416I3L9yln7VcycxU2ymuD+t9j01vNfsedReDiIZ4uQ9gX2gFv6LLe101HaNNTJ0twoGwThdMhak1xr+eyTioeDtdd7ca/nsk4qHgQalN9sYYl89ert6LwXnsXk+4jZhqtkyIZ1VoHA6s9CFsmRDOq4jZhqtkyIZ1XEbMNVsmRDOq4jZhqtkyIZ0yAD+tVnKvtRfQnYqcOyMxHYvDsKG5cTRzbw1kIOmjgPteoEP2+7/3EzUR+j1fDyDO3VonKYHqqvKpByPM7n16FrfOxIfH25kuYvEDZP+MrLc60rT/7KVuU92nu8e0gZfnxiw5L9kXNDcdvXzVTYNmi+AAxqBalVyzyAuk3F5pX0JTKGTfxXS9qY+P5mWDot6eYtvRThX8awN8059xxR3LxRGwmaUV+WdhHFFif/G+54PilIPBqLhoDCev7tQ/Y1KV0DdIPP/mQPJABmLV+EbWKLyoWBFlpDG9G/57jfaKMV0Gq2MiK4bfjjQO4y4L1GdXTlk3y40I/ABZxQuJcIOwHwpNIJ1Fgvkm0Ge"
Data "DCTl5nOSAqW1aPcnnsw+tuRFDNI+RC+6J5ahBSr63aslSwgSikkoruAulmvbn5aOl7bTKbUsCSDvnquaQcnE6h3KVRhRgHqBbbYcgZVUy3BiAsR/RODCJ89dWTnccvkICGAA2hh4dIKAJMfhRd5qrKbNqxgC0NPDHRyEvCKQfdNtg9ElvfPkuZ4PwcC2PvXtMzRquK/bIJUpkRRK+BgNQXXgrAvrImd0BsiHKNoPH+ir4GqHELGwwskCHZ+mw3//pJjU/AKsa80Vs6xo+UZ5/NPQWLSy8phrLuigGZGcWH0yXdzpNm7tYovt0l9deBiSn8oO0XUs8YINzgGBuw0P/LlJX7OvzFvP58pyE8iLGj0yNIABeSyxCy2YJrx1d8jY0EXMKiT/yMVC8/mkdZrSkxqADUyzR6U7MM/FxJrDn9Z2Loii93LwDXFBpQv+KcobAkx+tCBunx9dMJZaeUJyW0pz7oFHGfx2H8wSQDJwbnk1D0VhIrX0CM0/W47yrWYxz/9TWd0Z74VEP7Yl3bbHfUO21chBISr7iiiBh7JqJ/xgAGVti51fRKxK8HH2hNnFw8iJnIYPvojgahdYiBrhKOlTq3q6TqMf8BOpVuQfFEMorAXsQyIHPD1NLmA+lhHszwlwWbTw2bQGefweXC3hkTgSw5YVsEHNbpW9ciY23XWP/rYx7RdvzXTozYX8IdRovUzJ4gjV6nZEt4qSF52SN8AslFbDb/fBiROewPM6qW+y6MGLN+dAGR1bCf4abumGMDcJJ1c+IIVFv/bZdKWX0NnJNWHxUQpMB8rDAAy1EsPCySapVaPqvBj8GJLyi8DKfWB1LLMZBJIQYGZu06Ogp7rTCuH6ESBBBOV3BQW8fQDdX8oEhY5JBrlOG4zv6+vTrniPAKQ/mqwGhoxM1JJPLK2YHRcE1Yle9heNVugu2iyHikjrsBnumFO+eHG9CwJcKTVOuTw1MInhL2n9NfcP90KrM95E9Eph9+xLn09I"
Data "F9P6V7qjkUKPx+9I7uCCFavWioPY+T+Sv2BXc7syb99tBmrMWgy5r9wdx3HkXKs91bqPOmeXBImijs6yXSrGmeomzyqlp3Elg8kUzNWf8XBwhevytN52rDa8NM7Q+nqtm7GaHEDL6p3B57szKjCTtotkfnJAlFsazTT7nSKuEO3J2RV99QCb5Ry6y/apiF4TBBo57K7cSgICnsFJhzxYRoIyDzk8o4NqV5/5a20Bw+e1QzXw3YHEkwMRiXwPFtBOfYZYirkWgRYdACURsN+1AALfkuseRfdzadjLOGdfC8GTOnc9D01e6Z2dY294A11qdiwdVrCnFjnPcxm45m3w24g3krSIdkRgHq39/kXNlM3COC/X4c7LugjEEeglxLQ8m3+OHvNvTczYAxBmGYrhu8Z4svpZCD0A0/ZdQZIv9RPTik4f/dMvr0OyS/+UvZAbCCz+lM+mpAGgfOH64T8ajKJgzIxBNMbskEaRystx8xw4M1L96O0PElNCdL1jlEKkIL4H5iF1ch+R9hKOy0/r0Tb1q0GNoCZlHNKSlh5uyTaz/XJF+efi8y1un1UIi7r9dxNJbXlO8YjfbTK/pY2yQ4icD6ACaGbrhRqzOafDb7BijJcffGcyqttwLVST8ph7yEwnkHqqW4LJkgWVMWT4GDSBwIiddRF+A35+ZrcrLVZRd4TvoyRFmh+mcyEves7IifSjlKZTsAq15I2Wa0HFJJvbZZijxtfuPPoI6+F+X3FWrDItDGDBJ9heBIH3cnVgQ3ZJTc6pKhQPzAw33elTqQ3H3wIp0SGssYP622p+wHU9nkLJrpSn+oGx7AUmLdFx+1ySerScMd7peDG5vWz+s9a6wOjvU2Jn7XmcY4e9+pFEpiHMOxzJHPsgsrDiCoyhEuVZAdtQWrlbiES1j/4s91ly+lSPWRGM3Jiz0t5YMrlwxT0QyT9hYr7bqsjTgXOKa/gkqKOVxa1PNkHdrZcJjG10of+ns91GHitpVHKY"
Data "Nn8ujrUQz5rj8ZvkUmdSYlIEDKZfeFkCgHAGMR5/ijwK47RYYyRu6Hse+21OvlTeaL3JieqxEFdd7qWJjA1TXBeL7495920ZR9tSHqZsmPDuFOB6fsNtNqa3Walk778REx/n6kYNlBdcTswWKdGr3EXkFF/JTWHYegUQQdx5eGZQIm/aFuiawKNerVnzDXfcFn1U6n3hzcaKwJMqCNtiWxF6VkoqP6VeYxzZ4cUMJfvW5ETdmMB8VEKVH6nOCD5zxxdEGI4uI0gpKyrKTTY8xOO+RwgCiJ4+zwYHXxwB5ku99WaJu6CGSuFbWjTwD5HsqLExTdWx3VFBdZ95ctIueezFpq4yMVbYf6aU+K6/Gw/+KPAhpNYglQafBdSZEErlmDmx70r0k6o5Jlz7rtX9F8Gs4eKSjoQ69XwE+L59eIkxmjo0WuuYXmm3rLVEWrqw6dybauX50sK5Hh7Yez6dn5ujcgLacTv/iKlceF0WclWN0MrX5yEqPQdu1e8EFBSv/NwrTesH5idTLRoSIMv9fsdve478GhBt9eAOWJcqsAayRVTjfgxnnf0Jb8JLfMToE1kNHLeGB2B1mIjIsyTDO01JMBb2KkiUxvKT9XXEs2ynqXDgevOM1N0TyjDME2RY8rqFcGqg+rnau2GFrU1NsasCcvvmVRte5RxdvQ50n9bRk/UwK43j1D18cyYuOWrbRbS1Opm78kRtTxBEwhuWYZDyc1vpEwtoL/LiP4ID2uipKkFKrnpyEF04yaFUHfJzXiRHpLuzDZJ4Pfi/XXs3te4xZfeiv1DI694bgJq9Ga7DeigwLC8FwouGQi85bEhV01E5A1SBX/ifkN+6j+ivR4SiqHNg3f1zqa4HikPoTmce5f4v4VApmQq1qVZ17EW4MaDfoh9WMDlpAO+XUGjbMEGJjP86oo0KoizpXGTGTxqmoBEiMerUhRm04RNkiyobt+t61y9Jf71IBOQiCvJNe4lxp23ybeNRVkwZ5HMW"
Data "HBMAM5SjzxQVljAw+wNYEwnoW+qz1WuXxi6zrDa8FapWmSz0LJ78t1kPP5hdc0xZiqMkZurqJuoDYJV+2DBIPNuL1dNNf3tehG/+AP7XksWNhTMZZHw1A7FjLcHkPM5rAG8XUE0vZ2d7rpJrl6lf/P6iUk7Vl1NHlPgNH9B1ZhLD5Hh/PGwoE+tKsF7vHyF8eVWegRr0B5zhSb01dX8sEoHnWDoabTTygthf9NnVZLBg3WrO9g+HScU7TmOtUQDu78O7niSUNJlvUqk9FJpwLazajxBNaqMGr9SYNv/dyoPDO4DkgCW0iK66DgGceIwE2mAQNwRP2/COSciGK0TLy3QwS54mEnkPDfC5FApIIoupkzW7vjBizLHEkKfwdqTBFrB4cVQKWWjToZSip0kxDAIrDGRId7e7BP0PPoQxNZ05ZQNRXhOjM2NcOxVIXFJCB0Pte9SwS8LV9VZdEyQCrYZW5C4MSTkexceDICRpGh8aMCx93vj6x6VE1DasRokpQD2LKE9AY/dLEvTg5Q35oKuBTTt5EVDMsiOiM/WYa7/g13lZm3q22FH6/kgdN7lwzIVzlGtB7eUfWNnamHj2uv7JZYe0bCqIZ+0AzqhI4aNKrZM6v8D+5dplKLRqDF/jYJ6j8CiQzgp+TuDFlogdJTaxp3oLAv/6Drxb1FQHUjyTrtPhpPxYUal0W3lFBsBaueAj4l00/CHqcZe7sgqHd2aAlBwshMDhfg+wvFtjuEqGqHKupu4Hi4RKE6HgnV5MtYHNkMqZbdCF7VvDQ5sX4Waw4tP+4EouOIkdJE3l/XtQ/ercypqGO3zjXVmPpT+k8d0T50+kep6lrzfwmMjaInuAteBg5GmjmLo94IDG0mEJZZLScLP4V4WraHmGMAwz/vk+wDDRutd/dcc0WDT9eCIHJ5NBEYZM9sl0Qe2FO91hIef2sYbdgktdhTH4ttxcngKOTMcEkCSjINDulc6tEOiHonqG7a4lRWLr/580"
Data "HWj5/7rA2ye6bMBUoLscUHhSUZ6LTUYwI44BDMyeAG6T+5BXeTO3euX1f2JfN1m2bLZ5mj639Mle7WbgBZV8d7KmIJMSJLAZtiwjwu1XbAdIhWvHX1/OJpT/nGTgnnhmj/hZhuppw7XHAinNRzOyeFIH/i7K/SLCPziXi4YxfQAag5V0j91hHNLdLRw6BUvyLQYLB0GG/FM3eFDBMR9DVHbQjCxVq7gIQraZNBRn/Dmv54sPAktukZIZ4HtLqAgObu+Gsx6fXebX5JHOZ9+CeLITSsEGXl5TZMn50NVhdAPso6oWq2xU/KHdh7FMQanv/OibUTkYZT78/WeIUmaJYNyiT98t1Y5ftEeNtbESyJke2uKVDj2a7iI4KlKszPlz8xQ58suPCT/uZVGnTf+rsRczTPuJEw/5BYjLBUU0H9XpNCgX9d2rWHtAloAiZxoDO46MCg0jK2q98Xl82gMDpowmDrKmKA1I6rNE3V5n4CRbj1rYOwCegPQGEPhyfrBy44qEoexjpdAGP0IjE5zcVPqcT4Wfk3fiU82P72/g1SRdtrzuWYvhBY/wauCWS+ykdbmRjtCVJ0ZIexudwifn8kRiq5C/nYuzACQyodXvjTyWNBTASvtqHzbaslXYZVvKsvkqFc7Mft5kQ9pYDRwKifO79s3XH+M36KrodSuTn8anijEHNczbLa6WCn3J2EqMai8mPJiNEvs+YiEPsWE5uEsOax7TXWJDlrsEtAoFLtsUtqv8R5TJDgdNrtiLLv/iNnTqFUcxulTRjjddvNZc0efsq4TyxTvMX8pYKjjg9o7H6taCyEcyE5CwPCdGZI8f48DxmZ5MbDdqN/IDpSedvyeE0tKTM6aaqiBEeRLZwua0w0+9EVvGx/7P6kipQUWSH4U5CNFWoLReo4BHRcdw4jKmFHD6axF69Tg+Ir4/LwvXFJEYXI/+keU5qqSstKRIYlZpZB5Z3g9kLY/8T/FcNlueFUVBRphh7jYBpl/I"
Data "0+x5Hklml0vl68d3S2jJ2xxmEaCPnxdrX/Uk2VOtGPMep2ZXdjlF16dDxtbBC1wiRkviW0T93fxsHIQqFTaNA+Pks5X6SFOsW5sXtnG1tbq2NhSimjbQdxlANighm87bHvUUTJQUBXOagTHWvs0hv+nNj+0xvp6m5PCvPVW0ET/MDUhCbL7URrLwu8IcT7N39+i/WTZGGoaPFfHuUmnzv6Xy/HADNJqEJ7TXUwsmF6zQFCiMRgHiH4ydNxSLKQMiZ9qMSoUwHZcBOtyIUuHfXVwC+79ae4onyk2l7PcP2gQfW1Gcp7ltSm4eChit5Pb3AGVvmgWOl1abTsWoRu/QXIRa6QpNqoc+euVUMJuYsF8Nd5uyh+L+dUtyvF443QanVykKajQgo08bNdHlSauyVMDGdEyev3LWpmFTrIA572VxAga1ViAs+I3yqxSVv27M7IW64JUgVUkpakuTc93awEzpSbzyD6IWBnjUl2YvknhdYWVWWD8HwqXbqzepCcSpwpaNZtvFxJPJ7iexuwjcnHYeQ6Em1Dt2yTkDAPRq7CurdONHUWsROg060+JdB50TelJ5adWJ7cCqrSLiEeg50Fn1mCTHY3CIAJlCaLhBagBi7YwAUsv+UExMIwYqHSQ4pqmhsKWt/25R7UlgGMetltjZIv6C29ye3cdkq10GleH+989SJ8DmjWw6gKAg3BOPNG9pN23yA/rgwNEJd/e1PK6akDZGC0wYfogaheUDSm3aXVuEeUlsiwuEJjHlmPq5AOno3nHsC+fKFmFsZeAdSyAC9mIqFmuZ0LVsrO7Nkk8Xm8jZeMh8R5eRqfKqsfyomhSx5VPhbGtprMfX5wKV38GFILuC9hdRo3uKpVM4B15DTQ3UrCsjulaGmixnKdZsRCfxDukgaHf350WvxwxPpXEeK08qQAADP5TghvWfVxu/56cJ/FJu5zwjUU7MnaU8AQzN4hSsSBTrReKCkz/rsC5CE/gHuDB0PlR2Sc9H"
Data "3WOa/qsWIccwXbJLz3014Cy5C49zjseZD8UXSFfuEFXg0rF7dUxxt1NnriE7QshB4ilQUSlObYA42/TawUP3YvfEE5VX8Or2DMbSM7mklaSpfHATy78d07jVsO2y4yWukRjDK7SGydEsU8ky3BHZ0FlcxcIoRf9IE8qy2fQX3HfAFh7yKRT9fFHELpLGEJyus+L1orYvpZbvlPwn+VUEkMRtHhXH1RCJYH0Eg9rgnR77vMVUW04WYYoK501gCY1NPKJb+EiOfh0mbGzFl7u8c/63LlR5i2i2dTxZiIThimfPzq8c6Pv5O3WS0pxab7XyPZLSkBUyxz7fWXSlp9J4TEqrht4U9LNoGk5NBVJs2Cfsdh/4Hh2GnG5BQjU74prntJaCHBO1oNl7J75v2QrLn0bLxEj9Vg+2Ws+BFH6wlckSJa0SQaxr5UHDRyXqkN8LXCT81QfEUocMs0WcIQZRkX/0ox01AJ2bRhNSiaaVVqZfplBlNpTo0WWW+qjru4Kqwnw/WoJhd6X6t6RTb7zwhahn+Z0kjugDV/iNSeJV3oLqIR9eaY7Wx2YoLuteqRkWmq+pi7tFgoLL136e3SWl7ArFD+fSHq2VLmgCWdZ/hE46szVGXdPJXYjddkikaXkpiTKFTzHJsVsVVNemGQtd1L8DTjxwNwBnnwB6TBN72V3h3NpYgwL8QKBOska5pPw6HhpFEzMQAvH6nafFTPG1EypyOew1Kz4D2CVTm+cABvMWdkOZ+JIUKFhd7T6AVkFIPe3qfOYldsRl4m47U/Dc5GeRxYAhOZz51KB7TgUyFzE541ghAU8zisnLyMpVqT1W0Jp2t/gGcEZPkh09uY+heFcdLQ5tDgK+zhq6TdR1a1YqPnkdkEN5s0YYvctkUOUBJKH0EzYKDEPfQpRMlOxyUWR16Z0yMFzCoOCHZBUv/n03ln53Phw/6gNLF2W3ktBCT2ZGyuXuxiyoAn806GWe7EN1Zr/kU0brM5aMkSIp"
Data "zoirlk52asxp7Lp8vsuv5luFSxIa+iD0B1tDdWlTECXHVbRevwRnqGRe9YrKa1Wf74A8EvFJ9OiqlSzTbScYztX+OZee9adFwFzq8ieZ012/gm0lRgwbGdyn3XvIdOoV3uQinibqA7p8C2LQDLMRlZpznDHWD3VQxYSXdnjD+5DcY0bbX2iR6/GNZlY5Urw7yjoNb7LoET5Hga2NB3GUA2S6zZX2cP5hzOmmNWuvfQMBbe/f9AFj8o4OQNj5by7CO/hxuGpf07CViSoLv3B52lF0pIicGxq/+maAD4JSGKMVUY7Jz+vabADF3xSsfGthWVQDfjCTFsvw7PwDSG9N1TyqQpuOBBaDAonUF2HnHaN+txQ+V469JTXa96doc2uFdKC2zCiz8aXSpdzb1dYpmBSJB7cbTmrQa+HR+WOJDcJ+HzmJv60qus3qwgF+g1mmbtZzqLGfmYMW//qfihzVn1rGO89EHogvKh4+lkWAbpgfEM6fbMNI8A4py/Y8Q99EwwHlU8OyZJQLwevA/dKbeqO4TE8m1re3YOIJ2R09WIAewyrVfngq2G8ZPPZU/3q6RYi/aZuVEX/6OTuARya2h64Pl1KZi2+m1knlrEBNag5DEe5eEt8quxFm2zh3Mz3xyOAnxioQ1Qk5AbCGx6iDNqy2QJBrG+5jI2iK8bgn0riPQDJjgWzJS1uLUgsoBKqshl7gAAAT3ppLHuV21zRJ2wYe2WJSS7a+oQAfKtUobqaBG6SWOIQfdSSzbNbIDW3iegucQL8dMx9vsbqF34cmCklyunOazviv6KBFdc+D66YSy09r71Pv0gQcPaw+FAroyQPfv2wThgWsgytyuzR/4Ew7JfV3OOlxZvDufZIIN/wbEZK8RmQGXTkcwnEC8VGINKrm1KIyEOZJXTg9rdrNCdr1N0Qug4R8ckujRNml7XbER86iWQUU+kuPJGH186xfkBL6Y37I/pxk4UYKW6fWby+xvocLa4kc0y23uuCY"
Data "mCKJK9mxgFwhN9RwRLo4IP0oI2iB+mc+EepcOPaiSvdxDJiEITFl61y2dkT3mYqP3OAoCgML6bWiYFvjB87MPFdbx4x+vdt8bk8U7Zw/81Zs3eHg2WEhN5YJYDDXmTdlyJRYMDAu8MLt1Fz1pbKFZBw2ql4ga9CgnZXWZp17TfY1YQZmaQ5iljNyA0qlzWNSSlly1nbK9kwclh0hS5SJMyJ6oSUX/imRR/vr7SCxlcKBrL3yssmmZcEqQpNQKYR9gj9yN1lyy990zqDj8HsZrh4oiP5NsN2/bkiJ8YDi0uWu/M6QSXWnL2Gj1D4Kx3FeminCsId5SyHDDnBwQXxkscHl7bu2r38MJ/Uq/XDOf/sZELksUWMtNAqsWe9Gur4iXiIZnIUrZxMoFHYFsQyXvvE+ace8Lhcsx6qde2W6y23ScZJqb6A3Vsl5jqiyu2A2puXFXCNnAJU+zkP3xnnLqRFePxqhNa4/CwDj0UTgO+HtksugLL+1qX3RutpHe0If6a9Zd1TAcXtaZYmR575wKtLUEsul7O+tNJpuxADFf7OsbLlKpUQsDZj63+CzrgQ1NUqxrQd8Ig0xDE181uKDS18REIi7mkR3nGAxFiKAxoDNrrMHBvDbwxXA1Izajct/XMYFyLttnvpVz4hUbbltuMxp3vmRlO1SHpyvy6APvXVl8orduW08PoznLjyX1xSUiB3fhINh4stBCQyDiOuVVAbEMhfloEXym6vYTWk/c4/lRZM+LNL/nngDHmhrtIVEenzqSEk7EzMIfAmHwNSw8pYqMB5JHFQe/cGD9SNAt+6DiMbkEB6XxDbz1YX6O2g0AwNIf5zPHc0LmlEcVODcn/HkLipCltvSaCrcqPAPJdzUWTWzwuUqmV8gm8QXaP9eHE9p8CY20uPLsVgrT6X7xFd49UoANRP20adeEkVFXHZfSbba5UopG1JrEUwK2M5GiCJR5xo54eO9q+auVwSOcqigKFgE74+yM9AY2qqq"
Data "YODkTCTn4lyCqt87pMNRCcuGIcox5sQLecCh8odYiwABgT3WyXoQyiZSeXmxsjxVuiavVRabM9i7thYykZWQ9/4EE+YJ+hnhmmAX45dQVaR5qzUd1wBceSwrvZURSJzgXiJ7rtrfCZnUU5WW9O2EW47TcTbA6IW92gZTlZdzBrtgGXaqDP29omJOyWfY+Gj5y4Dx7oEhSzmLX/j3l+ZffSI/k1nLrXl4ydBkoLFCFWtwJ9PqP807i87Ag/6L3YFCGjMLcYth/DbXkNNDthuAeVXhFO6qFKKjUO5GTx8IeLjIhWjtWjQpdcLs03WawAaoZjVpLQLlIKXjPerjRoQoqnFf5FccH6CRLSTZ0unXkoOtIfFFmC36X0jE+bnjpuq1yGyzuNyzLHSU9GZP3ibYMEbRKxXxSv13wvdCHIdXK+rYt72fTJomo/4bE/B072hS1s+dQOnId0VfO7CP1wi+72WSN7PoYK22xp4eb5q06rGoYiZT1eOgVBFw4Ut3K1Nzti17LqAtnkwY0UgtXOQCNqHu2In6DpaHuo46WTVZxMEnB2Sc1mdTVIfwk6cpNeba8tJaCEBZJE+X5RmcGKfsBN2EP00EMnVSARxitlEIGmJdHLwF4lzoXm6Y03xxZmltIQv55PxV2zDPDXFilGxoIUFLmFoAzhNAsbhW1OZ7qdMRfXn1UbHdlmvOjbtCnT+eLqIvW9oxCpNOCCj+/l2qnTdhAI67EZ2c/pKV7IdayMDGUt/cB03ffUCwXD13ts0WRRHVPLryIsU76W+7natov0XFvbmiCFiwUmc3boJeuA9fihnAWAq2R2kb0AHygE+TECUWl0PB5LuXUGdvGoKFYryKVe4EFoVuKcYBuIod/rmdcau+tcV6UG/0q1PsZrgjl3cN3OC4Aizi3ipw+CyJ9vAogKpt7fflOZaPwk7HUWkil8KMnwYN9WUQ5/AfP5KTCnYkgQZCH+YRjzVsUv9KQV8lb9eoAAAJMnyBP77q"
Data "6kbYBizls9mwizZXABWgqbznVv3/u02l4+CFe2yUU8oYXXZ5xiJNauZLepHAWLWXOwMiC7OPTV5s6SSvqq7qAfjWmPutVjN+H/m3XC5QvC3XuG57HSQrkWgeJzTcxpBQOMWvvpf2QHOaOiMafQdYc1bFOgci3LQeIoqI8mKpwb1Vj7Et7kosfK3R2dZ13Ft3aPUNVkQzv48sR3NPbz55uWAoXqn3sxCoi7ovSI69EDh+ioZywbPzp2t2rd2N8F5cJUrF2NksgwrmA8R7vFlu9HnZGe9ARzwCZDI7VbJS+on2+wF+EyWIk3PDplwIbM0CQ27JHEsHFUG5BL3vrJVPgH7NWDY7eU+WW2SlamDYrvnUViAbgbQk1bJNRJem0gp1sVeBRlbNFhzo2tX4r2200s4L5GeYjUzVhUuckIcAcrqBlAAUZmnNA1yPlmi8mLIrpKenF1Ov5K9/XnWaFLzh+6W7FWyfWpjcyjchOjmikCY1sMxPuyHFmn3jyWXedEryKqGQSMBw1MpVnEVQFxV+zMirYXzMdTQYCHXFcP8njmrA4bW5bdG+rDuQONtYJC749F3EHndq1NRC1cDyIi/EVQhabchoMCxY0OI+IWIZv/5T95VuUDYZIsffUi89M5mfDj5J5k7MI6FoiG5wHnYwT2KVyD8LAd5VmtlN1WR49fsvBbK68dsnnDoNfIJbZZBFXTg8Hu1O7iUYrB1r4BmsTmVoC29GgKJY2k5dR/OvspKQptVWTNaUkYls+fljN+bWgEcX6yDZJILp1xtPxDS1GSZoSYtS5jrWYchTwYsPXMBW3Q1cN5OtrlgK4Eqva+EG1OAEsWOb8KSJStVptDykRjEolCvJHpBdQ4oCgsR9De63jzVMWaORF7UOg7L265Fiwgue3ULN/D7f+r70FMnK+S94+9xaWtt8LGsuKbhRuV1yxAUIJZEVoCBD/iulleqxZxD2+a1aaJPfqFtJ2kmEeMqfuXTpLN7FhrpdwzUz"
Data "WPdf5crPjf8vCJlDq0XpRkLaMN90fgcbD2iLKGSxNGI2stPhWEqUaIcC8FbezqSDXmbPuX0LdtpX+UOX1Iyhc2EkJtt3CpT1US2f5EQ93F1N7zihARg4S02KMaVfQXPwl4GzqDtgL/vVE56qGQlmN06PE2/SSZPeg1ImEyQJcMebxTfAoe3iUmmPDJ9ZFYfGQQIVjmOflMQVN+tnY/gdkQ8zikWNZbvwjT9stTtQvJDnfIbEfUDsgkbUcpl2/xQ3rlgF36+g9PPMNx4wF2JoZdM7TGo3kCy1fmhoN1BkJRZa47tEQ4Oefr+nnbBbiWyP40HDkiHSVwXL7GF3zCq+dq0a6cunPzBH9+TgNwc+qEGTIDK77/NNgZOzr04PWMeOGK8//Y7t1f1TjLrZk6gAenqZIX3elpc/FgDyz8KCB/YI0O+DFD2hedNu64b1W+TtjmI9pLAUcbmQRIkb/OHghcV93ks3ZeHvFnmqI8GQcy61ktgVL+VHqowD51bnBCU9aFX1ZQWr9pVb0S0LoecAbDy3NxMpH4Zkapq6HG7wmhJ4rKelWKVLvjwQTPlA5fYJi+Bd6QJinqCc1W00Hvp6nPs5qxDpmwVigzDvRSSrWffHKSsyuO50LGAfE52aFjvoM8SoKVXZ34PSd62kemHjSCxzqt2O8KrqpTw4igTn4cM7AsVLynV+hlytU3sGX6q/nMeZ12vdyGoV6AApS1cyxH5Dod5Lj8BsWV0mNEUjcEcD0AIL/Lg6dtcRnbxZ2mSdYNPsn6VdSfat4iL4lnR2f+o433xy3T1Xgbyl4Dbb4qYch6ZFFIa9vbYUBGCxXNGdrB75qT0BrChECjm0gHTdu0i+IjZEnlUIp2K84yujuGWKjQqtyALyTr1RaSz06ceUyW+TDFnlVHfK5bqUFpOhAj9LN/EB14IJ05Rp/TE7NklYwd7UY4aynj+KK9RP99Pzf1adkspK0yFAkhCjic7Oz9jBJlq++SWdk+XXVszV"
Data "SW2TJ9GKMYhgP5B61ElULm7BiQeQZOAYkGbKQpeQkLQnJPd4/BEAwpJVpiOsVDA7yi4HvSsagQv0Eebbz/Oilkfa9XpX01BnexI8h3ibT8zvchuYuLiUWVItFfPXsnT7jLLLWCP+x6+Ra0GjCH4ME3oyezinsbLinp9kSPW+zOMZtPfaIDstT61NoM8UP1LdlPYVW7/YndCTuX0TK+10tCFOFkCXbqza9PF6KgA4+JFpzJSXp/G5cnHMQPA66TngMkE/aZA9GiavHEZQ+ZTqk6l8WnSjTeks2kBwdPO2tlzsdNee7spkdK+LZref7jLfNlrfHYVXQasFKFAyCIERblbMNQgp/BzI1HZrfXb4D6mgRpw4NVyqPxwzyiWmlAd1EKLK6OTfiYo+7/TakCR95n/OFSH3lP4kpUxQjyEHBvFqPe0e2TQL8GDFuGH+hQfoodub0RyME1RzxoTRudscpgGM4p2Gfpex1Jb4vUYJn3U8lG/ac69uH4wTtHMKJtbEEUiR7V+gNfZxGwLEkMD+rHAykLFUFnqZHWGJJFHaCHfpuV4t/1N7tbkkiiCIOXF4xoeLmNOJ9sE6U6rnzTHbhRRERZ0SnbU5LfqoPY+czmenpkfZPH7+ECjRcliO2NvkmPvntAOePQpXXklo4hSJ65g6Wc3ExnA9IwL2sphvBjPgGiKqV2YOYvUgCtIwk0lfUmeEH0lln1rkpaPALSfJ7gEuuxkTHtWmj3F/wu6aVopUEgR+qc6pexycwdVvLVqWy54vB+tFkBVfeBGwWMXKWctLrvcei+rATEIs38dKbhdKNXu/4l2INXDgsDKbptE2r4IlnwaT6JNZNw4bWFGEI0MauSHD5WJu2qkjFzYEwCcSxlwRCXxkJKLEAu8uOwneu90GjP6kFABwnZlofhTAMfblk6IGmXQafCfBxhFm6zNiRUUovLTwFJp7V0pu66Bd9f7rqEZrB4/bpMDHNHHKRJFPUycN8WhiB535l8KE"
Data "8oN+uQhacRYnrCRvFHD3f7kB+SuxEzRncSmqNX12ofzzrnTo9sI3+QoRprwIvIbJdSARn2qkH2c0eW624YvRGIPt88GXO8/HFUVO8gKekMWoQTM5noUEkvMjAynzq8c3lwMkb/7FYUuJ55BeGc1OlE8U7FScjmJmz5xyYD9cfMt5vV3iwfTwJsLgS2PxZW9HBfNg2egri/nm5vLvEICmCAN3ev19jJulD6M2me74WysxrTsOpujna/RYhMJcIs24n4KGAh+8XT0fZib6oXb3DcoiBrIKK6xalDWN6jxi8kNBnCDZz6DOANnKfIpMlRgOgi9Ob7wON8EBludbTO7vktXhJOIF4MgGFV9+FJ/THKJFT9P4j3C+r7e1mrYG5NwDTGzHk85KcAaIe2j6iplQiatM7f94FKabrLguNGYuITui8yPZY1eVf4IAAj3w6lFOd+L/COTEembikXZK7RxDNdrpuRfGJejc1ikfzu5rB/pAdbNbiFnEHL9LPNTpkc3DulPPbKdITOUD0KcL4yHpsqbTUhXKpUw3owBV+Rq0z2ycMtoGdEq4uw3iX0FDUW5dnOZMk/tgv2TZKXauWGL2xfrNbHIFnlWsIn174wXGL3Irrzzt+T+VX/C2BCgq4mO648TEjf7s4GBgb8AIi7wMGTghkGUnRvBMt6BOzo2Vft0l99E3xjzMSaF9JXWioX+Ef2JzvCMTUZHg5BmwXULATD/ebNGfB+IiTdiYQnRgMbidVKFAQO/CcZZWUi+E2G3TGCCESHc/0u6/+d3ZkQK0xbz0qyz9EqFBbIzqIbAEcVUhNBItSFRal9cWtXuQWb1yQbbAh3rHBxrsUkSEBW4AHf0dfkeIV5pY6MC/MNVDsK5hZDB5H+eghumevT1zWDLxGAopwSAACgII4rk9ZtPR0tshQjg1i7i2OmxSm1ALhlh+om481wt57+d9o1t2k8xKzZ8nO6Q8DZdWSH5JsU4OW60TQ9kFy+esOHb8oGLy"
Data "VRFM+2775O8lJk9vfrrG+8GDpgHfNhJR9Dub8Dytm8a02SW+RFSt8cx1iOkR+PHPar1qpigqoGNEJ3Sa1zqoF1GDmAOEjOKx/XJ3gEU6aqCVCQCXLJBd4NVtjnjsmEOJ3DG2YfIqsZBcOb0qH00sYRj0a1zfhOWudxgzfphLZyoPMhP+IIkkMqhyA9n2WZPj84v+FIIsiHUAyHFoIN+YrfFLB5OthGb3cFhI2Ic2b7G16GxV1nB0nsD0GmJJL5j1xjCJ9ZD0jQb3gKB/iaS4i8n7F69sTXF/KCWGobZhdvDdjHCOgteiGjkXxT0iME2GR7Xm+J9EXjmuMtkohtGczk4rLYfBsElOXqE4nShJ5QR0wxDPOwVdYEJksBKap+mz4yOIAuln1Q/zvKftLH23jDTBPHWVnQD9yZqXExzNDYy/BLFCvdJ8tWnKnvlW6iPUh2ogEHuI4MS52vmejmXZbdv+kyeoQOrww0QZ8WlW12rgjVrWCaQePoMtwa4jPN4Uhr4z7CrsiaiDe/JGpEBtd+mw2wXkdwGJPF0JiIqql8G8eBjXkyalVqNnWl+4ZbjpnRn21XC1abpXdhRFULD6vyBT5fRSMRtaslVUf7b8+Qw9YVEHH0QABlR+48I2OUm9ZNSj4YejctyctiaX1R0cPbc7Y3rNClHT1bGY8EuYWG4v8rzn1cQ5FfrPVy7UJVNZMtVMjsTjDFWtDzPaKi3488gsSQwlIQc4xuWlsgeMGvwQ2yd/gL9PR0cdBHcfUyfEj6DikEVNoGxCo8KOvAyl8EG4nQStUua0qOae5TLf3/EuIQPp/oFVXKkYu5IG88bA3jtpLfhUD2JEHiCLedxnyK6Ierbr+lg3ngJskdq9RfQxFIA5nUI2p0X/wBQY+2DIwFeq9FS5rPuAB3AcXRF59tD+aORbp+foW7ivn7i8uPoAVAlat6OTOozH4RTX2SyVcTV82bJ9g6Hoe5v1cwtxWnwlib0yAQ72kyFpWxcs"
Data "xEI1BKMJFhtYqAS0io1ERW5rkJVy9YqvIqhnsKN0R08ZW2wL2bEVuYhZHdvjkkQlCj/LdVn3twGDUVWnCa88SkVPPECrPBtJ6LHBInmltV/JeEtCnSkzV+T/Og4Nx3T1D+W8ov6eC+GFSn5/8azBvQhd6NLm7q0u8T0K2dJXA+6I00GBtu7cV0D35Zluq40/tvSt/LD1c07XxL3pxMOQTcFSMwevCkYT6gz6vid1kppCUsFtltuvRbO+B+ZC0kWq3DxYFJQnqNeT4Qu085vyZNL2la3YpVrfD+6Kfpy4jRTr5cq26zZQHZNDjOfs8TtjMswo1r+YJCoMcIuxRKz3Bb7gDtrJ5JCHngJTJgnbWr+TjXqxP+6U5nfFOWyT7Q8VfyKKYASpcfux7D2znUrIFCm6IBcWL6Vri/pt6WPg1hBoyf1aOM4aJejTQLzft+60M9FdtegWnhjTa6Sw6m56NESxNTiqTjVOi0g1tGhDONejvskZr29x8YgJ5qHmnE+F9FUO8UFT70IG6j8K6sUSpzUI59utts1dtnEJ5mNP8Vn/br57QtJ+l+/r/zA9JyalH8sHcHN+9ROoVqZ93RGp8vlYV8AhOiA0XrzPdug5hhxkAPHlLY0rcgNIij+YjYpSSc8QKDEBsmkSEAgtbZXL/hCHWjo5miL434WmVLJEptYLsfqgxW1N1PVhXRo4JL/jZfaQa6il+Kl0VuoQLMK/11GOfBPBoVYbw3Nm4DZjOAOEmSWEUtuL6KWbPjIDwdcSnoaDeXdgaETCys6f/8QKrOfpJZ/SGtASeDwkyPvo6WiI6VVNUcutvVeou8pZQK+GDwFN1ObWEklKYo+PC8VnbEG5bBb/F3PTQozZ18Qm5l7YKDFVfMuuqXepRwYbCKE8DctLwAwNpXTRFo3+xcguXuMSyldKim543nSFKHqAuZnrBihg8iRmCQmKCSnjB6H5NEPnCUWFOd9wlCve1d5jCdqXkeKnsVFxYo4PciIB"
Data "tQUcXljch2fa1ayzA4ceYdRibQOTh/Cb8wq9k3kiKa21abv/r0Nvx2I2fvNUlMIuHrxOl7QfxARY2EaOQx7w6UuYAnpbwYWWfffm96G1bfVQRY8nrVc+OEyxNcW85NEZzrGNovCBwsxFx2Ubyh5fbEWEhsfgAXOh3Gbp4ERbf+Gh9kqmBxBhZA5An0R/UEZpoxpl82I9mzfanckF2tmzGDrpyEj7OAc7QjzINsqVXhYT+ByVKE2C6DNezN1/f4Jq6ZZdf8Ud5NqBd0QLAAAAh+oly9niOjBJcAYe64D28siXs5kjAqyzQLUogI8zC2XoZwNkwnPXW7TP9En/KauNU8Y1rTcfRGg1i3tgDEhG+cIo0YXT5ZiuZlo5Q02+AGbaKAgCXLPrlt2F0pQTa9GzTKwVIZkyIN9gOYjkLW2ZZV62YuXu3tkx3Hhe4/wcqolxncH5qAM+xg3vq4Kt3wQPSc5LjxKNKRJo07w+dP0eN17Fdjc1ZExOW3PWcnUPLdaP/iSQdr+wvD1GQbP8XmLYoY6jVJWVf7Y0hPv2/w/1ufuBWMMP1oeg28PthCZDi4bNYO1sL+CFlXDwuEtYqa6m+pURuvgg4ItAzNAm4ptQpHEjAePOHvBzulh8ikrPJdoC+jLpKBwK+zVy4vT/peiegJSrG/wzeMlkdFd2bIkkkkux+NaZvXx4541/iUOcAxutqzJAmcGsaaoDLedznFpIgw9Yz/TN298WrGxwZcAz9ye76scdGMHq7FrjaRW8hZjCYBhXlgKv09xPcHwAYc2oe3zcUp6Vc25GnuI1QXxN5ckOd2dxNY4mq/8COb3ddMhxNncuHYnxRI3lpfgg3uwd+Fbd6qkAERDE9Zpf4jsdKDkMJuKGeGeqL5qv4bCB4g9VDVRr43nikI9QWTyXJWF1g+ts3HejYx23HZqrpFvQY+PEBQvzFYlKrCv0w/c813YBLjg8YMnzxwnE8zRRJ741TTNDE+prdnbcdfNVE3lG"
Data "PmXid3tb3stGZl+pllXR9a3BeI9aOgx6BQzB57MeqLfuRsZnU4jx8EeY1r+8ZOvGj22IeOJACkp0EyO6mQAteNO1X0PqakdLMDW8ocz0gq/7vFlVPl8zstUAllCyNmzYMuu6/8RWlDr/k/OPLOIbPMk6X+Sm5OXYguG1QDVgu/zZMneg8cjecXJIuTG944vMUNOoeRAbhjP792oB+y50AprH6c1B9qtXuR42UmD/nxhocYEZTxSYw7rbk4nvE0Nx1DW0RQHrY6OqQmtE3q398gykgro5P/VwwCnRfTFtkurs1w1c0L69n60vL7VxsAKJzq75/zOGeCmu0GsgbVBTunjdLtC89DRSp2D8BDgURC5vo3YZFPd3WKmDA8Y8cgdUD57C5J3msk88O9C0wPimK1acrHB0qIOJdGkmjF7mCYriUDAPJXTEgJaad96Ejkm+YyL7aJn9swvhWZPeGVVMkMt1g/GxEESlOctWA4lsCvjKWszHk/B7sRU/SpfMbuql7XzvpHrE4/fIXtx339NWzyHVUM2nf/mV3qG2Qz0xqR8LgmtoThywAIzvZTriosdaFbFIKdgEaI2OrVlhfG+bRN8MccqaUoqzfXu/GZ0wFLMNyzZgEA5A7J/lHUeoz8Rg/QCLQlkLu92wZp7KolpzB+Uex1FN6Guj0gR6NUDsxRmkAsfFVc/FOv1RMJ2dpJV93MyiUxUQxX7SvMTDt+X/9djdYphHcXJScI2BaRVRXaCyyI5N7tMpS18rL1szuHG6Nx3/nqATWbtLvV0kEvBcgAo+bNgDcv2N2cz8kUXxK4Gtd22RvmwvA6oAsmek0FCqw50biW7MvyXJ9M8TFNfHx8fh7vhYZ+8HpjXq0fSRcOrVqADkk9kX2pMSU/ssthaZRsD0XDWglwQ4Kf0KdM/IHbmGi/083QZbwNnN4cqQaZNbkm4G0xbAdhRjzZ5I6s5pCuyQPGmCTO4I571JucvoWAjrp7H7Q/aVsFy3ARNx"
Data "43mIUWF2SypOzAXa3vOwRX/3ZJTkXWItTtwD9Iz06fEEO5/8O9kWf4iTDdXCXURqlBR7vJ/qsbKqiaRUoODhNI9faFXbxU+6XF2SBTUHuTfVw7UW5HlSBjuQKQKJSLo63nVSlBkjaZ7usd6DeZwDOuyYvfyKW9hP5ZBt7btUhmGb0nVnvnAma/yq4CXEfyZvNMeAYqfcQVfHBT66gsXOiaPXdTLIfCup8QOu/CzIjWuctR/WGYXSs8uXamCYbZ+4DF7MrkNuMBZ9+LQvjXz7ETvnIESXMpgu97gMFh9L7JWMxQk2iP7QHpHfj3gzAEfN7QgjGF29Ooaw+l/uCjumFJsr70V9KXzc4by/yARirZSlDOTg3B78PEN3j9Dk7n2yAAdF/JBUSmoueScen//mAAmxpn09v74hrcNzrmpi14JV5nNDpo4eOI7u33CitdIE+Uviz6XH6T8AjCl1aC1JeZEzBr3KofaLqbsU8qFAUjbPBwnoQvl8/OamBjbBy3EpisEsOeVIlk1h+AlgUCXVBfAQpj16+nBfHKXFKWTFMhWVKVW9axv127dVddjGjKY1B87GldkelcQE3gFkT2CsHJ18VzTiYaNRJXKDVM35bRtNaw0TBN8e9uKq/Du3mHZE348J/uUg86XbtYBfZMl1kBQF0V4bNMj3jH2Tf1lCSzMtiAUULCfyGih3OKyuBwpnK+IGEhMaPZhPhnV4QTdjpPSsHjL0voQiunJgre4a1Cf415oRtvIBuX86L8i2z8j8c+yvsKNcscsxNrvnaCgp2HSLQe7DaEwGjJI1sdGNes+L8lj2OHanYoJdCDSC6WE23DOxjhSgnWpV1bfVcu0DUdyB5rJ/L3oo1TC3hiQgM2u7cBfWaacLwBQwteH37lQiL06K7Um0nmU5Yr9qtlpArNCaxzRtM/LOgCGyiZ7VccCnyACdKiXazeAvnToi5KqQc6lElmNqW6C6PDC54D9va775+u9ImW7kro+BDHA0"
Data "0lBgJ/2h3WYXg8o/ND/6uBFp52/g/xsgOX/7M7W6TxL01nia/4JywcPvD4/HEhXhFtpyA/yecS5Vi7Cy8CPE5PbTLfYGiUY0H5tG0umtj65KqtKRT6KAHlxXfWOKD7C9znkS5xyfDKMyfDS0vOd75vR6XTT/x8+a5yAqd204ZqaqvSho68Lf0okNJZC3GbZHMnUxZmmQ07b0aWWjaBhKQEWWjNY13uoh/Vita7wxgJdTao07php7f4xUJ8y0irVrZLeG5Fo2JMy2uUko4J5jbLr4gsS++8JImPshVxrwGKtlaxxS/psr0Xw2xx2dZSR+8sWfNkj7sGDLqcAmbwuat77mbBSQ1KOF9J3gI9vbxV92e+Zlb/g+7RBNITf8ksP9cDoDHxhV4D0UIOafdWkKkPb99M0Vd35sDEOLcq+DRXGW8btoiwqHxoGWNjcXowdcMy0cXd30ixwTX8vYoM1RbLUluRJuAbdO2+0X0FWRMqqHbC1vQ94ZlqxD2wm5JQwFHl0cQ+c32hvXTLPR05iaw1s09zMsCwR3rowrT+rlgd2HCzICXQ3C5xPyB+qmumGQbM8SK4gBEVo8YhJ2LafaBd8lbfBnTyc/DGDSt/BwvmuN4UlQAHkXHTE0F17q9Jo8ilTQX5yqj24voPDd12VROE2Dx6+a4K18WtxIMLdMPUI7hUXCEOCGuP4bkctUt7zQdvNgdJUzjF/IdGrn18cG1O3c6FeZTRTiuXopDbR7X1tiUGiadr4kvlMrXvfwNZ4cElKXx6cL/pPtvS3ANc+OAz4qNvtkvwLwNFNmKAvjbp+25TbyXt/RPDKloCW0ufC5iAlfnz9q0q1UBSH87xkC90tQXeLLgrauR5RyPi8rU6bdNsKJvGDcDQoguf/HMukhBlKoZJX7FvCWmbJvN741gTp+m0tXRuPyfgMJ3dSpmPyZ9mfI6J4uqpKJP7Bw/9t6dhJ5nk9y4DrvZ0y5j7j26QSVCQ2d9oQlEUe4enmk"
Data "D2M3/WE8zNlxlXBcpAWRHhyu7Cv9ApAq/zt+v+UzctI20QYFAgBzglaebvIohduhKEAnShp86Hge9yKRvrqTMyCjLQBruevlmBHrmKf0zgTPH3n7PUmvXnoHsdeJukJDF1bmj0AUassxlO+YecQaMi4nHIs8BVJzWFuQcfcr3u8lK1h0AJ+qkl7bp/ulPGO30Cd2df0dsT+JAKFsubno4P3tGrQ/8fcVnWd+GS09KCLiHSCmiC6jnYmv3hYM5yv3W6S7q4VtSzQ2HYEoHRfBKl7VVSfXiqM55+4yGph0DYDkNgD9FlVcZcsxqytsZR/2mV1xz8Nc7tCLg3jLiDoxNGofw0F6BawVTwJa/3nq09LTD8UIcKfS+lgoBjXhwMXJfLizxwqHszyQ3twaElhIiZJT2huZhmrBLJqOc+TMmylClynkOwnzF+zAwCyjKeSoTN0FPOGBS+4pzUTPBYFgzhwYolQc95GF9FwOXl5fpppwqxseJCkXsIzxbkscriKh5k1l9xq0kpRrQl7NT8qE84dBbDyw7WHL01ebF+ecbrb4A9NOnsU+xEwvMYkWQ4gszH3ZdIKfAYL47P0pk2s/kUoTdKhCZ7oO9jB3m8k7YXnYB/0BnJi/jWL8jNGrbripAZaBhP/bNj7DVJawPyvrr836T8nVCXdpuMMkKjHJIMOVbzeaaiqgUC6KJx098zn+a5gF8sIJ2eMhe9Y8BDnEAlNQKZWVEwD3piER7h5YtKUX7f8cdjtfU9odA7BocZmPzlPD26mWip15MG0vT684uX0T/6Tg0rHJ/ucT0S+hXSwFOf9eqpSSpcfu9mKDePK/yvvX1oF/+AQVvRR5E2AwnINIdKeg8HS7T0WdyZkxvGyzexemzk57oLPylfrfIbhYfoWZc0Ih+tUySoNbW3jSH2o386Xj3e86vqaxdf0+TW/0lo3xqWXcf+DqIZjUlSqpy2QPIZEYNca8GA/Fut28THFNo3VlJoPSiC8LTlML"
Data "CYOKymlOWBkuy7rXaLgQWD3cAx8PN9ZukwhZ64+C20t7Gj1OUvXcxG7exMc85FisoULCBHy+ZmkgpCmz5vxJaqqFlEwI8l/BAzGSGUnluZi/kVAU3qFkWG+U9aSAgchT52nNXkMvQzlBvxhhyng0FyyPMpiq4caGEhkowB3ZX3ad5hHaVdWLfnLBTPy9pjRbMNNrYOwF68ADahVg4+2oZpi4OoIjfgU90TQCRX1Kwu9YIJxo3Qh9MIib1kIM7AjMRsE3AuVbg9/iDFTHfhz/xxEC7rhKuQ8+TDSLGgAa48+9r/NicTeBj7UzRAwI0OJtNrZQFJCsZtgRF/o8hIC3h2sMH304WMLK663SsWyajjCoYDiTuJCxETQHfVyHhGu8/WiDXkLoCfqEaafdvQsoje/QNDs3Ya0ZhsbutqeI8R6Xl1O+29hYJxe51DXZBhjjGdBVlogSADAigbHp2Luui9jqBCPgSf2osD+277a9tTNdzwqaA4wbq3SO4spi+4TialL7iWnTws2+Q/Ux2O7tKtPQqYP/xaCzwx5ok//Vzu0ni8jsZ2gA+ry1YaL/fSM33+hnx2x/f2IH3n23ZUSDFne0wJAlG9+VaaHY4NcBMy8Kdf+HGw14F9kXldYeyaU0LGbu+r4/WrewX2A3791DFmrPl+ynHZO41SlneL4hHvt0k10v15Ifi6wW9uT66kC0+gF380TyVwzB9A7C71aq43zFg13eEKf7csI9XZ9tlfefqXEaJ3/C80j5vJOHgHj5VCwNp14tM+gO4S1AMYTtSvcriPPdG5az1XvHQE4zmJaC9jABAYsMdIeS3zddxrhj2AUCfKRt1Iu3Sfw2SKmt26gO16LCJJAr/uCXda6QGKkzmIAyK4zVEq6ndHt+u8gXbI6jo28ujVtwTLeBNfCklYOPNRaR8HXrdRcPRiorBw69VgjkFq5WKI2jRAjVrLqpakkcqVzq8pwEPiy3SDKackpClpbWxaPcJH9zFTUt"
Data "fiGH2S8+j0IznAn7dwvLUaNQl5tm+EBgo1vWWUIYs/cvGgNxLgR1VbukUVauZNfyL32PN+Vh0QbLiVvlZNNcEX6WWAG7u0j9VF84fq8Y2a7ZUMgbdyyiTu1c/Vhj+j7sw9Ei4H1SrId9A62+epMx45TzkhLCI9ZxzNEH8Yb9zWrCefKM8AddLVi/tlOZk6rR4Y87wG/Z8fyx18uzmO+W729mz3uj0BCCAMOZ1DaduOd9paLwDovZ8GCPzTafv3kkg/KitgLUz3cwlYrXvCjaGKKZmTXgpValTHB6gNaRfK7rF93AXbOmnbXDVaiqZSozp4cP4E06PiCFL4NE7EmuPLZ6AGO+tXTDwoaJKuDQ+NpgBfzLG7+m0OT1IirEFavFZciTHRpwmw2AH8iY71B1idZzVH77QwXMK98X0DIJOHb3Pkuv3XEiy367adubnSiWtW4bnb3oow4faSAcVr9h1T7kL805W31QWIhrGhYT5lTu4SzLz7zEM0FvnjtCaNUZqq2AkcPrOEfVYckR6APmWwU1k6tfJVQUHY5Z+zwY74jCJLkVM5nNkjWVic5jwWcij8jb/byPw9WuovvBAmqqF/xMc5OcdcsIlDe4m8QpYfc6UMNH04pR3I60BDR8gzNRKQHY5DwFj1PuXBu2WFQeR8RNuD9gOtbD8U/INdauDYc4Bw/JrgPbgaJS71wEMB6xaL9L5UT2SsOE+PRJjShZpGuszrPs1BXG6l+sfLZZmO6FHkCcl/Quk0x87rdrhD8kb44AOkytSEJeZidFlj6AoUEwL50aKZyh7z7Dtjb9nTS0RT3oQnuILHSnxW1miADwfqkVlAwwlKkDcANOC8w5Phl6+zC2RPM5tC1YpVrQ44gJucrPn8K2us4IjYlx3f2Ru+vc9MtqGVSkPqyP1xOLqAWAikDogocS3KRLciV7mXVkM8+KzwXd5U8gf6jnf0XIcc8cYIVE7+XMNyjMOrde9xQgAu5QUAGG5AZllAG+"
Data "7g4lY3y8iQFVlZBs+ByNkIeaW2IssK7Zfg8/etH/n02AxUhYdDZsuSFw+vQPuYHfkDd1nODD9vWZs3VySvzEGS0CtNo9YAmwRq8iX675ZSDyZztDAuhwUZp7UxEfXSunsg5dGWArG1dV9E+41GYOi3/PyXNlvxQ8/3R9byi6vbFGCQks8GzCoYITyhEy0Ry9XAlj5nlTdHZfFkaw8Tsf81u882n/bFKU9QVUMyCVNv4tcUIkvnJFpm1+fva0n7uZMTNP8waBccHQPvNM5eBQB7Vti23nc5o2btHguzvWqBzmQ3WDZay0/jzAtWFJzpGl2i40x7ymylflsa7FxE6PMXrSI8R4U3fc9RSmfd0RqjOQuMPHnlOm8SJ/h2hZLHoAOcz7bV7jThHb3L5KuCFsFU+mCzf1C3CoMZOeDY6tw5fsu/D60C0yO41tRB6Zr4s1AV4vDRbDCVjaDgsDbViEt3ExzEjb3nnee37TF3/3giLmgnYK3GyFjr7BRCR8zv3Ctmy+3Lk4MYzJudHw9LNPqqeI+f1iI8pGewHBZjRoKy3+gRPbZFyBD5zXTcAI4SA/ILsusN/uwMR2cpZKb65PXcaj6vJXtD2QOC1kwl4X3GNBYW163O/wnqW7ie9WbDo/xnwHSHFmnEwj0jJMx7Z+V+rQEUAF87FRPorSpm7LGskYbJk10lN5symuNHj57ALy9cYUyyJzFLXhtLCAR1GlRNJJsWoDtIn+1hLys+CVq0ZEa88ns3VFRxojlcKBZ7J1K0WOYO7BNaFfo8nZ6D/mqW6f6pNqpwXjWL2uMPtYCqel6PU416goV1WgWdFn6QuDcpoNDIRf/peM7LapIvC6S91u3JA8xx5j+ZLVzRipJuF1Av+vJx7ctpd4x8h9LYaUMhdRSxCsicFgpHjFj/OGTMJzkfAR6OC5KW6mQeOfhJBk8Lxljfd48/ED74nxA3b68k5/ZSnNvkhJa2g2EA/LL7/9PZx7h2dZC5l9039A"
Data "D+IMsG7Z+g12V2xhCwQMQ+v0pji24vPUK+wQtl7pjqKT47G3KfDVXM7BrOtYffLlF0KaVglSC5grj/53fE2MUEPoIYBN0NGuHVwVXHv3hKSiPx0z0GtxtL7OJOP2t4I03+k2DhDo4uh+aHBl1D8VJx3uFmjNPPHeqmzcU4TiWVNcQg+76+YRxEgfQFY8HQ+R8BDJRQDVU6/kLXld/vDSE0fmoNDKgoCEnUaBftHNgcQ4XL0dlCRdkVXvsGIje38VWRhiYmt0bGAjJsEVfn+VXXvK2ATLoLhqlpjXZfHx+beyAA4APQHHAPjz0xbTakqbUYuGS14Jsz/Wcuj124XuVa/LylB92xzclDs/mi7BWU4wleJFXjuK2g0lS4ZVjj4AYRMBs6OpD893jeTcxFgHuMHO61ecLCc8z1lPMJSAARQIX5u7v9JyNNHy0DFMPXaXRdcZaGH0aFqBG7spDylSwFhwk9iptpEv8l3fLaCFjFSduzjd1tTbwr9/Y14GbGkEgI6eDznzWkim4qTMTyGfBrNhss0mGVoNifvC+MHS8XgwpAXDSBb56vJmm3aonOGEsOaokEuBnR+bBTsUw5M2TaID3tjb/5vwIRas+u7gxL+PaurhSTMVngY+0K1a/caZSbw57O4PIEfhkEgfijz3UhYcIWzocAFhHEXYA50tr98N3xc/8XAthFuREuPg6rDgmy08DF4qM+b8TF6jh+49lt7dzAdVRebXQpz4ACrST0+je7Npt1MKsW9bV+Qlz1191yv6QfTAJ/p1VLYwn3NtL9cyQwFrG+Q7Tgb3GTtxISk5N/JQrXAcTvxPdQtNHv8Qz67heyptOxe/SbroCLZP4ynJ4Avk+NgW8VYg7/feyhYScBR7QOfUvG5pXqRO44e+D/BXOz+h/X+B7gdxRms3mpgR75ZxOTBj9lcMTwVM/q+Uc6Kw4G7qetnlJaBNUOMQHf9n5vC7wHLxOVbYjUbgAOBm6p+gBAfeI7RyEWeH"
Data "/XGCNhpXfjyi15PP59lWgsfX/H/AUzY/U0hEKCBg/f/6mBPZr+GFTtjpTe/v0yCJm508uaiwd7ZnLbOH0qTvhd80fVkqWgAEXlFANqnHzHTLYhjthWEbcNPD72gzj+C5YmNgyXPhxoK0FI5gyibuP5KPuMu4Reum341Dlr5antyaiYsc/FQKCrZWFjcO/IpYi7LHE5oUhHLOaKvUbO9XSsEJWSg7+Hjdvi//hHCjUG7hfMWyMNK61+uNgNKpBUm2Zopwc5lTYdiW2RZliJhfBXlpUucTnhXwHYZ85MPyS1byox8CsG+Pxea4HQAAWb8fTl71bPtcYr33/Czj07yuj3klxkef3HFiW6mqy1W5o1A4r/6dSVVUtGTCOm1V1V29nozg7JT3FSKxky8KgsVPOBHYbn+fkPVfp/o6SfYHFk0P53eRlKdaelh9k0877I1zmRlKfjnyFpukvqlfr8pZBIyvdmc0knCsjfMp9lSRIBIpe+ZFjTdLFk4/eLILuaLAwp4nO7NNpLedC8IrPJ5i8Rv+SA5E4HV2B+4Pe4oH5NbNtOq4OB3nRYfIO9Sc1ir9kDbp2ZC37deTgmxnYqwe3WMBsb83/Irf3jYIfGO7GhRjTm2Y7fHN1Rb5nDP57DCYJfcm12zjAwEP6JqXdBU+AShOUI+4rXIICu6JQkOb8Tc69LOBJ2sJel/xgJw+DgTcWF5fdCyYaCWffI8cVLpW+K/hNzChlMAIFjB9wXuhxVbrQfr7PIdbg9EBAKXqVCctFBX3o/QOzAj9CTc5MaODM8ZYMWzjI5Dk9iHL6gaO8XUpP2XG1wn8TVh6bGJ3iOEGirvsWh/Y1eeCNhngsVUYZJ7tTPB7RC+MTriYpzJZmWGJESBr2BxMGkf/nFzizdhGUeu7BUfDSmg9RbwJqZGD4ACMJJJaDMQ3WrQZUq7w3ZDTnuAzv+7skPPIw0LCkUuZExfnh8sjAa73zs+Lq8QqGX/n3cKVEGhMQprjC3GB"
Data "uros4591llddSyb2uwMudPJLecKurcG1xwX4mOggu6RidCnMN1b5L9gTD6xyyJQxx2eU38/KbHeBcvbzJmnQa81mR9mFcoyn27dYRE1qGYV8T9qy1qj4P+3zJquH3n7yLeu7hd3WAgcdb9+lSzRkP5wCwke7hoF/xAPRXon872woIkr8QPVEga5GKaQGJ97E4zKKWUPV63BchRdaPT1ZA+SlviP+Udaml2RDwzEngrqduZk6l8G0AlyxfKysDSwH6psHSXv9nyvVezK4V7cDAtOd8iwVP3Naux9xGhSdMPiA5QPprF077+ySnmiVTTByYAbKCHPGNsUOkiWOaj0rGwPSgMPXR04kQSP+1EIY0WByG0ZR0ycbvTyeR54ACP8Cjh/fu39q5XeysQ3oXJ6dbuuYxTP0dcQgX9VS0ghX3h5PGQ+jm9X221b9gutZPJLEt2YKzQmstHQ+B4QXBhYhHW2bR5SdcB96Bmo8S+rm0QHHMJXp++ygfK/QJsgKIN0pIA9hbTp3F6elSnUKCHjCFYBBFKiG/YxNKeZDo9MYL6ExVxi5wuEsMYvS/IHGrII+CBlyZOTPWHk8OJzaMRyrsuyNNP0Vo+xNZGB5uDfdIsDEoM1Kq8QH2o7TBGnCNIpwqmLsNz+350Kkjm9Z5fBhwj6P7ZDO+FShtbHD4FwELHee++7Ne8rhGHynifhHsKDXQAhV/26cmdPJb7CQqyLkNkLOVZah0e4uX2KdU8ymlmT8RlmPcdvc4sHf3sV5MKYhwHkmvKUy5eOmbDvA2wG8QsXUzhmti71QQ5I5cMlJfUeYjXqCJLSAcG7uxGo9Almns9Dtgbuc7FKcQz13R/ism1BCMVAdhR1GJMQWPdnY9lG94RSmZVxvJ0waqOtrPS7gsDOAb+sGEMvSbhPzzBghThEUybA/k0Z50Ww0hMc5NPiJsIvYP+tXI6tuMdQ0FQhzq7jGEBKkMdZi1UVeXXNPacc2nQVm9DicMb65gBXs"
Data "doSF7f3Cc92Bwvt41JEv0a98yPbjJErRwyjefVjfM/1rKJMlmEQbdI2kPvYoHh9fhlkkPwH0dhh4YM7pq7U/wqL1jvxHgVm6+TTkcUUVDo/iby4YtEpg6sfkfZZEQ8tBHLJBK19MnfFobyGaxLTkGdD1scA6HA5e8hCwYGLkmra5vrdwFrTJwxgbwrTn+5qKlb0LcYBp96P6sZ6n7XWQ9+OkA6sVbgMiPaxA2z179aOtQxkygcnKNIeFki53A82bSVn3Du8LdmGm/3U2V98aQswY61bNf26mXsPBjpHWj754MYs72a3xgj2wg1dB9crqmvjiqQFmdHNxF7v0lASLq0vw1JsZRIW1E+Vg8R1dM7IUFWLTbCd20OLMM8zx9iG+8wKYLfKoX03q7lE+vj4WT1H7Ob3pBNYu4y1PHtonudfLM87b+69ngTZGtEuOezLuYisfLMzncFmMX69vMEvZEdkg0jn2YqrR6cX216T8rsFBkDQoZgYz7v7Dk+rgUB6FWFjyhKRoMCk8rf7lWN/tKzVpknUbluXpfzGOBH5tFWQ5B1wNGZ7p8DAnwVFuYQUcuqkA68ok4mJG/lHjlHzle6IdCbIs6p1BOT/B9R6sGPm10y/G3hM5vgER0yVYpEV8k4CdyBK1ij+KGvAxBNZhJ6Rm/u0/sKaOnL35KfI+3ftry7Kd3GRM4YtaPM2pWoH55pHieDdthvjwZZ8TCKAGogAAE6Uwq6AABtxaBR0zy2AAAAAAACXpTLA2YcVU82dOrRQMmIycwUHhnCdo8q3loSkDKTsvloSkDKUuvSzvRtOnMWELXF66RkXBx1EAhYV+x09JxIhfeF3BHx70mkD9dR4KLddsyiJ0ZGQ/RXUKba1wke+kT1Xq2ERqTYPNHHSvzBmL4Bbgw2qcviamNW6pg7tR1o7Gz4X7JhG06j8KQP2XlxXj53FjXRORP2/vbFqq5U/sWYZfoKQfgJ6b7KclagY4XVg96uvnAOy88hjo"
Data "LafZq4I3wjUiXbuATsBrdfa9UIOz7YbRmzWDtKI0cewLHbHYoFWwvtt3d+9WVjrySWDmFYxrZlhBS/bdqnjGtZwyC6GyPk5F1ITs83LTUGKDNiBlSh52Rr8o/hlXPiJc+ffVT9IF7NhddmWnvSJ5ypzdH/HHPcuMFhS4CENH5lS+pSu77YvVg0oci+YXp1T8wV0RGatKs2Xm8eVS8cZhNxW+jjfKFfC/ziTP1rNQOO42x+1ScwLUlzlxPS5+55S5W4mUUZbWQswOL6SpLfBoO4O6Q16D9cODMblaoKiXOSGAsK4IQaBhHAAGgIR3FV6r1MhKs+Ci+YCOuQipOvYJUby1Te3xDNlNSO8L51/B5H91fb8gM6urGAFGEBmYiW3loSBw4jUsPmTtvE0w9SYV+3uj9lyXFojROKKju9ceUch3WdM/peP3H9HDGrK30qwgETyrYkK8TVyovzuEXqFIyYbe8lm/7/ymf/DurHKYG+gpVTtyLsCO4KGqjv09A+9VeK5R/I/2VVTu2jrz+N0odtb0qFGZ+1QYJ10+c0a5fYCpVqQnwtDPn2bAQa4dLNT+ai2GmyJrHP1/cKb9bS1A/V/DDCuhmMdgypKBXxPwmc3xpoAmYanoeKm0TCjbQAA9kz0qShH/UMU7BS63376Y6i0SalPV2XE9Mp0HN7liX87Ja9KG7CLxBdxWhaocRK8UnpNG90fZCvs33+lZNpffSWm3FQf1PEI7NbjEiLtwa8BLaA2GwuhCqLev9xAQn8Y/cfQx+Zg7iFoJMhRjEf71AQ/wm7wsQdjSVyNOvtwetuUPnBEDWb8e7Q0FvF3r7hqnp+aC1/HKDIFXCSel9rc5NwcDvtmh3uL/9bjBEipOHn8TYOGqNpW3HTn6mRM95C6hJDpTih9h3P9kUQlo600H4Z0o3cOQa7XqdCWRa/89FEpJ0G6IJluGdtpg9ozo4976q6Xu0I3FaolR8C/1GhwqPnXfdVd1mwooZw/Zt/Tg"
Data "34q5AkUPbq5ch3H0dXycCcaPmfDIPYh1kek7VZ/aNwwzcA7WvQ6nio43L0WDaDUeExBmM/W5Bfg1FpatqzHodqLrvmMfa+FHpkK0vZLzlKOoy+EfgvnsndWfQtTX6AGVWdFAbj2S84/IRxvqqtnQvm+C7eTz5S9dK741v8NOkanu9BsEDa536w9nrbmsKUydx57o9zZWcEaV2o0PSUSFJ9hYqN5KLILOVUobwyqjm1PhmpB1gUhEEKE02zNK+FuSR/ZCYySNnF1id66s6c2Eft43FFwKW4PLW3OCY2yMMQWrqw8+w3oZOk1YP1Iy9rB6Nxte8r6A3O4M45soDSbc7+NDCzNj8wbRkt8AAtgaCAgkP2MHz2q/GpF8QILpOMRZqNiTU25s2qaH4UTpq82FqhnbDldtq+Su0BYoLmhz/sbTC/RN4rOEpUHHQue5DiFF4jDje1eDrqdZr6hh2R/C9Nh5YFYd5x3fzeqDJyAAua34owtRL+7tWKexXKdXuxcKD7rTFe+ag/R/TJkf+BJaEqpLdxwFmEe4smEN6FRY5QRxbMrQajZPpEngcB4UAq9UkZKvuAAOBGzAV78Voe1kxV1mBvPeRuwrMWr9SyyPzPVoXUNQrvv4ZSzGN/9BbSWFNSC1M27M1ZcdcUQI3T2M/4x6eJ3BTmCoXhKhy6NyrasNPuuWmGtw+00Ld9m39HdcziXfdw1szPouidVi7zOdMut+b7dGbOATtwVTxVJxp4KEywhNFkEMwC0LZcAQe3lgtBvVIkAmPPw6L79aDH+suOWsuM22Uq01RHc4tq/82RqkDMk6dcSfSdvXqrSM3MzIP73jw5NTudJaE+afWy1ydlAT+IJtaeeCjJMzLVLlmBVV3giAuoO+rhbfQka5CxMqDOmFx93POqnhBFsNYIrDKKxLxhcAkEr2UU3wT3x0k9+vc9kqfYUzqn1+Sv2b0+U0sKmzCl24u35wSJW60ippm5zdDPZxQ6gL8WBVnCJB"
Data "VWR7mUx7acF+Vf+E4qfM+XtaKKv4LXO/PA2muXbLc3P9j/TwrkWzziuy/dXUBALcNOftxv9B/Uiw8gMyNKOxKJPZC56X7im+9ECvunccUaZ3a5fw85EU7P9iVHPB16Lmk8fBQdMzJEkE/yUjAmd5+iFXWkmfR2/ZAmy+10Yx7f+VITxxwVfyTSYSBbrzGwn0MZfELJ4NTW1kSWhQbADUJ34JDLaRaldmFUiTb+bMzgz8qUu7g5blR4ITtsiU12P+GiOapQeo4ACVr41Wem+VSwCRi0D5HyOkDMejsOLbFEP367x7axfVIRD9NdBzzGPg+ky1fQiKzPX6RpjXnY4+Gh+kOGINvk9I6Xf0qltFE0/ptOel6yXYvsloASqudbhQQCNKny50GqwXOuIUmYLa6tSkBLEhKyauJnwkNOShbXftAWcvaL0VPvkNr5+Z9Jdl4CjbxWyO2gl4dshFK/WEH//+oLwR+5V3BHOh3/Mx8I6ZPSBNat89nQCRMMSVhVwkxshceL3Zb/B0jW8gaFU989/uplVyO0mzcw6lIfjwnZklBe9Zp6fg7wcFa535ZXs3gKJRXZSN2AstwmxjHdQjrJeIBB0a2DVGqOnmu65t2c7c7dCXwvHCIwlhJSGTG+JzlVx2s5csQiIg+54RIBeRCRGnT+xZvQAu+30u+TsOK/LCr56rwj/EpC8o/fb3HLEq2L6W8PgxKMjUx4EutpdOwhfP7PiVt84JkfXdG228n0PsBUGPbxeAYD4TwglFGUTOt485J9N4kiW5zLgU8ngYvmcZVY0tnJ+AyqALXQyi+7lT84/j7iB9FLDuYbDfBBnppqO99rseIqtFKUnljvKtGmtD7fIh8jn4vMmmTbIw9aXP/oEx00jY81dyg/xNGenFBSPa0YzO/IdyPzxR9ABzS+/R2DtAKovG9B2IJ4q8/cMygL0kxmB4qSnQ8K/qLbdEvVxm09bL9rYK2fbjmGnyJapVx5c/lAA6V+ltnsfG"
Data "WtCraUoCYJdoGPQWKXJInvM9Wt7W48mqpT0tE8HBhs9X42O3LXq+cpbQ1RmLh0cGhxVFT9Jsjk3tpl+MV5OINBGmfr3MChpCz47hcHIVM6PFsF332ElcegF8ql1CvoQFCtC4d5tHhuS90d3XTfNsYbHt7T/u4Z/O2fmG9zfgFeO63BODMOVCSMDYNCuO3RyJJUM2Cazn5AceW5aq1/5NeUCfEcvUCe+eoZdj4tf9ES6q3CFkQSC+Ru/gAE3Uh/HrrL+/zSMFlqdD7N7TzcIqTdoqdkcY+9XzjRDczmMaowXh1NALjQYHzP/Ojjt0mb5bHORA8am6V1q2VH3VopV2vF98mcBwvZ1zfZr/NMz9DW/TywuUScwVP0KQzvAGFGCRMHrc9RZDv34vwX7r3WJyY2aIwgKtreEWWgo+Ph7cXpKBqNVcJeqQsMMI4Lla5aP9yrMIuEy1tHQGZ0UWok/IPYW4jZWN+dAk/1JTRCtafWF1qRtr6vBUEGAUoas7oFDBC5A/wFRwMooVWfcWx9Ngperdl/IlvGs3t27D19OWFx3+35b87bRg4CH5R2CBLyhOTXIsfZQ304PtMTAKyIDNTFm8FO/SgpL3TpffxfLzy1CM8/VXKoiZT7Ie8iNZ1i6aw/HiznVocBsEeeaqh7l1itF/A5RSQ4LMEaw+wzZ2A8ged042ikmyGcbB+4QKFwsJQuITut9J6h9AI5/99MA8IiYxo9XftU+Gncv6JUlUhKAAd/4NQApuzWK36JFow6gAAAASPoeDFXhC4frbthVQMCZ386DLODIJsh+JHIN8xf48nUY9ll6skJPY0Exl7fXS7RqD34zFu6AiiTChwmvlYv1M+7IboaP0YCn5zueEZYuiQhluZTzLQo0/hK00mov8HUkFT5+rZeBEBTBVyRNIYa3Y1THP+Xv4bT2uvVyOs09SFPFGrUuIkD364832bjcmz0+OO/Rp8++z9ukhHos59yoUQVHr4SJz/xPIFTGh"
Data "+D9mMmSYFPaQ4rjrn+srB6P+ga6SDzAgX7I1Ro0L4XGhYu0gGYzOzJUW2yfmmRoNMt5BmRN2tMyH2RP+0donH2B6lSi3WZVt+NziZvi1WTL21WP+OVNCxSycyghdZAno/+JmZ5vYWG6ktaByAVaoHEBxVt0nrY5k3Lh2NxzgaqfpqWVXCc13OvadgHTMPbiO5cRvPo8ljPpU8r63QrTn5fNfMyODKGGJeLfWiMd2/a3+n4mPy5S1fWVx4oiwzQcAETKHnDY8E9q5NrYkOX3oaXFIjN7InuvcwCU4FTLHGWDyTK+3SvAVGFwfCKp/CfIJw++Xwl2yWQ84Yzsncth4omin12t8RxGbdYWSeknYNBfFc/PeMm0U/B5gG32hv+BRvkr9F7n8ZIFLgHthULmAJYlQ0IPqsKaQKU9FWEYe/l7PbOq5AvKHPkXvZ8UCiuY5QvuBM2im0zFEC/SxdNeatXsMXTRn7oLf8ykCP63QdrpVfKkMhbxZ9JhGtK7XwFyz01SM660+CNH0dxYalNncZIPA034FGAiBBgws8L7CayPtQNO0n99B4w4U1qw2QLiUqgLPRtw8xQNIBk6tMeGqSJvHmpZROH8U3Oj2V3olGq1hePrU/wyBghOBm4HZi+5m3KHQROP9dWMKpsQcUXVF+/ZpHox39OfS+2+zvKyDGqoNxI4fO5eW9i/L0NzrE0TuHNj66b1yvMkut+xEfeh0OGEIj+Jrg0BvKkU5eO3Ou8fOWBDN+21L9gXq1hm+xFIBU1h2dTcD/zA8O7ln2oMXFiR8Tri8HIKonAN1O/yES6acEh51Jq+n2VrMDdTrzxHS6oaR95JVoDKPq1gr6rsxsg99ddoYLalD8HGD+h1gycldrIK31c/R0XJyeOGvextTGoNPi06PoGjwPl7+AWLtGJlhmAkt0yr+gTloMp0EgHmrL7UQqn/6P6sK0KDW+3NrCXLC4A61Xl1T5juc0HL9X4hiOBi/JY5HJKK+dJ83"
Data "EmvCGyrCJ8q0Q7FrECUZWGMiaXXgXU7bVvm4xvxNmuJA38JeKryONvjL7yQa82sJ73C2mehCWg/YdXcXJIaXGkTv5j0mCB/cJlNb9vkoFJsEuB0Yr5IHwpugMMUXrxPd8aqjuNONvNpCGREWWrSFRiRvH331MgDyc1rgN/HNpLw7dMSuB6r/kpUXaye+HqlhwbKszzNC/pZz0Sg/VbX9guEAaB6hNBdcNBJDwhAbuXDX8VTFzRUvRx9OFRdKLalWcDRniPhmdE0YXXdvYtCAn2KBxePmTCQtExKyfDwPpAj0xPASeOrvph0hGGRtqWBC31AHbIch1fnqPbacq9uyR+WjkoHslOVoIWI0HsiaokiUj8tAlWcXofK7UmKAN9bdkqFWm570WnJ9abw5wDeAsuhTCNbqvtdKzJtSShO8M/9P2y8RiIB4PiLMANhSsL+gfe/hpSGTDquxD+Y65aUg02pm0z3+STocjCDdtlSjeRsClFcmRY4aciH2WJfFm0AOVgFpZ/oWv1qB28S84IpDrWYzoTLPg9+gjTIHYyuJWmzEjq62sYBjMMUBjO3KKukzFQa2ggR9w/c5mjzGiDIFeYepe8/OsboRD5ilH9tOOADj6YVzUvlBwtmqMNqKy4gHMRzJP4cvdZxv/EtDWQ/ZHvimkoYie8pv9UIWItWOp5PRWn2iw7uezRjEldMJCC2lOLMqgWdRlTCBmW0WidAaQpHmmWftrydngtYCOvassVmKj2p2hWYwYKyxaeL0Sv/StHe7qiWwjxf0zwyMU4I7ToyXefjqIl9uOOpYaDw/+6uL6sLiPuibbedEGd9m4wB6gW2Bw0kRiB+3CxxFkrOs9GAngZ8UAUyfeTMIzvMCaSw93dBk7EWH+4t4xveIvavQdXGFp9Hc7WVB+b7wgOJorKpQtySMTANQd9P/l4mpivjIsGATaSvlaLIwyier1grGzllF2BhIscKERZu1UNZNdK3/17LalxPbkjPjo9Ec"
Data "9oZxD6hnrm4iPEeoZB7x76zO/abecxy9/JhWsdrKKej6atbbtkGxPRuiFYtxtHCgwrcG7yo3To9Z3OKMgAUnwHNbZb7Kr1FX4JeJhnnAkAmjC90MQcKLzUnX5/nS1g1ubVrtoTqStdbFFrGMK0vwgedT0spwO5AwbS4wEkr32tr6lvACTemU7iQu5D/4QB1fTXyT4VmDvA+6OfRXYFHnCbQSnx1Sh4ylb4KqA7PGOQfRIrs05WuiRQCx/cZPoID+XJ+fBktHGph+/Rts/7B8mEXahNhfagfYVlIZs+AsbywM5ZAsyZYMLE3bpDY2MS5zre9Kvv9kQu6NC0bDg5rzt19L9WVpUyyQ92HPyAQhvD9PW7FwoMgboARUl+6/CfGTQxHn8Gv+xgDWzb+rDkE6pSI+298fTpb4kJ5UnX+ZZ2TsQhdLq12PvMf0pu1u9UGnmy78u8Fbtew0G7Y3aCfePVEUqxfKC2aGgS7MvfokOO+7lR8+X8ejvcwdYtNDh8FAPY2xVGVVbl+UQ7zRaJ4KHHvLu72zLKKgWkeyaWCfwLpk5ymHOMVsNaTuAkqfwwKXPEq2gH7Yi0wUGRn8C1SYiZcSmzG4FFrH41iRYTvJqcSKJOcM8E8SmFYDWaoexQKMlharfDHyd6XOSQ/vOoFCMgz7k84lWpKSuzicD4byQoz1qLCZqhCFrzXnXFgr5o33fbCDHrDqwmjJQA+X4QFAYQy9f7LrOhQj8WwWIyCemcVmwEB2aDgHdBi6vbAK7pf6YpCGJ8Vd9M7PQpQ5kzk+qjfumEdwfWjUzOkBNx+FN6N6oZPnYfwsZv2ruh8CL306hiRFtKb/Xhaa9O1DYPSx1lfuiaj+cI2jDpweewYUfdvS2JakVU4l7U08+8htOfVptKqvr0NDzocmDC9LoPT0P5sHSVIgLysQQBLOlGTYvHrFlzvsAfdc6L9Y8YUSYv9Hj7pEPqDcNHYx1FmrnNyWVnSQ/9LZ56XYFmcUP56l"
Data "Kdh3JKPiB8JaLWn05/KR3UhwHLSz+XEPF/KUL5S8Viv/GOfNffwU2l+QPtMsqMmOEadL+x7PI9PgA5cl9YITFZG00Km+fGkwBcItSCz6K6KNa/H2+tLK/RNCTwKzZh0C+YVeHz2THIOibUOnvzWmRmMlxjyzefkYBKCpzJTk3qv4xB2MKl/Z8nJDpP2B2SH3DgLxymb0qI2diuP0JBhsgvyIdW4Zsw62cQXkyZhxyjPAG1c3g/aC+WEvWDKj/wRcNxUVjvU/bwVLzzs31Ap6MoWGgrFNete/5lPpMPA5Q28EtT7z37KzVEHEpQUHxS9JNMFUBrhi/wu0X3b24K9SaYxGpRzRMEjhkLS5IjMLqxDV2wHiXRzx9uCJiFHVWq4ETfhqschlnDcFfKYgtmFW3XJHYXLckTDFNqgbaSmM24FUzsYGUq9b/WKYCc/yRsPKox1TCWPzqjY6Tn30c3tWsfMHm/bB7zz22Sk5ZC+VyZoVUxqzRxYI4kLg3qRWS0tEDSb8gd0fSUvnCD2olsKgfDpw5l61VnzUjb4skUHG9a+xtENZXD/o8vpXBaOapW3aGNl8KLSAaLDqD3v5EctP4mXkc3a+qfpb3HHjb9LhwJ3wHaVyQQBJzCqYgon2SZa5n7HDPK7opLiyly8L401a3c3ccB4loCZZIO+GNAoGIWnkyAI6cpPFGuNU1MXfjfQZtUMLP3/GxmQdkN4B1svmnzg2l2H4GLujqrXNpFRRIOi9McJAxNgYWUkWhWSTwuKz7umm6s7INPc28stDG3ArYHCH3/9cTKfFzY5aICAFLLGLyb2PSbrCQ24ltcaU32bMNX8GZI5uMDRedlRdPNP4hvmPdE++aEewNsS75l2YozEohYJJAYXL4telKufmky9xqlK+4Dv71S/ATv17y/DAB97sgey4CrAeIXOzv/S0vAShnaieQCNn/GkiiGY1gh2sEOwSPsQRwe1Hfm1KawN41P9PajvzalMEkC1K1MDb"
Data "wBr5YmJAAG+o45EVLZObF9g5VJ7q3NJnm6hCZ8DJ5fMSi+gxpPdW5pM83UITPgZPL5iUXwAA"
Data "*"
