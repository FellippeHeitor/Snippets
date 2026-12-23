' ============================================================
'  Connect the Dots - QBJS / QB64
'  Drag from a dot to the other dot of the same color. Lines
'  can't touch other lines, dots or walls and must stay inside
'  the shape. Connect every pair to move on to the next level.
'  - Lines slide along obstacles; go back over a line to undo it
'  - Touch a connected dot to erase its line and draw it again
'  - The "?" button traces one line of a known solution
'  Mouse or touch. Runs in both QBJS and QB64, no external files:
'  QBJS uses a Google web font and remembers your progress in
'  the browser; QB64 writes with the built-in font, scaled up.
' ============================================================
$If WEB Then
    Import Store From "lib/web/storage.bas"
    Import Dom From "lib/web/dom.bas"
$End If

Const SCRW = 720
Const SCRH = 1200
Const BX = 360 ' board center
Const BY = 640
Const BR = 280 ' radius of the round board
Const MAXC = 7 ' colors (pairs) per level
Const MAXP = 1500 ' points per line
Const STEPSZ = 4 ' distance between the points of a line
Const LINER = 11 ' half thickness of a line
Const WALLR = 7 ' half thickness of a wall
Const TILE = 180 ' size of the felt texture tile
Const BTNY = 1090
Const BTNR = 46
Const KEYNAME = "connectDots.unlocked"

' line states
Const EMPTY = 0
Const DRAWING = 1
Const DONE = 2
Const RETRACTING = 3

' level data
Dim Shared nLevels, level, unlocked
Dim Shared dotR, nVert, nWall, nPair
Dim Shared vx(12), vy(12) ' board outline (nVert = 0: circle)
Dim Shared wx1(8), wy1(8), wx2(8), wy2(8) ' inner walls
Dim Shared pc(MAXC) ' color of each pair
Dim Shared ax(MAXC), ay(MAXC), bx2(MAXC), by2(MAXC) ' the two dots of each pair
Dim Shared nSol(MAXC), solX(MAXC, 80), solY(MAXC, 80) ' solution, used by the hint

' player lines
Dim Shared lx(MAXC, MAXP), ly(MAXC, MAXP), nPt(MAXC), state(MAXC)
Dim Shared fromB(MAXC) ' 1 = the line started at the second dot
Dim Shared cur ' pair being drawn (0 = none)

' game state
Dim Shared mx, my, mDown, mWas
Dim Shared won, wonAt, now, iqShown, soundOn, boardDirty
Dim Shared hintPair, hintAt, played

' graphics
Dim Shared cr(9), cg(9), cb(9)
Dim Shared noise(TILE, TILE)
Dim Shared stDot(9) As Long, stLine(9) As Long, stEdge(9) As Long
Dim Shared stShadow As Long, paper As Long, board As Long, brain As Long
Dim Shared webFont, fntBig, fntMid, fntSmall
Dim Shared scr As Long, zoom ' drawing target and its scale on screen
Dim Shared walkX, walkY ' result of WalkSolution

Dim i, tStart As Double

' The game is drawn at SCRW x SCRH and scaled to fit: QBJS resizes the
' canvas on the page (see FitScreen), QB64 draws to a hidden image that
' is copied to a window as tall as the desktop allows.
$If WEB Then
    Screen _NewImage(SCRW, SCRH, 32)
    scr = 0
$Else
    zoom = (_DesktopHeight - 120) / SCRH
    If zoom > 1 Or zoom <= 0 Then zoom = 1
    Screen _NewImage(Int(SCRW * zoom), Int(SCRH * zoom), 32)
    scr = _NewImage(SCRW, SCRH, 32)
    _Dest scr
$End If
_Title "Connect the Dots"
Randomize Timer

$If WEB Then
    fntBig = _LoadFont("https://raw.githubusercontent.com/google/fonts/main/ofl/alfaslabone/AlfaSlabOne-Regular.ttf", 44)
    fntMid = _LoadFont("https://raw.githubusercontent.com/google/fonts/main/ofl/alfaslabone/AlfaSlabOne-Regular.ttf", 32)
    fntSmall = _LoadFont("https://raw.githubusercontent.com/google/fonts/main/ofl/alfaslabone/AlfaSlabOne-Regular.ttf", 22)
    webFont = 1
$End If

soundOn = 1
CountLevels
unlocked = 1
$If WEB Then
    unlocked = Val(Store.Get(KEYNAME, Store.LOCAL))
$End If
If unlocked < 1 Then unlocked = 1
If unlocked > nLevels + 1 Then unlocked = nLevels + 1 ' nLevels + 1 = all solved

BuildGraphics
level = unlocked
If level > nLevels Then level = 1
iqShown = unlocked - 1
LoadLevel level

tStart = Timer(.001)
Do
    now = Timer(.001) - tStart
    If now < 0 Then now = now + 86400 ' midnight rollover

    FitScreen
    HandleMouse
    Retract
    If boardDirty Then DrawBoard

    _PutImage (0, 0), board, scr
    For i = 1 To nPair
        If state(i) = DRAWING Or state(i) = RETRACTING Then DrawStroke i: DrawDots i
    Next
    If hintPair > 0 Then DrawHint
    DrawMeter
    DrawButtons
    If won Then DrawWin

    $If WEB Then
    $Else
        _PutImage (0, 0)-(_Width(0) - 1, _Height(0) - 1), scr, 0
    $End If
    _Display
    _Limit 60
Loop

' ------------------------------------------------------------
'  Levels. For each one:
'    Data dot radius, outline vertices (0 = circle), x, y, ...,
'         walls, x1, y1, x2, y2, ..., pairs
'    Data color, points, x, y, ...   (one per pair)
'  Coordinates are relative to the board center. The points are a
'  valid solution, in drawing order: the first and the last ones
'  are the dots, the others are only used by the hint.
' ------------------------------------------------------------
Levels:
' level 1
Data 41,0,0,3
Data 1,5,64,-45,78,37,77,75,49,170,0,280
Data 2,5,0,-280,-58,-179,-79,-90,-81,-45,-64,53
Data 3,19,-280,0,-125,123,-89,132,-66,132,-52,129,-40,121,-24,105,-3,73,1,52,2,-39,10,-75,22,-109,30,-120,42,-126,84,-135,98,-133,110,-127,181,-61,280,0
' level 2
Data 40,0,0,4
Data 1,9,266,-87,230,-88,210,-93,159,-133,134,-142,-8,-143,-29,-139,-42,-132,-113,-65
Data 2,14,0,-280,-8,-260,-22,-244,-39,-232,-83,-211,-167,-129,-184,-97,-191,-56,-184,-28,-165,-6,-148,8,-114,21,-95,34,0,130
Data 3,15,-266,-87,-245,-45,-231,8,-215,32,-59,188,-35,202,-8,208,23,207,44,200,60,186,75,163,80,136,82,-15,89,-36,113,-65
Data 4,9,165,227,119,215,108,215,46,244,0,248,-45,245,-119,214,-143,217,-165,227
' level 3
Data 38,4,-270,-270,270,-270,270,270,-270,270,0,4
Data 1,2,130,0,0,130
Data 2,15,270,270,246,251,235,234,227,215,224,184,223,8,219,-14,211,-27,185,-55,161,-72,135,-79,72,-81,51,-85,32,-97,0,-130
Data 3,8,-270,-270,-246,-251,-229,-222,-225,-200,-223,-120,-215,-92,-202,-74,-130,0
Data 4,18,270,-270,255,-261,232,-237,214,-227,184,-224,1,-222,-20,-215,-44,-196,-72,-161,-80,-128,-77,-74,-56,-33,-50,-14,-49,24,-53,46,-76,76,-242,238,-270,270
' level 4
Data 38,0,1,-90,0,90,0,4
Data 1,13,0,280,8,260,27,239,45,229,100,208,130,189,167,152,181,127,184,104,184,16,179,-22,163,-46,106,-106
Data 2,22,280,0,260,-8,244,-22,233,-40,201,-113,189,-130,157,-162,140,-176,127,-181,104,-184,82,-181,69,-176,52,-164,9,-113,-53,-53,-73,-43,-112,-31,-127,-19,-135,8,-135,55,-128,76,-106,106
Data 3,16,106,106,38,105,10,109,-8,121,-62,172,-89,182,-112,183,-133,179,-162,157,-179,133,-190,78,-192,0,-189,-30,-181,-49,-167,-65,-106,-106
Data 4,10,0,-280,-8,-260,-27,-239,-45,-229,-82,-216,-113,-201,-152,-168,-209,-100,-251,-31,-280,0
' level 5
Data 36,6,280,0,140,242,-140,242,-280,0,-140,-242,140,-242,0,5
Data 1,5,-280,0,-200,0,-170,5,-151,17,-104,60
Data 2,5,280,0,200,0,170,5,151,17,104,60
Data 3,12,140,242,121,211,100,166,49,112,37,94,35,80,36,67,67,-2,70,-31,67,-46,55,-64,0,-120
Data 4,14,140,-242,116,-212,93,-197,56,-192,7,-198,-13,-197,-44,-184,-69,-159,-75,-147,-79,-127,-79,-104,-75,-83,-58,-59,0,0
Data 5,17,-140,242,-121,211,-104,172,-44,106,-37,94,-35,80,-40,55,-59,17,-73,1,-116,-38,-131,-61,-136,-88,-136,-136,-122,-193,-122,-207,-128,-227,-140,-242
' level 6
Data 34,4,-270,-270,270,-270,270,270,-270,270,2,-90,-120,-90,120,90,-120,90,120,4
Data 1,10,-180,0,-173,-87,-167,-100,-154,-118,-120,-151,-102,-163,-87,-166,-34,-170,-15,-178,0,-190
Data 2,15,-270,-270,-233,-236,-207,-225,-81,-225,1,-245,26,-242,49,-232,70,-214,116,-163,128,-145,134,-126,137,-72,141,-51,151,-32,180,0
Data 3,12,270,-270,236,-233,225,-207,225,-73,239,0,237,29,228,47,176,104,119,156,94,166,27,172,0,190
Data 4,12,270,270,239,240,221,229,200,225,144,224,73,226,-1,245,-20,243,-81,225,-207,225,-233,236,-270,270
' level 7
Data 34,8,259,107,107,259,-107,259,-259,107,-259,-107,-107,-259,107,-259,259,-107,2,-70,0,70,0,0,-70,0,70,5
Data 1,12,259,107,229,93,201,91,182,100,127,149,109,157,88,159,60,153,13,125,-53,115,-69,105,-85,85
Data 2,10,-85,-85,-92,-50,-155,58,-159,80,-157,111,-143,135,-121,152,-77,170,-27,181,0,200
Data 3,26,-107,259,-106,231,-112,213,-180,147,-200,115,-212,87,-215,57,-209,15,-207,-31,-201,-52,-180,-95,-167,-113,-139,-140,-115,-154,-95,-159,-73,-157,-60,-153,-28,-135,-7,-130,15,-131,40,-142,57,-155,69,-169,77,-187,85,-227,107,-259
Data 4,8,-259,-107,-238,-107,-219,-113,-141,-185,-94,-210,-79,-214,-58,-214,0,-200
Data 5,7,85,85,90,57,109,14,112,-16,111,-47,107,-60,85,-85
' level 8
Data 34,0,0,5
Data 1,5,0,140,0,7,3,-23,17,-48,82,-113
Data 2,12,0,-280,5,-259,16,-243,32,-233,75,-219,93,-209,136,-168,155,-139,160,-104,159,-1,152,20,133,43
Data 3,19,266,-87,245,-76,229,-53,225,-32,222,39,219,54,207,72,167,108,118,132,51,196,21,213,0,215,-22,213,-41,205,-56,191,-73,162,-83,105,-88,92,-133,43
Data 4,19,165,227,127,214,114,213,102,216,60,239,39,246,-24,248,-54,243,-72,234,-93,217,-139,153,-189,95,-201,76,-207,55,-206,25,-200,4,-186,-12,-152,-41,-82,-113
Data 5,10,-165,227,-169,193,-176,175,-218,121,-237,85,-246,46,-248,16,-236,-54,-245,-71,-266,-87
' level 9
Data 32,4,-270,-270,270,-270,270,270,-270,270,2,-270,-100,80,-100,-80,100,270,100,5
Data 1,3,-180,-10,-32,-8,0,0
Data 2,22,190,-190,191,-128,184,-100,124,-34,96,5,65,39,40,55,14,62,-15,63,-64,57,-87,59,-106,68,-122,90,-124,103,-119,116,-106,132,-93,139,-72,143,24,144,47,147,66,157,100,190
Data 3,12,270,270,233,236,207,225,177,225,127,238,88,239,61,232,27,208,7,201,-159,199,-173,197,-190,190
Data 4,15,0,-270,5,-251,11,-240,21,-232,34,-227,111,-225,161,-238,184,-240,214,-237,231,-226,238,-207,240,-176,226,-61,216,-28,180,10
Data 5,39,-270,-270,-233,-236,-214,-227,-192,-224,-88,-224,-59,-219,-46,-212,-13,-183,5,-173,55,-167,76,-160,98,-141,111,-124,116,-105,108,-86,87,-67,69,-59,48,-57,-8,-63,-57,-57,-96,-56,-153,-63,-192,-63,-219,-55,-228,-46,-237,-29,-238,6,-227,51,-224,80,-226,119,-236,154,-239,176,-238,207,-231,226,-221,235,-200,239,-49,243,-29,251,0,270
' level 10
Data 32,6,280,0,140,242,-140,242,-280,0,-140,-242,140,-242,0,6
Data 1,11,-140,242,-122,191,-123,169,-128,156,-165,110,-183,77,-200,37,-212,20,-229,8,-242,3,-280,0
Data 2,11,280,0,242,3,219,16,203,39,170,104,157,120,141,131,120,135,48,136,18,134,0,130
Data 3,17,140,242,135,227,128,217,101,197,64,193,15,199,-15,199,-36,192,-57,173,-68,149,-69,129,-66,115,-44,70,-40,40,-43,17,-58,-9,-113,-65
Data 4,12,-113,65,-115,47,-121,35,-167,-16,-179,-34,-182,-49,-182,-71,-173,-98,-152,-125,-127,-135,-32,-136,0,-130
Data 5,17,-140,-242,-124,-214,-101,-197,-64,-193,-15,-199,15,-199,35,-192,56,-175,67,-157,70,-136,66,-115,49,-83,42,-63,40,-40,43,-17,58,9,113,65
Data 6,6,140,-242,124,-199,128,-152,127,-104,123,-83,113,-65
' level 11
Data 30,8,259,107,107,259,-107,259,-259,107,-259,-107,-107,-259,107,-259,259,-107,1,-45,-45,45,45,6
Data 1,5,-107,259,-96,208,-97,56,-105,28,-130,0
Data 2,10,0,130,23,123,40,111,76,74,83,56,80,36,59,-10,51,-69,40,-87,0,-130
Data 3,6,107,-259,97,-215,97,-129,110,-79,115,-27,130,0
Data 4,29,-259,107,-230,92,-213,69,-209,48,-205,-14,-192,-39,-172,-57,-155,-67,-135,-71,-114,-69,-101,-63,-91,-54,-44,26,-42,62,-53,107,-55,128,-54,150,-48,169,-37,185,-21,195,8,199,30,195,60,172,187,43,198,15,201,-40,205,-61,222,-84,259,-107
Data 5,9,259,107,229,100,210,102,191,114,152,152,113,191,102,210,98,232,107,259
Data 6,9,-259,-107,-229,-100,-210,-102,-191,-114,-152,-152,-113,-191,-102,-210,-98,-232,-107,-259
' level 12
Data 30,0,0,7
Data 1,6,121,252,71,227,-8,224,-86,226,-102,235,-121,252
Data 2,9,219,-175,196,-141,193,-120,195,-98,213,-54,217,-1,224,20,238,36,273,62
Data 3,5,65,-135,64,0,67,31,81,56,117,94
Data 4,11,-65,-135,-47,-139,-35,-145,11,-185,36,-201,64,-207,93,-203,116,-186,133,-157,137,-57,146,-33
Data 5,7,-273,62,-253,51,-237,29,-225,-57,-196,-129,-200,-153,-219,-175
Data 6,16,0,-280,-14,-255,-34,-236,-81,-216,-103,-201,-121,-180,-133,-157,-135,-136,-131,-115,-119,-96,-80,-52,-73,-24,-73,24,-77,45,-88,63,-117,94
Data 7,11,0,150,-57,153,-105,166,-127,166,-153,157,-173,138,-189,109,-190,81,-171,2,-165,-10,-146,-33
Data 0

Sub CountLevels
    Dim r, n, k, v
    Restore Levels
    nLevels = 0
    Do
        Read r
        If r = 0 Then Exit Do
        nLevels = nLevels + 1
        Read n: For k = 1 To n * 2: Read v: Next
        Read n: For k = 1 To n * 4: Read v: Next
        SkipPairs
    Loop
End Sub

Sub SkipPairs
    Dim n, k, j, m, v
    Read n
    For k = 1 To n
        Read v, m
        For j = 1 To m * 2: Read v: Next
    Next
End Sub

Sub LoadLevel (which)
    Dim i, k, x, y, L
    Restore Levels
    For L = 1 To which
        Read dotR, nVert
        For i = 1 To nVert
            Read x, y
            vx(i) = BX + x: vy(i) = BY + y
        Next
        Read nWall
        For i = 1 To nWall
            Read x, y
            wx1(i) = BX + x: wy1(i) = BY + y
            Read x, y
            wx2(i) = BX + x: wy2(i) = BY + y
        Next
        If L < which Then SkipPairs
    Next
    Read nPair
    For i = 1 To nPair
        Read pc(i), nSol(i)
        For k = 1 To nSol(i)
            Read x, y
            solX(i, k) = BX + x: solY(i, k) = BY + y
        Next
        ax(i) = solX(i, 1): ay(i) = solY(i, 1)
        bx2(i) = solX(i, nSol(i)): by2(i) = solY(i, nSol(i))
    Next
    level = which
    ResetLines
    hintPair = 0
    If level = 1 And played = 0 Then hintPair = 1: hintAt = now ' tutorial
End Sub

Sub ResetLines
    Dim i
    For i = 1 To MAXC
        state(i) = EMPTY: nPt(i) = 0
    Next
    cur = 0: won = 0
    boardDirty = 1
End Sub

' ------------------------------------------------------------
'  QBJS: resizes the canvas to fit the browser window (or the
'  IDE panel), so the whole game is visible on phones too
' ------------------------------------------------------------
Sub FitScreen
    $If WEB Then
        Dim box As Object, cv As Object, root As Object, win As Object, z, w
        box = Dom.Get("gx-container")
        cv = Dom.Get("gx-canvas")
        ' before the first fit the canvas is wider than a phone, which makes
        ' the browser zoom the page out: bring the container back to size
        root = Dom.Document
        root = root.documentElement
        win = Dom.Window
        w = root.clientWidth
        If w > 0 And box.clientWidth > w + 1 Then
            box.style.height = Int(win.innerHeight * w / win.innerWidth) + "px"
            box.style.width = w + "px"
        End If
        z = (box.clientWidth - 4) / SCRW ' 4: canvas border
        If (box.clientHeight - 4) / SCRH < z Then z = (box.clientHeight - 4) / SCRH
        If z <= 0 Then z = 1
        If z <> zoom Then
            zoom = z
            cv.style.touchAction = "none" ' dragging must not scroll the page
            cv.style.width = Int(SCRW * z) + "px"
            cv.style.height = Int(SCRH * z) + "px"
        End If
    $End If
End Sub

' ------------------------------------------------------------
'  Input
' ------------------------------------------------------------
Sub HandleMouse
    Dim i, d, best, bestD, isB
    While _MouseInput: Wend
    mx = _MouseX / zoom: my = _MouseY / zoom
    mWas = mDown
    mDown = 0
    If _MouseButton(1) Then mDown = 1

    If mDown = 1 And mWas = 0 Then
        i = ButtonAt(mx, my)
        If i > 0 Then
            PressButton i
        ElseIf won Then
            If now - wonAt > .8 Then NextLevel
        Else
            ' closest dot under the pointer
            bestD = dotR + 16
            For i = 1 To nPair
                d = Dist(mx, my, ax(i), ay(i))
                If d < bestD Then bestD = d: best = i: isB = 0
                d = Dist(mx, my, bx2(i), by2(i))
                If d < bestD Then bestD = d: best = i: isB = 1
            Next
            If best > 0 Then StartLine best, isB
        End If
    End If

    If cur > 0 Then
        If mDown Then
            ExtendLine cur
        Else
            state(cur) = RETRACTING
            Blip 180, 1
            cur = 0
        End If
    End If
End Sub

Sub StartLine (i, isB)
    cur = i
    played = 1
    If hintPair <> i Then hintPair = 0
    fromB(i) = isB
    state(i) = DRAWING
    nPt(i) = 1
    If isB Then
        lx(i, 1) = bx2(i): ly(i, 1) = by2(i)
    Else
        lx(i, 1) = ax(i): ly(i, 1) = ay(i)
    End If
    boardDirty = 1
    Blip 330, .5
End Sub

' Moves the tip of the line toward the pointer in small steps. When
' the way is blocked it tries to slide around the obstacle, but only
' while that brings it closer to the pointer.
Sub ExtendLine (i)
    Dim n, x, y, nx, ny, d, a, k, turn, moved, st, ex, ey
    If fromB(i) Then
        ex = ax(i): ey = ay(i)
    Else
        ex = bx2(i): ey = by2(i)
    End If

    For st = 1 To 150
        n = nPt(i)
        x = lx(i, n): y = ly(i, n)
        d = Dist(x, y, mx, my)
        If d < STEPSZ Or n >= MAXP - 2 Then Exit Sub

        a = _Atan2(my - y, mx - x)
        moved = 0
        For k = 0 To 6
            turn = Int((k + 1) / 2) * .45
            If k Mod 2 = 0 Then turn = -turn
            nx = x + Cos(a + turn) * STEPSZ
            ny = y + Sin(a + turn) * STEPSZ
            If Dist(nx, ny, mx, my) < d - .3 Then
                If Blocked(nx, ny, i) = 0 Then moved = 1: Exit For
            End If
        Next
        If moved = 0 Then Exit Sub

        ' going back over the line undoes it
        For k = 1 To n - 10
            If Abs(lx(i, k) - nx) < 8 Then
                If Dist(lx(i, k), ly(i, k), nx, ny) < 8 Then n = k: Exit For
            End If
        Next
        n = n + 1
        lx(i, n) = nx: ly(i, n) = ny
        nPt(i) = n

        If Dist(nx, ny, ex, ey) < dotR Then
            nPt(i) = n + 1
            lx(i, n + 1) = ex: ly(i, n + 1) = ey
            FinishLine i
            Exit Sub
        End If
    Next
End Sub

Sub FinishLine (i)
    Dim k, n
    state(i) = DONE
    cur = 0
    If hintPair = i Then hintPair = 0
    boardDirty = 1
    For k = 1 To nPair
        If state(k) = DONE Then n = n + 1
    Next
    Blip 392 + 65 * n, 1
    If n = nPair Then
        won = 1: wonAt = now
        hintPair = 0
        If level + 1 > unlocked Then
            unlocked = level + 1
            $If WEB Then
                Store.Set KEYNAME, LTrim$(Str$(unlocked)), Store.LOCAL
            $End If
        End If
    End If
End Sub

' 1 if the tip of line i can't be at (x, y)
Function Blocked (x, y, i)
    Dim k, j, d, gap
    Blocked = 1

    ' dots of the other colors
    gap = dotR + LINER + 2
    For k = 1 To nPair
        If k <> i Then
            If Dist(x, y, ax(k), ay(k)) < gap Then Exit Function
            If Dist(x, y, bx2(k), by2(k)) < gap Then Exit Function
        End If
    Next

    ' other lines
    gap = LINER * 2
    For k = 1 To nPair
        If k <> i And state(k) = DONE Then
            For j = 1 To nPt(k)
                If Abs(lx(k, j) - x) < gap Then
                    If Dist(x, y, lx(k, j), ly(k, j)) < gap Then Exit Function
                End If
            Next
        End If
    Next

    ' inner walls and outline; dots may sit on the outline, so it's
    ' ignored while the tip is over one of its own dots
    gap = LINER + WALLR
    For k = 1 To nWall
        If SegDist(x, y, wx1(k), wy1(k), wx2(k), wy2(k)) < gap Then Exit Function
    Next
    If Dist(x, y, ax(i), ay(i)) >= dotR And Dist(x, y, bx2(i), by2(i)) >= dotR Then
        If nVert = 0 Then
            If Dist(x, y, BX, BY) > BR - gap Then Exit Function
        Else
            ' convex outline, clockwise on screen: signed distance to each side
            For k = 1 To nVert
                j = k Mod nVert + 1
                d = Dist(vx(k), vy(k), vx(j), vy(j))
                If ((vx(j) - vx(k)) * (y - vy(k)) - (vy(j) - vy(k)) * (x - vx(k))) / d < gap Then Exit Function
            Next
        End If
    End If
    Blocked = 0
End Function

' Abandoned lines shrink back to their first dot
Sub Retract
    Dim i
    For i = 1 To nPair
        If state(i) = RETRACTING Then
            nPt(i) = nPt(i) - 3 - Int(nPt(i) / 12)
            If nPt(i) < 1 Then nPt(i) = 0: state(i) = EMPTY
        End If
    Next
End Sub

' ------------------------------------------------------------
'  Buttons: 1 previous, 2 restart, 3 hint, 4 sound, 5 next
' ------------------------------------------------------------
Function ButtonX (b)
    ButtonX = SCRW / 2 + (b - 3) * 128
End Function

Function ButtonAt (x, y)
    Dim b
    ButtonAt = 0
    For b = 1 To 5
        If Dist(x, y, ButtonX(b), BTNY) < BTNR + 8 Then ButtonAt = b: Exit Function
    Next
End Function

Function ButtonOn (b)
    ButtonOn = 1
    If b = 1 And level = 1 Then ButtonOn = 0
    If b = 5 And (level >= nLevels Or level >= unlocked) Then ButtonOn = 0
End Function

Sub PressButton (b)
    Dim i
    If b = 5 And won Then NextLevel: Exit Sub
    If ButtonOn(b) = 0 Then Exit Sub
    Select Case b
        Case 1: LoadLevel level - 1
        Case 2: ResetLines: hintPair = 0
        Case 3
            If won Then Exit Sub
            ' first missing line, in the order of the solution
            For i = 1 To nPair
                If state(i) <> DONE Then hintPair = i: hintAt = now: Exit For
            Next
        Case 4: soundOn = 1 - soundOn
        Case 5: LoadLevel level + 1
    End Select
    Blip 260, .5
End Sub

Sub NextLevel
    If level < nLevels Then LoadLevel level + 1 Else LoadLevel 1
End Sub

Sub Blip (freq, ticks)
    If soundOn = 0 Then Exit Sub
    $If WEB Then
        Sound freq, ticks, "triangle", .06, .2
    $Else
        Sound freq, ticks
    $End If
End Sub

' ------------------------------------------------------------
'  Drawing
' ------------------------------------------------------------
Sub DrawBoard
    Dim i, j
    boardDirty = 0
    _Dest board
    _PutImage (0, 0), paper, board
    If nVert = 0 Then
        For i = 0 To 439
            Stamp stEdge(8), BX + BR * Cos(i * _Pi(2) / 440), BY + BR * Sin(i * _Pi(2) / 440), WALLR
        Next
    Else
        For i = 1 To nVert
            j = i Mod nVert + 1
            ThickLine vx(i), vy(i), vx(j), vy(j), WALLR
        Next
    End If
    For i = 1 To nWall
        ThickLine wx1(i), wy1(i), wx2(i), wy2(i), WALLR
    Next
    For i = 1 To nPair
        If state(i) = DONE Then DrawStroke i
    Next
    For i = 1 To nPair
        DrawDots i
    Next
    TextAt SCRW / 2, 268, "LEVEL " + LTrim$(Str$(level)), 2, 20, 20, 22, 255
    _Dest scr
End Sub

Sub DrawDots (i)
    Dot ax(i), ay(i), pc(i), dotR
    Dot bx2(i), by2(i), pc(i), dotR
End Sub

Sub Dot (x, y, c, r)
    Stamp stShadow, x + 2, y + 5, r * 1.08
    Stamp stDot(c), x, y, r
End Sub

Sub DrawStroke (i)
    Dim k, c, n
    c = pc(i): n = nPt(i)
    For k = 1 To n Step 3
        Stamp stShadow, lx(i, k) + 4, ly(i, k) + 5, LINER
    Next
    For k = 1 To n
        Stamp stEdge(c), lx(i, k), ly(i, k), LINER
    Next
    For k = 1 To n
        Stamp stLine(c), lx(i, k), ly(i, k), LINER - 3
    Next
End Sub

' point at a given distance along the solution of pair i;
' returns 0 when the distance is past the end
Function WalkSolution (i, dd)
    Dim k, s, d
    d = dd
    For k = 1 To nSol(i) - 1
        s = Dist(solX(i, k), solY(i, k), solX(i, k + 1), solY(i, k + 1))
        If d <= s Then
            walkX = solX(i, k) + (solX(i, k + 1) - solX(i, k)) * d / s
            walkY = solY(i, k) + (solY(i, k + 1) - solY(i, k)) * d / s
            WalkSolution = 1
            Exit Function
        End If
        d = d - s
    Next
    WalkSolution = 0
End Function

' the hint: a fingertip travels along the solution, leaving dots
Sub DrawHint
    Dim d, head, total, c
    c = pc(hintPair)
    d = dotR
    Do While WalkSolution(hintPair, d)
        d = d + 8
    Loop
    total = d
    head = (now - hintAt) * 330
    Do While head > total + 330 ' pause, then start over
        head = head - total - 330
    Loop
    d = dotR + 14
    Do While d < head And d < total - dotR
        If WalkSolution(hintPair, d) Then Stamp stLine(c), walkX, walkY, 5
        d = d + 20
    Loop
    If head < total Then
        If WalkSolution(hintPair, head) Then
            Stamp stShadow, walkX + 2, walkY + 5, 24
            Stamp stDot(9), walkX, walkY, 20
        End If
    End If
End Sub

' the brain moves from 85 to 161 as levels are solved
Sub DrawMeter
    Dim x1, x2, x, y, iq
    iqShown = iqShown + ((unlocked - 1) - iqShown) * .05
    x1 = 130: x2 = 590: y = 150
    x = x1 + (x2 - x1) * iqShown / nLevels
    iq = Int(85 + 76 * iqShown / nLevels + .5)

    Line (x1 - 2, y - 2)-(x2 + 2, y + 2), _RGB32(20, 20, 22), BF
    Line (x1 - 2, y - 40)-(x1 + 2, y), _RGB32(20, 20, 22), BF
    Line (x2 - 2, y - 40)-(x2 + 2, y), _RGB32(20, 20, 22), BF
    Line (x - 2, y - 40)-(x + 2, y), _RGB32(20, 20, 22), BF

    If x - x1 > 90 Then TextAt x1, 192, "85", 3, 90, 90, 95, 255
    If x2 - x > 90 Then TextAt x2, 192, "161", 3, 90, 90, 95, 255
    TextAt x, 192, LTrim$(Str$(iq)), 1, 20, 20, 22, 255
    _PutImage (x - 48, y - 116)-(x + 48, y - 30), brain, scr
End Sub

Sub DrawButtons
    Dim b, x, y, a, c, k, r
    y = BTNY
    For b = 1 To 5
        x = ButtonX(b)
        c = 9 ' white felt
        If b = 5 And won Then c = 3 ' green when there is a next level to go to
        If ButtonOn(b) = 0 And c = 9 Then
            Stamp stShadow, x, y, 12 ' disabled: just a faint mark
        Else
            r = BTNR
            If mDown And Dist(mx, my, x, y) < BTNR Then r = BTNR - 3
            Dot x, y, c, r
            Select Case b
                Case 1
                    ThickLine x + 7, y - 15, x - 9, y, 4
                    ThickLine x - 9, y, x + 7, y + 15, 4
                Case 2
                    For a = .5 To 5.3 Step .14
                        Stamp stEdge(8), x + 16 * Cos(a), y + 16 * Sin(a), 4
                    Next
                    For k = 0 To 9 ' arrow head
                        ThickLine x + 6 + k, y - 13 + k * .3, x + 18, y - 22 + k * 1.6, 2
                    Next
                Case 3
                    TextAt x, y, "?", 1, 20, 20, 22, 255
                Case 4
                    For k = 0 To 11 ' speaker
                        ThickLine x - 17, y - 5 + k * .9, x - 3, y - 14 + k * 2.6, 2
                    Next
                    If soundOn Then
                        For a = -.8 To .8 Step .2
                            Stamp stEdge(8), x + 2 + 9 * Cos(a), y + 9 * Sin(a), 3
                            Stamp stEdge(8), x + 2 + 18 * Cos(a), y + 18 * Sin(a), 3
                        Next
                    Else
                        ThickLine x + 7, y - 7, x + 19, y + 7, 3
                        ThickLine x + 19, y - 7, x + 7, y + 7, 3
                    End If
                Case 5
                    ThickLine x - 7, y - 15, x + 9, y, 4
                    ThickLine x + 9, y, x - 7, y + 15, 4
            End Select
        End If
    Next
End Sub

' the dots hop one after the other while felt confetti falls
Sub DrawWin
    Dim t, i, k, s, x, y, msg$
    t = now - wonAt
    For i = 1 To nPair
        k = t - (i - 1) * .12
        If k > 0 And k < .5 Then
            s = 1 + .3 * Sin(k / .5 * _Pi)
            Dot ax(i), ay(i), pc(i), dotR * s
            Dot bx2(i), by2(i), pc(i), dotR * s
        End If
    Next
    For i = 1 To 36
        k = t - (i Mod 9) * .07
        x = (i * 197) Mod SCRW + 18 * Sin(t * 3 + i)
        y = -40 + k * (420 + (i * 53) Mod 260)
        If k > 0 And y < SCRH + 20 Then Stamp stDot(i Mod MAXC + 1), x, y, 7 + i Mod 6
    Next
    If soundOn And t > .15 And t < .5 Then Blip 520 + Int(t * 10) * 130, .5

    If t > .4 Then
        If level = nLevels Then msg$ = "ALL LEVELS DONE!" Else msg$ = "CONNECTED!"
        TextAt SCRW / 2, 985, msg$, 2, 30, 120, 40, 255
        TextAt SCRW / 2, 1020, "tap to continue", 3, 90, 90, 95, 255
    End If
End Sub

' draws a round felt image centered at x, y with radius r
Sub Stamp (img As Long, x, y, r)
    Dim h
    h = r * 1.1 ' the images have a 10% margin
    _PutImage (x - h, y - h)-(x + h, y + h), img
End Sub

Sub ThickLine (x1, y1, x2, y2, r)
    Dim i, n
    n = Int(Dist(x1, y1, x2, y2) / 4) + 1
    For i = 0 To n
        Stamp stEdge(8), x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n, r
    Next
End Sub

' centered text; size: 1 big, 2 medium, 3 small
Sub TextAt (x, y, s$, size, r, g, b, a)
    Dim w, h, px, f, img As Long, old As Long
    If webFont Then
        px = 44: f = fntBig
        If size = 2 Then px = 32: f = fntMid
        If size = 3 Then px = 22: f = fntSmall
        _Font f
        _PrintMode _KeepBackground
        Color _RGBA32(r, g, b, a)
        _PrintString (x - _PrintWidth(s$) / 2, y - px * .7), s$
    Else
        ' built-in 8x16 font, scaled up
        f = 3
        If size = 2 Then f = 2.5
        If size = 3 Then f = 1.6
        old = _Dest
        w = Len(s$) * 8: h = 16
        img = _NewImage(w, h, 32)
        _Dest img
        _PrintMode _KeepBackground
        Color _RGBA32(r, g, b, a)
        _PrintString (0, 0), s$
        _Dest old
        _PutImage (x - w * f / 2, y - h * f / 2)-(x + w * f / 2, y + h * f / 2), img
        _FreeImage img
    End If
End Sub

' ------------------------------------------------------------
'  Felt graphics, all generated at startup
' ------------------------------------------------------------
Sub BuildGraphics
    Dim i, x, y, v

    SetColor 1, 214, 36, 28 ' red
    SetColor 2, 28, 84, 214 ' blue
    SetColor 3, 62, 158, 42 ' green
    SetColor 4, 242, 166, 22 ' orange
    SetColor 5, 138, 52, 190 ' purple
    SetColor 6, 24, 160, 170 ' teal
    SetColor 7, 236, 110, 170 ' pink
    SetColor 8, 30, 30, 30 ' black
    SetColor 9, 246, 246, 244 ' white

    ' texture: smooth waves of three sizes plus fine grain
    AddNoise 30, .4
    AddNoise 12, .35
    AddNoise 5, .3
    For y = 0 To TILE - 1
        For x = 0 To TILE - 1
            noise(x, y) = noise(x, y) + (Rnd - .5) * .35
        Next
    Next

    ' background paper
    Dim tileImg As Long
    tileImg = _NewImage(TILE, TILE, 32)
    _Dest tileImg
    For y = 0 To TILE - 1
        For x = 0 To TILE - 1
            v = Int(219 + 22 * noise(x, y))
            PSet (x, y), _RGB32(v, v, v - 1)
        Next
    Next
    _Dest scr ' QBJS only commits the PSets when the destination changes
    paper = _NewImage(SCRW, SCRH, 32)
    For y = 0 To SCRH - 1 Step TILE
        For x = 0 To SCRW - 1 Step TILE
            _PutImage (x, y), tileImg, paper
        Next
    Next
    _FreeImage tileImg
    board = _NewImage(SCRW, SCRH, 32)

    For i = 1 To 9
        If i <> 8 Then
            stDot(i) = MakeStamp(46, i, 1, .17)
            stLine(i) = MakeStamp(12, i, 1, 0)
        End If
        If i = 8 Then stEdge(i) = MakeStamp(12, i, 1, 0) Else stEdge(i) = MakeStamp(12, i, .66, 0)
    Next
    stShadow = MakeStamp(30, 0, 0, 0)
    BuildBrain
End Sub

Sub SetColor (i, r, g, b)
    cr(i) = r: cg(i) = g: cb(i) = b
End Sub

' adds tileable smooth noise (-amp .. amp) with cells of the given size
Sub AddNoise (cell, amp)
    Dim n, x, y, x0, y0, x1, y1, fx, fy, a, b
    n = TILE / cell
    Dim g(40, 40)
    For y = 0 To n - 1
        For x = 0 To n - 1
            g(x, y) = (Rnd * 2 - 1) * amp
        Next
    Next
    For y = 0 To TILE - 1
        y0 = Int(y / cell): y1 = (y0 + 1) Mod n
        fy = y / cell - y0: fy = fy * fy * (3 - 2 * fy)
        For x = 0 To TILE - 1
            x0 = Int(x / cell): x1 = (x0 + 1) Mod n
            fx = x / cell - x0: fx = fx * fx * (3 - 2 * fx)
            a = g(x0, y0) + (g(x1, y0) - g(x0, y0)) * fx
            b = g(x0, y1) + (g(x1, y1) - g(x0, y1)) * fx
            noise(x, y) = noise(x, y) + a + (b - a) * fy
        Next
    Next
End Sub

' A round piece of felt with radius r (and a 10% margin around it).
' c = color (0 makes a soft shadow), light = brightness,
' ring = width of the black border, as a fraction of r
Function MakeStamp& (r, c, light, ring)
    Dim img As Long, h, s, x, y, d, a, v, k, fuzz, rr, gg, bb
    h = Int(r * 1.1 + .5)
    s = h * 2 + 1
    img = _NewImage(s, s, 32)
    _Dest img
    $If WEB Then
        ' PSet already replaces the pixel, alpha included
    $Else
        _DontBlend img
    $End If
    For y = 0 To s - 1
        For x = 0 To s - 1
            d = Dist(x, y, h, h)
            If c = 0 Then
                a = 1 - d / h
                If a > 0 Then PSet (x, y), _RGBA32(0, 0, 0, Int(110 * a))
            Else
                v = noise((x + c * 31) Mod TILE, (y + c * 17) Mod TILE)
                fuzz = v * r * .035
                a = r - d + fuzz + .5
                If a > 1 Then a = 1
                If a > 0 Then
                    k = light * (1 + v * .3)
                    rr = cr(c) * k: gg = cg(c) * k: bb = cb(c) * k
                    If ring > 0 Then
                        ' blend into the black border
                        k = d + fuzz - r * (1 - ring)
                        If k < 0 Then k = 0
                        If k > 1.5 Then k = 1.5
                        k = k / 1.5
                        rr = rr + (30 + 14 * v - rr) * k
                        gg = gg + (30 + 14 * v - gg) * k
                        bb = bb + (30 + 14 * v - bb) * k
                    End If
                    PSet (x, y), _RGBA32(Clamp(rr), Clamp(gg), Clamp(bb), Int(255 * a))
                End If
            End If
        Next
    Next
    $If WEB Then
    $Else
        _Blend img
    $End If
    _Dest scr
    MakeStamp& = img
End Function

' little pink brain, seen from the side
Sub BuildBrain
    Dim p As Long, d As Long, i, pass, x, y, r, a
    SetColor 0, 0, 0, 0
    brain = _NewImage(192, 172, 32)
    cr(8) = 236: cg(8) = 150: cb(8) = 160
    p = MakeStamp(46, 8, 1, 0) ' pink
    cr(8) = 120: cg(8) = 48: cb(8) = 60
    d = MakeStamp(46, 8, 1, 0) ' dark pink
    SetColor 8, 30, 30, 30
    _Dest brain
    For pass = 0 To 1
        For i = 0 To 8
            Select Case i
                Case 0: x = 122: y = 150: r = 12 ' stem
                Case 1: x = 142: y = 122: r = 26 ' cerebellum
                Case 2: x = 40: y = 92: r = 30
                Case 3: x = 62: y = 56: r = 34
                Case 4: x = 102: y = 44: r = 34
                Case 5: x = 140: y = 62: r = 34
                Case 6: x = 154: y = 90: r = 28
                Case 7: x = 82: y = 108: r = 30
                Case 8: x = 100: y = 82: r = 42
            End Select
            If pass = 0 Then Stamp d, x, y, r + 5 Else Stamp p, x, y, r
        Next
    Next
    ' folds
    For i = 1 To 7
        Select Case i
            Case 1: x = 58: y = 66: r = 18
            Case 2: x = 96: y = 44: r = 18
            Case 3: x = 134: y = 62: r = 18
            Case 4: x = 52: y = 98: r = 14
            Case 5: x = 92: y = 88: r = 20
            Case 6: x = 130: y = 98: r = 16
            Case 7: x = 146: y = 130: r = 12
        End Select
        For a = i To i + 3.6 Step .12
            Stamp d, x + r * Cos(a), y + r * Sin(a) * .8, 3
        Next
    Next
    _Dest scr
End Sub

' ------------------------------------------------------------
'  Math helpers
' ------------------------------------------------------------
Function Dist (x1, y1, x2, y2)
    Dist = Sqr((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
End Function

Function SegDist (x, y, x1, y1, x2, y2)
    Dim t
    t = ((x - x1) * (x2 - x1) + (y - y1) * (y2 - y1)) / ((x2 - x1) * (x2 - x1) + (y2 - y1) * (y2 - y1))
    If t < 0 Then t = 0
    If t > 1 Then t = 1
    SegDist = Dist(x, y, x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)
End Function

Function Clamp (v)
    Clamp = Int(v)
    If v < 0 Then Clamp = 0
    If v > 255 Then Clamp = 255
End Function
