' ============================================================
'  Golden Christmas Ornament - QBJS / QB64
'  A glitter ball whose particles "light up" from an emerging
'  light source. The ball slowly rotates, and the light is a
'  point light in front of it: only the glitter it reaches is
'  revealed, the rest stays dark. Some flakes catch the light
'  and flash a glare, then "Merry Christmas" fades in.
'  Drag the light with the mouse (or a finger) to reveal other
'  parts of the ball.
'  Runs in both QBJS and QB64: in the browser (QBJS) the title
'  and hint use Google web fonts; QB64 needs no external files
'  and writes the title in glitter with the built-in font.
' ============================================================
Const SCRW = 800
Const SCRH = 800
Const NP = 12000 ' number of glitter particles
Const LZ = 1.8 ' distance of the light in front of the ball center (in ball radii)
Const SPIN = .08 ' rotation speed (radians per second)
Const TS = 5 ' title scale: one font pixel = TS x TS screen pixels
Const MAXCELL = 2000

Type Particle
    lat As Single ' vertical position on the sphere (-1 top .. 1 bottom)
    ring As Single ' radius of the horizontal ring at that latitude
    lon As Single ' longitude (angle around the vertical axis)
    dep As Single ' depth factor (slightly inside the surface for volume)
    sz As Integer ' dot size in pixels
    star As Integer ' 1 = draw as a tiny star
    r As Single ' base gold color
    g As Single
    b As Single
    glit As Single ' random brightness variation
    flake As Integer ' 1 = reflective flake that can glare
    fx As Single ' flake facet normal (object space)
    fy As Single
    fz As Single
    t0 As Single ' time when the particle lights up
    ph As Single ' twinkle phase
    sp As Single ' twinkle speed
End Type

Type TitleDot
    x As Single
    y As Single
    sz As Integer
    br As Single ' brightness
    pal As Integer ' palette index
    dl As Single ' delay before it lights up
    ph As Single ' twinkle phase
    sp As Single ' twinkle speed
End Type

Dim Shared p(NP) As Particle
Dim Shared cx, cy, BALLR
Dim Shared lx, ly ' light source position (screen) - draggable
Dim Shared Px, Py, Pz ' light position in ball space (units of BALLR)
Dim Shared Lvx, Lvy, Lvz ' light direction from the ball center (cap shading)
Dim Shared dragging, dragDX, dragDY, hovering, cursorState, draggedOnce
Dim Shared bgR, bgG, bgB
Dim Shared rot ' current rotation angle of the ball
Dim Shared hintA ' hint opacity (0..1)
Dim Shared cellX(MAXCELL), cellY(MAXCELL), nCell
Dim Shared td(MAXCELL * 3) As TitleDot, nDot, titleW
Dim Shared fnt, fntHint, webFonts ' web fonts (QBJS only)

Screen _NewImage(SCRW, SCRH, 32)
Randomize Timer

cx = SCRW / 2: cy = 382: BALLR = 230
bgR = 18: bgG = 17: bgB = 22
lx = cx - BALLR * .45: ly = cy - BALLR * .2

UpdateLight

' web fonts (Google Fonts, OFL license) - QBJS only.
' QB64 skips this block, so webFonts stays 0 there.
$If JAVASCRIPT Then
    fnt = await QB.func__LoadFont("https://raw.githubusercontent.com/google/fonts/main/ofl/greatvibes/GreatVibes-Regular.ttf", 96);
    fntHint = await QB.func__LoadFont("https://raw.githubusercontent.com/google/fonts/main/ofl/lato/Lato-Regular.ttf", 14);
    webFonts = 1;
$End If

BuildParticles
If webFonts = 0 Then BuildTitle

' ------------------------------------------------------------
'  Timeline
' ------------------------------------------------------------
Dim tStart As Double, t, tEnd
tEnd = 0
For i = 1 To NP
    If p(i).t0 > tEnd Then tEnd = p(i).t0
Next
tEnd = tEnd + .5 ' time for the last particle to finish lighting up

tStart = Timer(.001) ' QB64: Timer(.001) returns a precise DOUBLE
Do
    t = Timer(.001) - tStart
    If t < 0 Then t = t + 86400 ' midnight rollover
    rot = t * SPIN

    HandleMouse
    UpdateLight

    Line (0, 0)-(SCRW - 1, SCRH - 1), _RGB32(bgR, bgG, bgB), BF

    DrawHanger t
    DrawParticles t, 0 ' back side first (faint, seen through the glass)
    DrawParticles t, 1 ' then the front side
    DrawGlare t ' light reflections on top
    DrawLightOrb t, tEnd ' the light floats in front of the ball

    If t > tEnd Then
        If webFonts Then DrawWebTitle (t - tEnd) / 1.6 Else DrawGlitterTitle t - tEnd
    End If
    DrawHint t, tEnd

    _Display ' QB64: show the finished frame at once (no flicker)
    _Limit 60
Loop

' ------------------------------------------------------------
'  Spreads the glitter over the whole sphere (a little denser
'  toward the bottom, where it settles).
' ------------------------------------------------------------
Sub BuildParticles
    Dim n, y, th, pick, x, z, d, maxD, ox, oy, oz, ln
    ' 3D point (in ball units) where the light emerges
    ox = Px: oy = Py: oz = .6
    maxD = 2.6

    n = 0
    Do While n < NP
        y = Rnd * 2 - 1 ' uniform y = uniform area on a sphere
        th = Rnd * _Pi(2)

        If Rnd < .55 + .45 * (y + 1) / 2 Then
            n = n + 1
            p(n).lat = y
            p(n).ring = Sqr(FMax(0, 1 - y * y))
            p(n).lon = th
            p(n).dep = 1 - Rnd * Rnd * .12
            p(n).glit = .5 + Rnd * .8

            ' some particles are flat flakes: their facet is tilted randomly
            ' away from the sphere surface, so they reflect the light at
            ' random moments while the ball turns
            If Rnd < .16 Then
                p(n).flake = 1
                x = p(n).ring * Sin(th) + (Rnd * 2 - 1) * .8
                z = p(n).ring * Cos(th) + (Rnd * 2 - 1) * .8
                d = y + (Rnd * 2 - 1) * .8
                ln = Sqr(x * x + d * d + z * z)
                p(n).fx = x / ln: p(n).fy = d / ln: p(n).fz = z / ln
            End If

            ' gold palette
            pick = Rnd
            If pick < .35 Then
                p(n).r = 255: p(n).g = 222: p(n).b = 140 ' light gold
            ElseIf pick < .75 Then
                p(n).r = 222: p(n).g = 172: p(n).b = 78 ' gold
            ElseIf pick < .93 Then
                p(n).r = 165: p(n).g = 122: p(n).b = 52 ' old gold
            Else
                p(n).r = 190: p(n).g = 180: p(n).b = 140 ' champagne
            End If

            p(n).sz = 1
            If Rnd < .6 Then p(n).sz = 2
            If Rnd < .05 Then p(n).sz = 3
            If Rnd < .045 Then p(n).star = 1: p(n).sz = 2 + Int(Rnd * 2)

            ' light-up time: a wave spreading from the light origin (3D distance)
            x = p(n).ring * Sin(th): z = p(n).ring * Cos(th)
            d = Sqr((x - ox) ^ 2 + (y - oy) ^ 2 + (z - oz) ^ 2)
            p(n).t0 = 1.2 + 3.6 * (d / maxD) ^ 1.15 + Rnd * .9

            p(n).ph = Rnd * _Pi(2)
            p(n).sp = 1.5 + Rnd * 4
        End If
    Loop
End Sub

' ------------------------------------------------------------
'  Draws the particles of one side of the ball.
'  front = 1 draws z >= 0, front = 0 draws z < 0
'  Each particle is lit by the point light: facing it and being
'  close to it reveals the glitter; the rest stays dark.
' ------------------------------------------------------------
Sub DrawParticles (t, front)
    Dim i, e, lv, fl, tw, rr, gg, bb, s, x, y, z, h, a
    Dim nx, ny, diff, spec, inten, ux, uy, uz, d, att, hx, hy, hz
    For i = 1 To NP
        e = t - p(i).t0
        If e > 0 Then
            ' rotate around the vertical axis
            a = p(i).lon + rot
            nx = p(i).ring * Sin(a)
            z = p(i).ring * Cos(a)
            ny = p(i).lat

            If (z >= 0) = (front = 1) Then
                ' vector from the particle to the light
                ux = Px - nx: uy = Py - ny: uz = Pz - z
                d = Sqr(ux * ux + uy * uy + uz * uz) + .0001
                ux = ux / d: uy = uy / d: uz = uz / d
                att = 2.8 / (1 + .3 * d * d) ' distance falloff

                If z >= 0 Then
                    ' front: diffuse + specular + darker rim
                    diff = nx * ux + ny * uy + z * uz
                    If diff > 0 Then
                        hx = ux: hy = uy: hz = uz + 1 ' half vector (viewer on +z)
                        h = Sqr(hx * hx + hy * hy + hz * hz)
                        spec = ((nx * hx + ny * hy + z * hz) / h)
                        If spec < 0 Then spec = 0
                        spec = spec ^ 24
                        inten = (diff ^ .6 + .9 * spec) * att * (.45 + .55 * z ^ .6)
                    Else
                        inten = 0
                    End If
                    s = p(i).sz
                Else
                    ' back: the inner side of the far wall, seen through the glass
                    diff = -(nx * ux + ny * uy + z * uz)
                    If diff < 0 Then diff = 0
                    inten = .22 * diff * att
                    s = 1
                End If

                If inten > .02 Then
                    ' smooth light-up ramp + initial flash
                    lv = e / .45
                    If lv > 1 Then lv = 1
                    lv = lv * lv * (3 - 2 * lv)
                    fl = 1 + 1.6 * Exp(-e * 5)

                    ' twinkle once lit
                    tw = Sin(t * p(i).sp + p(i).ph)
                    If tw > 0 Then tw = 1 + .7 * tw ^ 10 Else tw = 1

                    inten = inten * p(i).glit * lv * fl * tw
                End If

                ' unlit glitter is simply not drawn
                If inten > .04 Then
                    rr = p(i).r * inten: gg = p(i).g * inten: bb = p(i).b * inten
                    ' overexposure blooms toward white (specular sparkle)
                    h = FMax(rr, FMax(gg, bb))
                    If h > 255 Then
                        h = (h - 255) * .6
                        rr = rr + h: gg = gg + h: bb = bb + h
                    End If
                    ' light adds to the background: dim dots never get darker than it
                    rr = Int(FMin(255, bgR + rr))
                    gg = Int(FMin(255, bgG + gg))
                    bb = Int(FMin(255, bgB + bb))

                    x = cx + nx * BALLR * p(i).dep
                    y = cy + ny * BALLR * p(i).dep
                    If p(i).star And z >= 0 Then
                        h = s
                        Line (x - h, y)-(x + h, y), _RGB32(rr, gg, bb)
                        Line (x, y - h - 1)-(x, y + h + 1), _RGB32(rr, gg, bb)
                        Line (x - 1, y - 1)-(x + 1, y + 1), _RGB32(rr, gg, bb), BF
                    Else
                        Line (x, y)-(x + s - 1, y + s - 1), _RGB32(rr, gg, bb), BF
                    End If
                End If
            End If
        End If
    Next
End Sub

' ------------------------------------------------------------
'  Glare: a lit flake flashes when its facet mirrors the light
'  toward the viewer (facet normal close to the half vector).
' ------------------------------------------------------------
Sub DrawGlare (t)
    Dim i, e, cr, sr, nx, ny, nz, g, x, y, z, a, lv, L, al, k
    Dim sx, sy, ux, uy, uz, d, hx, hy, hz, lit
    cr = Cos(rot): sr = Sin(rot)
    For i = 1 To NP
        If p(i).flake Then
            e = t - p(i).t0
            a = p(i).lon + rot
            z = p(i).ring * Cos(a)
            If e > .2 And z > .05 Then
                sx = p(i).ring * Sin(a): sy = p(i).lat
                ' direction to the light and half vector
                ux = Px - sx: uy = Py - sy: uz = Pz - z
                d = Sqr(ux * ux + uy * uy + uz * uz) + .0001
                ux = ux / d: uy = uy / d: uz = uz / d
                lit = (sx * ux + sy * uy + z * uz) * 2.8 / (1 + .3 * d * d)
                If lit > .1 Then
                    hx = ux: hy = uy: hz = uz + 1
                    d = Sqr(hx * hx + hy * hy + hz * hz)
                    ' rotate the facet normal with the ball
                    nx = p(i).fx * cr + p(i).fz * sr
                    nz = p(i).fz * cr - p(i).fx * sr
                    ny = p(i).fy
                    g = (nx * hx + ny * hy + nz * hz) / d
                    If g > .97 Then
                        g = (g - .97) / .03 ' 0..1
                        g = g * g * FMin(1, lit * 1.5)
                        lv = FMin(1, (e - .2) / .5)
                        g = g * lv * (.8 + .2 * Sin(t * 9 + p(i).ph))
                        x = cx + sx * BALLR * p(i).dep
                        y = cy + sy * BALLR * p(i).dep

                        ' soft halo
                        For k = 7 To 1 Step -1
                            Circle (x, y), k * (.6 + g), _RGBA32(255, 230, 170, 30 * g)
                        Next
                        ' starburst: long cross + short diagonals
                        L = 4 + 22 * g
                        al = 255 * g
                        Line (x - L, y)-(x + L, y), _RGBA32(255, 240, 200, al * .7)
                        Line (x, y - L)-(x, y + L), _RGBA32(255, 240, 200, al * .7)
                        Line (x - L * .4, y - L * .4)-(x + L * .4, y + L * .4), _RGBA32(255, 235, 190, al * .4)
                        Line (x - L * .4, y + L * .4)-(x + L * .4, y - L * .4), _RGBA32(255, 235, 190, al * .4)
                        ' bright core
                        Line (x - 1, y - 1)-(x + 1, y + 1), _RGBA32(255, 252, 240, al), BF
                    End If
                End If
            End If
        End If
    Next
End Sub

' ------------------------------------------------------------
'  Light source: emerges, lights up the ball, then stays as a
'  smaller draggable light
' ------------------------------------------------------------
Sub DrawLightOrb (t, tEnd)
    Dim a, i, rad, k
    ' intensity: grows until 1.6s, then settles into a smaller,
    ' steady light that stays on screen so it can be dragged
    If t < tEnd - 1 Then
        a = FMin(1, t / 1.6)
        rad = 20 + 110 * FMin(1, t / 2.5)
    Else
        k = FMin(1, (t - (tEnd - 1)) / 1.5)
        a = 1 - .35 * k
        rad = 130 - 70 * k
    End If
    If dragging Then a = FMin(1, a + .25)
    If hovering Or dragging Then rad = rad + 8
    a = a * (.85 + .15 * Sin(t * 7))

    ' halo: stacked translucent disks (denser toward the center)
    For i = 12 To 1 Step -1
        Disk lx, ly, rad * i / 12, _RGBA32(255, 205, 120, a * 14)
    Next
    ' soft rays
    For i = 0 To 3
        k = i * _Pi / 4 + t * .15
        Line (lx - Cos(k) * rad * .5, ly - Sin(k) * rad * .5)-(lx + Cos(k) * rad * .5, ly + Sin(k) * rad * .5), _RGBA32(255, 235, 190, a * 90)
    Next
    ' bright core
    Disk lx, ly, 9, _RGBA32(255, 225, 160, a * 160)
    Disk lx, ly, 6, _RGBA32(255, 245, 215, a * 230)
    Disk lx, ly, 3, _RGBA32(255, 255, 245, 255 * a)
End Sub

' ------------------------------------------------------------
'  Chain and bow (they hang still; only the cap turns with the ball)
' ------------------------------------------------------------
Sub DrawHanger (t)
    Dim a, y, i, tt, x1, y1, x2, y2, k, side
    a = (t - .3) / 2.2
    If a <= 0 Then Exit Sub
    If a > 1 Then a = 1

    ' bead chain
    For y = 0 To 27 Step 9
        Line (cx - 1, y)-(cx + 1, y + 3), _RGBA32(225, 180, 95, 255 * a), BF
    Next
    For i = 0 To 1
        Circle (cx, 40), 5 - i, _RGBA32(235, 195, 110, 255 * a), 0, _Pi(2), 1.6
    Next

    ' bow: two loops (lemniscate of Gerono)
    For k = 0 To 1
        For i = 0 To 71
            tt = i / 72 * _Pi(2)
            x1 = cx + 78 * Cos(tt)
            y1 = 58 + k + 34 * Sin(tt) * Cos(tt) - 16 * Abs(Cos(tt)) ^ 2
            tt = (i + 1) / 72 * _Pi(2)
            x2 = cx + 78 * Cos(tt)
            y2 = 58 + k + 34 * Sin(tt) * Cos(tt) - 16 * Abs(Cos(tt)) ^ 2
            Line (x1, y1)-(x2, y2), _RGBA32(230, 190, 100, 255 * a)
        Next
    Next
    ' ribbon tails curving down and back up
    For side = -1 To 1 Step 2
        For k = 0 To 1
            For i = 0 To 40
                tt = i / 40
                x1 = cx + side * (10 + 150 * tt)
                y1 = 58 + k + 70 * Sin(tt * _Pi) * (1 - tt * .4) - 40 * tt ^ 4
                tt = (i + 1) / 40
                x2 = cx + side * (10 + 150 * tt)
                y2 = 58 + k + 70 * Sin(tt * _Pi) * (1 - tt * .4) - 40 * tt ^ 4
                Line (x1, y1)-(x2, y2), _RGBA32(230, 190, 100, 255 * a)
            Next
        Next
    Next

    DrawCap a
End Sub

' ------------------------------------------------------------
'  Cap: a real rotating cylinder. Its teeth, bead band and wire
'  loop are placed by angle around the axis, so they slide across,
'  squeeze at the edges and pass behind as the ball turns.
' ------------------------------------------------------------
Sub DrawCap (a)
    Dim NT, NB, capT, capB, capW, pass, k, ph, c, s, xc, hw, qx, u, ln, sh, i, kk
    Dim t1, x1, y1, z1, x2, y2, rcy, rr, by
    NT = 14 ' teeth around the rim
    NB = 22 ' beads around the band
    capT = 104: capB = 140: capW = 38 ' teeth end right on the top of the ball

    ' wire loop on top: a ring in a vertical plane that turns with the ball
    rr = 15: rcy = capT - 10
    For i = 0 To 47
        t1 = i / 48 * _Pi(2)
        x1 = cx + rr * Cos(t1) * Cos(rot): y1 = rcy - rr * Sin(t1): z1 = Cos(t1) * Sin(rot)
        t1 = (i + 1) / 48 * _Pi(2)
        x2 = cx + rr * Cos(t1) * Cos(rot): y2 = rcy - rr * Sin(t1)
        sh = .75 + .35 * z1 ' front part brighter, back part dimmer
        For kk = 0 To 1
            Line (x1 + kk, y1)-(x2 + kk, y2), CapColor~&(sh, a)
        Next
    Next

    ' teeth: back ones first (seen through the gaps), then front ones
    For pass = 0 To 1
        For k = 0 To NT - 1
            ph = k * _Pi(2) / NT + rot
            c = Cos(ph): s = Sin(ph)
            If (c >= 0) = (pass = 1) Then
                xc = cx + capW * s
                hw = capW * _Pi / NT * Abs(c) * .8 + .5 ' foreshortened width
                If pass = 1 Then
                    sh = CapShade(s, c)
                Else
                    sh = .3 * CapShade(-s, -c) + .12 ' inner side, in shadow
                End If
                For qx = -hw To hw
                    u = qx / hw
                    ln = 13 * Sqr(FMax(0, 1 - u * u)) + 1
                    Line (xc + qx, capB)-(xc + qx, capB + ln), CapColor~&(sh, a)
                Next
            End If
        Next
    Next

    ' cylinder body with light-driven shading and sliding ridges
    For i = -capW To capW
        s = i / capW: c = Sqr(FMax(0, 1 - s * s))
        sh = CapShade(s, c) * (.85 + .15 * Cos(_Asin(s) * 10 + rot * 10))
        Line (cx + i, capT)-(cx + i, capB), CapColor~&(sh, a)
    Next

    ' top rim (slightly elliptic, we look a bit from above)
    For i = capW To 1 Step -3
        Circle (cx, capT), i, CapColor~&(.45, a), 0, _Pi(2), .12
    Next
    Circle (cx, capT), capW, CapColor~&(1.3, a), 0, _Pi(2), .12

    ' embossed bead band: front beads only, size and position by angle
    by = capT + (capB - capT) * .55
    For k = 0 To NB - 1
        ph = k * _Pi(2) / NB + rot + .1
        c = Cos(ph): s = Sin(ph)
        If c > .08 Then
            xc = cx + capW * s * .99
            sh = CapShade(s, c) * 1.25 + .15
            hw = 1 + 1.6 * c
            Line (xc - hw * .7, by - hw)-(xc + hw * .7, by + hw), CapColor~&(sh, a), BF
            Line (xc - hw * .7, by - hw)-(xc, by), CapColor~&(sh + .5, a), BF ' tiny shine
        End If
    Next
End Sub

' brightness of the cap surface whose normal is (s, 0, c)
Function CapShade (s, c)
    Dim d
    d = s * Lvx + c * Lvz
    If d < 0 Then d = 0
    CapShade = .28 + .8 * d + .7 * d ^ 20
End Function

Function CapColor~& (sh, a)
    CapColor~& = _RGBA32(Int(FMin(255, 235 * sh)), Int(FMin(255, 188 * sh)), Int(FMin(255, 95 * sh)), 255 * a)
End Function

' ------------------------------------------------------------
'  "drag the light" hint at the bottom: appears after the title,
'  gently pulses, and fades away once the light has been dragged
' ------------------------------------------------------------
Sub DrawHint (t, tEnd)
    Dim target, s$, w, x, y, i, ch$, sp, a, oy
    target = 0
    If t > tEnd + 1.2 And draggedOnce = 0 Then target = 1
    hintA = hintA + (target - hintA) * .04
    If hintA < .01 Then Exit Sub

    s$ = "DRAG THE LIGHT"
    If webFonts Then
        _Font fntHint
        sp = 4: y = 762: oy = 9 ' letter spacing, baseline, cross center
    Else
        sp = 3: y = 758: oy = 8
    End If
    _PrintMode _KeepBackground

    ' total width with letter spacing, to center it
    w = 0
    For i = 1 To Len(s$)
        w = w + _PrintWidth(Mid$(s$, i, 1)) + sp
    Next
    w = w - sp
    x = (SCRW - w) / 2

    a = hintA * (.7 + .3 * Sin(t * 2.5))
    Color _RGBA32(225, 185, 110, 255 * a)
    For i = 1 To Len(s$)
        ch$ = Mid$(s$, i, 1)
        _PrintString (x, y), ch$
        x = x + _PrintWidth(ch$) + sp
    Next

    ' small crosses on both sides
    For i = -1 To 1 Step 2
        x = SCRW / 2 + i * (w / 2 + 16)
        Line (x - 2, y + oy)-(x + 2, y + oy), _RGBA32(225, 185, 110, 255 * a)
        Line (x, y + oy - 2)-(x, y + oy + 2), _RGBA32(225, 185, 110, 255 * a)
    Next
End Sub

' ------------------------------------------------------------
'  Mouse / touch: drag the light source around
' ------------------------------------------------------------
Sub HandleMouse
    Dim mx, my, near
    While _MouseInput: Wend
    mx = _MouseX: my = _MouseY
    near = 0
    If ((mx - lx) ^ 2 + (my - ly) ^ 2) < 45 * 45 Then near = 1

    If _MouseButton(1) Then
        If dragging = 0 And near = 1 Then
            dragging = 1
            draggedOnce = 1
            dragDX = lx - mx: dragDY = ly - my
        End If
        If dragging Then
            lx = FMax(10, FMin(SCRW - 10, mx + dragDX))
            ly = FMax(10, FMin(SCRH - 10, my + dragDY))
        End If
    Else
        dragging = 0
    End If

    hovering = near
    ' update the cursor only when the state changes
    If dragging Or near Then
        If cursorState <> 1 Then _MouseShow "LINK": cursorState = 1
    Else
        If cursorState <> 0 Then _MouseShow "DEFAULT": cursorState = 0
    End If
End Sub

' ------------------------------------------------------------
'  The light is a point in front of the ball (LZ radii from the
'  center) at the dragged screen position.
' ------------------------------------------------------------
Sub UpdateLight
    Dim ln
    Px = (lx - cx) / BALLR: Py = (ly - cy) / BALLR: Pz = LZ
    ln = Sqr(Px * Px + Py * Py + Pz * Pz)
    Lvx = Px / ln: Lvy = Py / ln: Lvz = Pz / ln
End Sub

' ------------------------------------------------------------
'  Builds "Merry Christmas" out of glitter: the text is printed
'  with the built-in 8x16 font into a small hidden image, then
'  every lit pixel becomes a cell of gold dots (slanted a bit,
'  for a handwritten feel). No external font is needed.
' ------------------------------------------------------------
Sub BuildTitle
    Dim img As Long, s$, w, h, x, y, k, j, c As _Unsigned Long
    Dim sx, sy, slant
    s$ = "Merry Christmas"
    w = Len(s$) * 8: h = 16
    img = _NewImage(w, h, 32)
    _Dest img
    Line (0, 0)-(w - 1, h - 1), _RGB32(0, 0, 0), BF
    Color _RGB32(255, 255, 255)
    _PrintMode _KeepBackground
    _PrintString (0, 0), s$
    _Dest 0

    titleW = w * TS
    sx = (SCRW - titleW) / 2: sy = 628
    slant = .3 ' italic shear

    _Source img
    nCell = 0: nDot = 0
    For y = 0 To h - 1
        For x = 0 To w - 1
            c = Point(x, y)
            If _Red32(c) > 127 Then
                nCell = nCell + 1
                cellX(nCell) = sx + x * TS + (h - y) * TS * slant
                cellY(nCell) = sy + y * TS
                For k = 1 To 3
                    nDot = nDot + 1
                    j = nDot
                    td(j).x = cellX(nCell) + Rnd * TS
                    td(j).y = cellY(nCell) + Rnd * TS
                    td(j).sz = 1 + Int(Rnd * 2)
                    td(j).br = .7 + Rnd * .6
                    td(j).pal = Int(Rnd * 3)
                    ' written left to right, with a little randomness
                    td(j).dl = .9 * (x / w) + Rnd * .25
                    td(j).ph = Rnd * _Pi(2)
                    td(j).sp = 1.5 + Rnd * 4
                Next
            End If
        Next
    Next
    _Source 0
    _FreeImage img
End Sub

' ------------------------------------------------------------
'  Draws the glitter title (QB64); tt = seconds since it started
' ------------------------------------------------------------
Sub DrawGlitterTitle (tt)
    Dim i, e, lv, fl, tw, k, rr, gg, bb, a
    ' soft body behind the letters so they read as solid shapes
    a = FMin(1, tt / 1.2)
    For i = 1 To nCell
        Line (cellX(i) - 1, cellY(i) - 1)-(cellX(i) + TS, cellY(i) + TS), _RGBA32(200, 150, 60, 34 * a), BF
    Next
    ' glitter dots
    For i = 1 To nDot
        e = tt - td(i).dl
        If e > 0 Then
            lv = FMin(1, e / .4)
            lv = lv * lv * (3 - 2 * lv)
            fl = 1 + 1.4 * Exp(-e * 5)
            tw = Sin(tt * td(i).sp + td(i).ph)
            If tw > 0 Then tw = 1 + .6 * tw ^ 10 Else tw = 1
            k = td(i).br * lv * fl * tw
            Select Case td(i).pal
                Case 0: rr = 255: gg = 222: bb = 140
                Case 1: rr = 232: gg = 182: bb = 88
                Case Else: rr = 190: gg = 140: bb = 60
            End Select
            rr = Int(FMin(255, rr * k)): gg = Int(FMin(255, gg * k)): bb = Int(FMin(255, bb * k))
            Line (td(i).x, td(i).y)-(td(i).x + td(i).sz - 1, td(i).y + td(i).sz - 1), _RGB32(rr, gg, bb), BF
        End If
    Next
End Sub

' ------------------------------------------------------------
'  "Merry Christmas" in the Great Vibes web font (QBJS), with
'  fade-in and a soft glow; f goes from 0 to 1
' ------------------------------------------------------------
Sub DrawWebTitle (f)
    Dim s$, w, x, y, a, i, ox, oy
    If f > 1 Then f = 1
    a = f * f * (3 - 2 * f)
    s$ = "Merry Christmas"

    _Font fnt
    _PrintMode _KeepBackground
    w = _PrintWidth(s$)
    x = (SCRW - w) / 2
    y = 588 + (1 - a) * 16 ' rises slightly while appearing

    ' golden glow
    For i = 0 To 11
        ox = 3 * Cos(i * _Pi(2) / 12): oy = 3 * Sin(i * _Pi(2) / 12)
        Color _RGBA32(200, 150, 60, 22 * a)
        _PrintString (x + ox, y + oy), s$
    Next
    ' text
    Color _RGBA32(240, 200, 115, 255 * a)
    _PrintString (x, y), s$
End Sub

' filled circle made of horizontal spans
Sub Disk (x, y, rd, col As _Unsigned Long)
    Dim dy, w
    For dy = -rd To rd
        w = Sqr(FMax(0, rd * rd - dy * dy))
        Line (x - w, y + dy)-(x + w, y + dy), col, BF
    Next
End Sub

' QBJS has no _MAX/_MIN, so we define our own
Function FMax (a, b)
    If a > b Then FMax = a Else FMax = b
End Function

Function FMin (a, b)
    If a < b Then FMin = a Else FMin = b
End Function
