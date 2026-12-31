;============================================================
; MOHAN SYMMETRIC SPIRAL INDUCTOR GENERATOR   v9  (UMC 65 nm, 1P8M + AL)
;
;   v10 = v9 + CENTRE TAP (nothing else changed):
;       - the strand A / B joint (centre connection) gets a via stack down
;         to the metal BELOW the underpass (ME8 / ME7 -> tap on ME6) and a
;         straight tap line on that metal, running out on the side
;         opposite the P1 / P2 ports (mohanTapSide = "bottom").
;       - label + real pin "CT" on the tap end (same scheme as P1 / P2).
;       - settings: mohanMakeTap (t / nil), mohanTapSide ("bottom" / "top"),
;         mohanTapWidthUm (nil = same as W), mohanLabelCT ("CT").
;
;   v9: matched to umc65LL_1p8m1T1U_AL12K_v1.proc (EMX process file):
;       - ONLY ME1..ME8 exist in that stack (ME8 = 3.25 um ultra-thick Cu,
;         ME7 = 0.36 um thick, ME2..ME6 = 0.22 um).  ME9 / ME10 are NOT in
;         the .proc, so anything drawn on them is invisible to EMX
;         ("labels for port P000 not found").  Default is now
;         spiral ME8, underpass ME7.  mohanProcMaxMetal enforces this.
;       - port labels are now put on the "drw" purpose FIRST, so they
;         stream out on the same GDS layer / datatype as the metal
;         (ME8 = l60t0 in the .proc).  "lbl" etc. are only fall-backs.
;       - thickness / resistivity in mohanLayerDB come from the .proc.
;
; Port of v7 (X-FAB XT018) to the UMC 65 nm layer set seen in the LSW:
;     ME1..ME10  (metals)   VI1..VI9 (vias)   purpose "drw"
;     VIk joins MEk and ME(k+1).  There are NO special thick-top-metal
;     cut layers (VIATP / VIATPL of XT018): every connection is a plain
;     VIk, so the underpass stack is  VIk + ME(k+1) pad ... VI(top-1).
;
; WHAT CHANGED vs v7
;   - layer names  MET1..5 / METTP / METTPL  ->  ME1..ME10
;   - cut layers   VIA2..4 / VIATP / VIATPL  ->  VI1..VI9
;   - purposes     "drawing" -> "drw" (several fall-backs are probed)
;   - mohanXfabSetup() -> mohanUmcSetup(spiralNum underNum)
;   - "highest lower metal" logic removed (not needed in UMC)
;   - 35 um track-width limit of XT018 removed (set mohanMaxTrackWUm
;     if your DRM has one)
;   - geometry engine (0.01 um grid, 90/135 deg, rectoct, pins, labels,
;     fit check, Mohan estimate, design search) is UNCHANGED.
;     0.01 um is a multiple of the 65 nm manufacturing grid (0.005 um).
;
; !!! RULE VALUES TO VERIFY !!!
;   The layer NAMES come from your LSW screenshots and are certain.
;   The NUMBERS (thickness, resistivity, min W / S, via size / spacing /
;   enclosure) are placeholders from typical 65 nm values: I have no
;   access to your UMC design-rule manual.  They are collected in two
;   tables, mohanLayerDB and mohanViaDB, below.  Open the DRM / DRC deck
;   and overwrite them before you trust the layout to be DRC clean.
;   The tables are the ONLY place that needs editing.
;
; SHAPES   "octagon" | "square" | "rectoct"  (tall octagon, see v7)
;   Dout = outer WIDTH,  height = mohanAspect*Dout,
;   cut  = mohanChamferK * half width.
;   Hexagon (120 deg) / circle are not drawn: they need non-90/135 deg
;   angles and are rejected by the rule checker of most 65 nm decks.
;
; PORTS / PINS  as in v6 / v7 (label + real pin on the spiral metal).
;
; USAGE
;   load("sym_inductor_umc65_v9.il")
;   mohanUmcSetup(8 7)               ; spiral ME8, underpass ME7
;   mohanDiag()                       ; check layers / purposes / vias
;   mohanRunDesignAndDraw(mohanGetCV() 4.56e-9 2.4e9 "rectoct" nil nil 0.03 2.0)
;   mohanDrawSym(N W_um S_um Dout_um "rectoct")
;
; The L / Q numbers are ESTIMATES (Mohan formula, metal loss only).
; Final L, Rs, Q must come from EMX.
;============================================================


;============================================================
; USER SETTINGS
;============================================================
unless(boundp('mohanSpiralLayer)  mohanSpiralLayer = "ME8")
unless(boundp('mohanUnderLayer)   mohanUnderLayer  = "ME7")
; purposes tried (in this order) for the VI cut layers
unless(boundp('mohanCutPurposes)  mohanCutPurposes = list("drw" "drawing"))
; maximum track width of the spiral layer in um (nil = no check).
; Fill in from the DRM if it has a "wide metal" limit.
; highest metal that exists in the EMX .proc (1P8M: 8).  Layers above it
; are not seen by EMX.  Set to 10 only if your .proc really has ME9/ME10.
unless(boundp('mohanProcMaxMetal) mohanProcMaxMetal = 8)
unless(boundp('mohanMaxTrackWUm)  mohanMaxTrackWUm = nil)
unless(boundp('mohanLabelPurposes) mohanLabelPurposes = list("drw" "drawing" "lbl" "txt" "TEXT" "text" "pin"))
unless(boundp('mohanMetalPurposes) mohanMetalPurposes = list("drw" "drawing" "net" "dg"))
unless(boundp('mohanPortStubLen)  mohanPortStubLen = 20.0)
unless(boundp('mohanLabelHeight)  mohanLabelHeight = 14.0)
; pin label names.  For LVS of the bare spiral set mohanLabelP2 = "P1"
unless(boundp('mohanLabelP1)      mohanLabelP1 = "P1")
unless(boundp('mohanLabelP2)      mohanLabelP2 = "P2")
unless(boundp('mohanMaxFillRatio) mohanMaxFillRatio = 0.5)
; port label position: ON the end edge of the stub. Units of 0.01 um.
unless(boundp('mohanLabelInsetU)  mohanLabelInsetU = 0)

; real pins (terminal + pin shape on the spiral metal); nil = labels only
unless(boundp('mohanMakePins)     mohanMakePins = t)
; purposes tried for the pin shape, in this order
unless(boundp('mohanPinPurposes)  mohanPinPurposes = list("pin" "drw" "drawing"))

; --- shape "rectoct" ---------------------------------------
; height / width of the outer outline (hexagon proportion = 1.155)
unless(boundp('mohanAspect)       mohanAspect = 1.155)
; corner cut as a fraction of the half width of the outer ring
; (0 = square corner, 0.5858 = regular octagon corner)
unless(boundp('mohanChamferK)     mohanChamferK = 0.5)

; --- centre tap ---------------------------------------------
; t = draw the centre tap, nil = plain 2-port inductor (as v9)
unless(boundp('mohanMakeTap)     mohanMakeTap = t)
; side the tap leaves the inductor: "bottom" (opposite the ports) | "top"
unless(boundp('mohanTapSide)     mohanTapSide = "bottom")
; tap track width in um (nil = same as W; never wider than W)
unless(boundp('mohanTapWidthUm)  mohanTapWidthUm = nil)
; pin label of the centre tap
unless(boundp('mohanLabelCT)     mohanLabelCT = "CT")

; port data of the last drawn spiral (used by mohanFixLabels)
mohanPortLeft  = nil
mohanPortRight = nil
mohanLastTopL  = nil
mohanLastWU    = nil

; metal model for the Q estimate (overridden by the layer data)
unless(boundp('mohanMetalThicknessUm) mohanMetalThicknessUm = 3.25)
unless(boundp('mohanMetalRhoUohmM)    mohanMetalRhoUohmM = 0.01625)

; design search ranges (um)
unless(boundp('mohanNmin)          mohanNmin = 1)
unless(boundp('mohanNmax)          mohanNmax = 8)
unless(boundp('mohanWminUm)        mohanWminUm = 4.0)
unless(boundp('mohanWmaxUm)        mohanWmaxUm = 30.0)
unless(boundp('mohanWstepUm)       mohanWstepUm = 2.0)
unless(boundp('mohanSpacingListUm) mohanSpacingListUm = list(1.0 2.0 3.0 4.0))
unless(boundp('mohanDoutMinUm)     mohanDoutMinUm = 80.0)
unless(boundp('mohanDoutMaxUm)     mohanDoutMaxUm = 500.0)
unless(boundp('mohanDoutStepUm)    mohanDoutStepUm = 2.0)

mohanShapeCount = 0
mohanCutCount   = 0
mohanPadCount   = 0


;============================================================
; LAYER DATA  ("NAME" thickness_um rho_uOhm*m minW_um minS_um)
; thickness (um) and rho (uOhm*m = Rsheet*thickness) are TAKEN FROM the EMX
; .proc (ME8: 32.5 kA, 5 mOhm/sq).  minW / minS are still PLACEHOLDERS (nil)
; - take them from the DRM.   thickness / rho only feed the Q ESTIMATE (EMX uses the real stack);
; minW / minS (nil = not checked) are checked before drawing the SPIRAL
; layer.  Put the real values for ME10 (or whichever layer you use).
;============================================================
mohanLayerDB = list(
    list("ME1"   0.18 0.025   nil nil)
    list("ME2"   0.22 0.023   nil nil)
    list("ME3"   0.22 0.023   nil nil)
    list("ME4"   0.22 0.023   nil nil)
    list("ME5"   0.22 0.023   nil nil)
    list("ME6"   0.22 0.023   nil nil)
    list("ME7"   0.36 0.024   nil nil)
    list("ME8"   3.25 0.01625 nil nil)
)

procedure( mohanLayerRec(name)
    when(name assoc(upperCase(name) mohanLayerDB))
)
procedure( mohanLayerMinW(name)
    let((r) r = mohanLayerRec(name) when(r nth(3 r)))
)
procedure( mohanLayerMinS(name)
    let((r) r = mohanLayerRec(name) when(r nth(4 r)))
)
procedure( mohanEffMetal(name)
    let((r)
        r = mohanLayerRec(name)
        if(r then list(nth(1 r) nth(2 r))
             else list(mohanMetalThicknessUm mohanMetalRhoUohmM))
    )
)

;------------------------------------------------------------
; vias  ("VIk" cut spacing enclosure), units of 0.01 um.
; VIk joins MEk and ME(k+1).   *** PLACEHOLDERS - VERIFY ***
;   cut        : fixed via size of the DRM
;   spacing    : the spacing WE USE between cuts (>= DRM minimum)
;   enclosure  : the metal enclosure WE USE around the cut array
; cut and spacing must be EVEN numbers of units (grid safety).
; VI1..VI7 : small 0.10 um vias,  VI8 / VI9 : larger vias of the
; thick top metals (check: in many 65 nm flows these are ~0.36 um).
;------------------------------------------------------------
mohanViaDB = list(
    list("VI1"  10 20  6)
    list("VI2"  10 20  6)
    list("VI3"  10 20  6)
    list("VI4"  10 20  6)
    list("VI5"  10 20  6)
    list("VI6"  10 20  6)
    list("VI7"  10 20  6)
    list("VI8"  36 70 12)
    list("VI9"  36 70 12)
)

procedure( mohanViaRec(k)
    assoc(sprintf(nil "VI%d" k) mohanViaDB)
)

; "ME10" -> 10, "ME9" -> 9, anything else -> nil
procedure( mohanMetalNum(name)
    let((u)
        u = upperCase(name)
        when(rexMatchp("^ME[0-9]+$" u)
            atoi(substring(u 3 strlen(u)-2))
        )
    )
)

; plan = list(steps finalCutLPP finalCutU finalSpU finalEncU topName)
;   steps = list of  list(viaLPP cutU spU encU padLPP) from the underpass
;           metal up to the layer just below the spiral.
;   padLPP = the metal ABOVE that via.  Final cut = VI(top-1) -> spiral.
procedure( mohanStackPlan(cv underName topName)
    let((kU kS steps k vrec vl pl fvrec fl msg)
        kU = mohanMetalNum(underName)
        kS = mohanMetalNum(topName)
        unless(and(kU kS)
            error("Spiral and underpass layers must be named ME1..ME10 (set mohanSpiralLayer / mohanUnderLayer)."))
        when(kU >= kS
            msg = sprintf(nil "Underpass %s must be BELOW the spiral layer %s." underName topName)
            error(msg))
        when(kS > mohanProcMaxMetal
            msg = sprintf(nil "Spiral layer %s is above ME%d, the highest metal of the EMX .proc. EMX would not see it. Use ME%d or lower (or raise mohanProcMaxMetal if your .proc has more metals)." topName mohanProcMaxMetal mohanProcMaxMetal)
            error(msg))
        steps = nil
        for(k kU kS-2
            vrec = mohanViaRec(k)
            unless(vrec
                msg = sprintf(nil "No via data for VI%d. Add it to mohanViaDB." k)
                error(msg))
            vl = mohanNeedLPP(cv car(vrec) mohanCutPurposes)
            pl = mohanNeedLPP(cv sprintf(nil "ME%d" k+1) mohanMetalPurposes)
            steps = append(steps list(list(vl nth(1 vrec) nth(2 vrec) nth(3 vrec) pl)))
        )
        fvrec = mohanViaRec(kS-1)
        unless(fvrec
            msg = sprintf(nil "No via data for VI%d. Add it to mohanViaDB." kS-1)
            error(msg))
        fl = mohanNeedLPP(cv car(fvrec) mohanCutPurposes)
        list(steps fl nth(1 fvrec) nth(2 fvrec) nth(3 fvrec) topName)
    )
)

; one complete connection at (cx cy):  [VIk + pad on ME k+1] ... + final VI
procedure( mohanCutStack(cv plan cx cy wU)
    let((h r)
        h = quotient(wU 2)
        foreach(st car(plan)
            r = car(errset(
                dbCreateRect(cv nth(4 st)
                    list(list(mohanUm(cx-h) mohanUm(cy-h))
                         list(mohanUm(cx+h) mohanUm(cy+h))))
                nil))
            if(r then
                mohanPadCount = mohanPadCount + 1
            else
                printf("ERROR: stack pad failed on %L at (%g %g)\n" nth(4 st) mohanUm(cx) mohanUm(cy))
            )
            mohanCutArray(cv nth(0 st) cx cy wU nth(1 st) nth(2 st) nth(3 st))
        )
        mohanCutArray(cv nth(1 plan) cx cy wU nth(2 plan) nth(3 plan) nth(4 plan))
        t
    )
)

procedure( mohanCutName(topName)
    sprintf(nil "VI%d" mohanMetalNum(topName)-1)
)


;============================================================
; SMALL INTEGER HELPERS  (all drawing maths is in units of 0.01 um)
;============================================================
procedure( mohanNeg(x)  difference(0 x) )

procedure( mohanCeil(x)
    let((k)
        k = fix(x)
        if(k < x then k + 1 else k)
    )
)

; um -> units (integer), forced to an EVEN number of units (0.02 um)
procedure( mohanEvenU(um)
    let((u)
        u = round(um*100.0)
        when(oddp(u) u = u + 1)
        u
    )
)

; units -> um
procedure( mohanUm(u)  u/100.0 )

; remove duplicate and collinear points of a polyline (integer units)
procedure( mohanClean(pts)
    let((out acc k a b c cr dt)
        out = nil
        foreach(q pts
            when(or(null(out)
                    car(q) != car(car(out))
                    cadr(q) != cadr(car(out)))
                out = cons(q out)
            )
        )
        out = reverse(out)
        if(length(out) < 3 then
            out
        else
            acc = list(car(out))
            for(k 1 length(out)-2
                a = car(acc)
                b = nth(k out)
                c = nth(k+1 out)
                cr = (car(b)-car(a))*(cadr(c)-cadr(b)) - (cadr(b)-cadr(a))*(car(c)-car(b))
                dt = (car(b)-car(a))*(car(c)-car(b)) + (cadr(b)-cadr(a))*(cadr(c)-cadr(b))
                unless(and(cr == 0 dt > 0)
                    acc = cons(b acc)
                )
            )
            acc = cons(car(last(out)) acc)
            reverse(acc)
        )
    )
)


;============================================================
; FIND THE LAYOUT CELLVIEW (geGetEditCellView() is nil from the CIW)
; windows() does not exist in every Virtuoso version -> guarded
;============================================================
procedure( mohanWindowList()
    or(car(errset(windows() nil))
       car(errset(hiGetWindowList() nil)))
)

procedure( mohanGetCV()
    let((cv)
        cv = car(errset(geGetEditCellView() nil))
        unless(cv
            foreach(win mohanWindowList()
                unless(cv
                    cv = car(errset(geGetEditCellView(win) nil))
                    when(cv
                        unless(and(equal(cv~>cellViewType "maskLayout")
                                   member(cv~>mode list("a" "w")))
                            cv = nil
                        )
                    )
                )
            )
        )
        cv
    )
)


;============================================================
; LAYER RESOLVING  (case-insensitive name + probe of the purpose)
; returns list(realName purpose) or nil
;============================================================
procedure( mohanRealLayerName(cv lname)
    let((tf real)
        real = nil
        tf = car(errset(techGetTechFile(cv) nil))
        when(tf
            foreach(l tf~>layers
                when(and(null(real) equal(upperCase(l~>name) upperCase(lname)))
                    real = l~>name
                )
            )
        )
        real
    )
)

procedure( mohanProbeLPP(cv lname purposes)
    let((real res tmp)
        real = mohanRealLayerName(cv lname)
        res = nil
        when(real
            foreach(pur purposes
                unless(res
                    tmp = car(errset(
                        dbCreateRect(cv list(real pur)
                                     list(list(0.0 0.0) list(1.0 1.0)))
                        nil))
                    when(tmp
                        dbDeleteObject(tmp)
                        res = list(real pur)
                    )
                )
            )
        )
        res
    )
)

procedure( mohanNeedLPP(cv lname purposes)
    let((res tf msg)
        res = mohanProbeLPP(cv lname purposes)
        unless(res
            printf("Layers in the tech file that start with ME or VI:\n")
            tf = car(errset(techGetTechFile(cv) nil))
            when(tf
                foreach(l tf~>layers
                    when(or(rexMatchp("^ME" upperCase(l~>name))
                            rexMatchp("^VI" upperCase(l~>name)))
                        printf("   %s\n" l~>name)
                    )
                )
            )
            msg = sprintf(nil "Layer %s cannot be drawn in this cellview (name or purpose). See list above." lname)
            error(msg)
        )
        res
    )
)


;============================================================
; DRAWING PRIMITIVES (coordinates given in units of 0.01 um)
;============================================================
; sign of an integer
procedure( mohanSgn(v)
    if(v > 0 then 1 else if(v < 0 then difference(0 1) else 0))
)

; line of one centre-line segment:  list(a b c0 d)
;   the two edges of the strip are  a*x + b*y = c0 +- d
;   axis segment : (a b) = unit left normal, d = W/2
;   45 deg       : (a b) = (+-1 +-1), d = ceil(0.7071*W)   (rounded OUTWARD
;                  so every corner lands on an integer grid point)
procedure( mohanSeg(p1 p2 wU)
    let((dx dy a b d c0)
        dx = car(p2) - car(p1)
        dy = cadr(p2) - cadr(p1)
        cond(
            (dy == 0  a = 0  b = mohanSgn(dx)  d = quotient(wU 2))
            (dx == 0  a = mohanNeg(mohanSgn(dy))  b = 0  d = quotient(wU 2))
            (t        a = mohanNeg(mohanSgn(dy))  b = mohanSgn(dx)  d = mohanCeil(0.70710678*wU))
        )
        c0 = a*car(p1) + b*cadr(p1)
        list(a b c0 d)
    )
)

; mitre corner of two consecutive segment edges  (side = 1 left, -1 right)
procedure( mohanCorner(sa sb side)
    let((a1 b1 c1 a2 b2 c2 det)
        a1 = nth(0 sa)
        b1 = nth(1 sa)
        c1 = nth(2 sa) + side*nth(3 sa)
        a2 = nth(0 sb)
        b2 = nth(1 sb)
        c2 = nth(2 sb) + side*nth(3 sb)
        det = a1*b2 - a2*b1
        list(quotient(c1*b2 - c2*b1 det) quotient(a1*c2 - a2*c1 det))
    )
)

; closed polygon outline of a centre-line polyline (integer units)
procedure( mohanOutline(pts wU)
    let((n segs k Lp Rp s a b dd q)
        n = length(pts)
        segs = nil
        for(k 0 n-2
            segs = cons(mohanSeg(nth(k pts) nth(k+1 pts) wU) segs)
        )
        segs = reverse(segs)
        dd = quotient(wU 2)
        Lp = nil
        Rp = nil
        for(k 0 n-1
            q = nth(k pts)
            cond(
                (k == 0
                    s = nth(0 segs)
                    a = nth(0 s)
                    b = nth(1 s)
                    Lp = cons(list(car(q)+a*dd cadr(q)+b*dd) Lp)
                    Rp = cons(list(car(q)-a*dd cadr(q)-b*dd) Rp))
                (k == n-1
                    s = nth(n-2 segs)
                    a = nth(0 s)
                    b = nth(1 s)
                    Lp = cons(list(car(q)+a*dd cadr(q)+b*dd) Lp)
                    Rp = cons(list(car(q)-a*dd cadr(q)-b*dd) Rp))
                (t
                    Lp = cons(mohanCorner(nth(k-1 segs) nth(k segs) 1) Lp)
                    Rp = cons(mohanCorner(nth(k-1 segs) nth(k segs) difference(0 1)) Rp))
            )
        )
        ; Lp, Rp are reversed (last point first)
        append(reverse(Lp) Rp)
    )
)

; draw a strip along a polyline as a POLYGON whose every vertex is on the
; 0.01 um grid and whose edges are only 0/90/45 deg
; (a PATH with 135 deg bends has off-grid outline vertices -> OFFGRID errors)
procedure( mohanPath(cv lpp ptsU wU)
    let((pts um res poly)
        pts = mohanClean(ptsU)
        res = t
        when(length(pts) >= 2
            poly = mohanOutline(pts wU)
            um = mapcar(lambda((q) list(mohanUm(car(q)) mohanUm(cadr(q)))) poly)
            res = car(errset(dbCreatePolygon(cv lpp um) nil))
            if(res then
                mohanShapeCount = mohanShapeCount + 1
            else
                printf("ERROR: dbCreatePolygon failed on %L  points %L\n" lpp um)
            )
        )
        res
    )
)

; array of fixed-size cuts that fits a square pad of side wU centred
; on (cx cy);  cutU spU encU in units
procedure( mohanCutArray(cv cutLPP cx cy wU cutU spU encU)
    let((avail pitch nn a b xc yc h r)
        avail = wU - 2*encU
        pitch = cutU + spU
        nn = 1
        when(avail > cutU
            nn = max(1 quotient(avail + spU pitch))
        )
        h = quotient(cutU 2)
        for(a 0 nn-1
            for(b 0 nn-1
                xc = cx + quotient((2*a - nn + 1)*pitch 2)
                yc = cy + quotient((2*b - nn + 1)*pitch 2)
                r = car(errset(
                    dbCreateRect(cv cutLPP
                        list(list(mohanUm(xc-h) mohanUm(yc-h))
                             list(mohanUm(xc+h) mohanUm(yc+h))))
                    nil))
                if(r then
                    mohanCutCount = mohanCutCount + 1
                else
                    printf("ERROR: cut rectangle failed at (%g %g)\n" mohanUm(xc) mohanUm(yc))
                )
            )
        )
        nn
    )
)

procedure( mohanCreateLabel(cv layerName ptU txt)
    let((lab pt)
        lab = nil
        pt = list(mohanUm(car(ptU)) mohanUm(cadr(ptU)))
        foreach(ps mohanLabelPurposes
            unless(lab
                lab = car(errset(
                    dbCreateLabel(cv list(layerName ps) pt txt
                        "centerCenter" "R0" "roman" mohanLabelHeight)
                    nil))
                when(lab printf("Label %s created on %s %s\n" txt layerName ps))
            )
        )
        unless(lab printf("WARNING: label %s could not be created\n" txt))
        lab
    )
)

; delete every label whose text is in names (avoids duplicate P1 / P2)
procedure( mohanDeleteLabels(cv names)
    let((n)
        n = 0
        foreach(shp cv~>shapes
            when(and(equal(shp~>objType "label") member(shp~>theLabel names))
                dbDeleteObject(shp)
                n = n + 1
            )
        )
        n
    )
)

; distance (um) from point to segment
procedure( mohanSegDist(px py ax ay bx by)
    let((dx dy len2 u qx qy)
        dx = bx - ax
        dy = by - ay
        len2 = dx*dx + dy*dy
        if(len2 == 0.0 then u = 0.0
            else u = ((px - ax)*dx + (py - ay)*dy)/len2)
        when(u < 0.0 u = 0.0)
        when(u > 1.0 u = 1.0)
        qx = ax + u*dx
        qy = ay + u*dy
        sqrt((px - qx)*(px - qx) + (py - qy)*(py - qy))
    )
)

; smallest distance (um) from a label to an edge of any polygon / rect
; on the same layer  (works for any shape)
procedure( mohanLabelEdgeDist(cv lab)
    let((px py best pts n k a b d bb)
        px = car(lab~>xy)
        py = cadr(lab~>xy)
        best = 1.0e9
        foreach(shp cv~>shapes
            pts = nil
            when(equal(shp~>layerName lab~>layerName)
                cond(
                    (equal(shp~>objType "polygon")
                        pts = shp~>points)
                    (equal(shp~>objType "rect")
                        bb = shp~>bBox
                        pts = list(list(car(car(bb))  cadr(car(bb)))
                                   list(car(cadr(bb)) cadr(car(bb)))
                                   list(car(cadr(bb)) cadr(cadr(bb)))
                                   list(car(car(bb))  cadr(cadr(bb)))))
                )
            )
            n = length(pts)
            for(k 0 n - 1
                a = nth(k pts)
                b = nth(mod(k + 1 n) pts)
                d = mohanSegDist(px py car(a) cadr(a) car(b) cadr(b))
                when(d < best best = d)
            )
        )
        best
    )
)

procedure( mohanVerifyPorts(cv names)
    let((d allOk)
        allOk = t
        foreach(lab cv~>shapes
            when(and(equal(lab~>objType "label") member(lab~>theLabel names))
                d = mohanLabelEdgeDist(cv lab)
                if(d <= 0.05 then
                    printf("  port label %s at (%g %g) : %g um from metal edge  OK\n"
                        lab~>theLabel car(lab~>xy) cadr(lab~>xy) d)
                else
                    allOk = nil
                    printf("  WARNING: port label %s at (%g %g) is %g um from the nearest edge - EMX will ignore it\n"
                        lab~>theLabel car(lab~>xy) cadr(lab~>xy) d)
                )
            )
        )
        allOk
    )
)

; rec = list(stubStartPoint nextPoint)  (units 0.01 um)
; label point = stub start (centre of the END EDGE), moved inward by the inset
procedure( mohanPortLabelPt(rec)
    let((p q dx dy)
        p = car(rec)
        q = cadr(rec)
        dx = mohanSgn(car(q) - car(p))
        dy = mohanSgn(cadr(q) - cadr(p))
        list(car(p) + dx*mohanLabelInsetU  cadr(p) + dy*mohanLabelInsetU)
    )
)

; delete the terminals (and their pin shapes) of an earlier run
procedure( mohanDeletePins(cv names)
    let((figs n)
        figs = nil
        n = 0
        foreach(trm cv~>terminals
            when(member(trm~>name names)
                foreach(pn trm~>pins
                    foreach(fg pn~>figs
                        figs = cons(fg figs)
                    )
                )
                dbDeleteObject(trm)
                n = n + 1
            )
        )
        foreach(fg figs
            errset(dbDeleteObject(fg) nil)
        )
        n
    )
)

; real pin: net + terminal + W x W pin rectangle at the end of the stub,
; on the same metal as the spiral.  rec = list(stubStart nextPoint)
procedure( mohanCreatePin(cv layerName rec pinWU txt)
    let((p q dx dy px py hw len x1 y1 x2 y2 net trm fig pin usedPur)
        p  = car(rec)
        q  = cadr(rec)
        dx = mohanSgn(car(q) - car(p))
        dy = mohanSgn(cadr(q) - cadr(p))
        px = car(p)
        py = cadr(p)
        hw  = quotient(pinWU 2)
        len = min(pinWU 2000)
        if(dy != 0 then
            x1 = px - hw
            x2 = px + hw
            y1 = py
            y2 = py + dy*len
        else
            y1 = py - hw
            y2 = py + hw
            x1 = px
            x2 = px + dx*len
        )

        ; pin shape on the spiral metal
        fig = nil
        usedPur = nil
        foreach(pur mohanPinPurposes
            unless(fig
                fig = car(errset(
                    dbCreateRect(cv list(layerName pur)
                        list(list(mohanUm(min(x1 x2)) mohanUm(min(y1 y2)))
                             list(mohanUm(max(x1 x2)) mohanUm(max(y1 y2)))))
                    nil))
                when(fig usedPur = pur)
            )
        )

        ; net + terminal (reused when both ports carry the same name)
        net = car(errset(dbFindNetByName(cv txt) nil))
        unless(net net = car(errset(dbMakeNet(cv txt) nil)))
        trm = car(errset(dbFindTermByName(cv txt) nil))
        when(and(net null(trm))
            trm = car(errset(dbCreateTerm(net txt "inputOutput") nil))
        )

        pin = nil
        when(and(net fig)
            pin = car(errset(dbCreatePin(net fig txt) nil))
            unless(pin
                pin = car(errset(dbCreatePin(net fig) nil))
            )
        )

        if(pin then
            printf("Pin %s created on %s %s\n" txt layerName usedPur)
        else
            printf("WARNING: pin %s could not be created (shape %L, net %L)\n" txt fig net)
        )
        pin
    )
)

; pinW = pin / track width in units (nil = labels only)
procedure( mohanPlacePorts(cv topL pL pR @optional (pinW nil))
    let((nDel)
        nDel = mohanDeleteLabels(cv list(mohanLabelP1 mohanLabelP2))
        when(nDel > 0
            printf("Removed %d old port label(s) before placing new ones\n" nDel))
        when(and(mohanMakePins pinW)
            errset(mohanDeletePins(cv list(mohanLabelP1 mohanLabelP2)) nil)
        )
        mohanCreateLabel(cv car(topL) mohanPortLabelPt(pL) mohanLabelP1)
        mohanCreateLabel(cv car(topL) mohanPortLabelPt(pR) mohanLabelP2)
        when(and(mohanMakePins pinW)
            mohanCreatePin(cv car(topL) pL pinW mohanLabelP1)
            mohanCreatePin(cv car(topL) pR pinW mohanLabelP2)
        )
        mohanVerifyPorts(cv list(mohanLabelP1 mohanLabelP2))
        t
    )
)

; repair the labels / pins of the spiral drawn in this session
procedure( mohanFixLabels()
    let((cv)
        cv = mohanGetCV()
        unless(cv error("No editable layout cellview found."))
        unless(and(mohanPortLeft mohanLastTopL)
            error("No spiral was drawn in this session. Redraw with mohanDrawSym()."))
        mohanPlacePorts(cv mohanLastTopL mohanPortLeft mohanPortRight mohanLastWU)
    )
)

procedure( mohanFitView(cv halfUm)
    foreach(win mohanWindowList()
        when(eq(car(errset(geGetEditCellView(win) nil)) cv)
            errset(hiZoomIn(win list(list(0.0-halfUm 0.0-halfUm) list(halfUm halfUm))) nil)
        )
    )
    t
)


;============================================================
; CENTRE TAP
;   The centre connection (strand A / B joint) sits on the innermost
;   ring at x = 0.  The tap leaves it on the metal BELOW the underpass
;   (ME6 for underpass ME7), so it passes under every crossover without
;   touching the underpass metal.  Stack: spiral -> ... -> tap metal at
;   (0, yEnd), then a straight line along x = 0 to beyond the outer ring.
;============================================================
; rec = list(tipPoint centrePoint)  (units 0.01 um)
procedure( mohanPlaceTap(cv tapL rec pinWU)
    let((nDel)
        nDel = mohanDeleteLabels(cv list(mohanLabelCT))
        when(nDel > 0
            printf("Removed %d old tap label(s) before placing the new one\n" nDel))
        when(and(mohanMakePins pinWU)
            errset(mohanDeletePins(cv list(mohanLabelCT)) nil)
        )
        mohanCreateLabel(cv car(tapL) mohanPortLabelPt(rec) mohanLabelCT)
        when(and(mohanMakePins pinWU)
            mohanCreatePin(cv car(tapL) rec pinWU mohanLabelCT)
        )
        mohanVerifyPorts(cv list(mohanLabelCT))
        t
    )
)

procedure( mohanDrawCentreTap(cv n wU b0 p topName underName)
    let((kU tapName tapL tplan tWU sgl yEnd stub ySide yTip y0 rec)
        kU = mohanMetalNum(underName)
        if(kU < 2 then
            printf("WARNING: centre tap needs a metal below the underpass %s - tap skipped\n" underName)
            nil
        else
            tapName = sprintf(nil "ME%d" kU-1)
            tapL    = mohanNeedLPP(cv tapName mohanMetalPurposes)
            tplan   = mohanStackPlan(cv tapName topName)

            tWU = wU
            when(mohanTapWidthUm
                tWU = mohanEvenU(mohanTapWidthUm)
                when(tWU > wU tWU = wU)
            )

            ; same y as the centre connection drawn by mohanDrawSymSpiral
            sgl  = if(evenp(n-1) then -1 else 1)
            yEnd = sgl*(b0 - (n-1)*p)

            stub  = round(mohanPortStubLen*100.0)
            ySide = if(equal(mohanTapSide "top") then 1 else -1)
            yTip  = ySide*(b0 + stub)
            ; start half a width behind the centre so the metal encloses the via array
            y0    = yEnd - ySide*quotient(tWU 2)

            mohanPath(cv tapL list(list(0 y0) list(0 yTip)) tWU)
            mohanCutStack(cv tplan 0 yEnd tWU)

            rec = list(list(0 yTip) list(0 yEnd))
            mohanPlaceTap(cv tapL rec tWU)

            printf("Centre tap %s on %s, width %g um, leaves the %s  (stack %s -> %s)\n"
                mohanLabelCT tapName mohanUm(tWU) if(ySide < 0 then "bottom" else "top")
                tapName topName)
            t
        )
    )
)


;============================================================
; SHAPE DATA
;============================================================
; height / width of the outer outline
procedure( mohanAspectOf(shape)
    if(equal(shape "rectoct") mohanAspect 1.0)
)


;============================================================
; MOHAN ESTIMATE  (metres)
;
; Square and octagon use the published coefficients. "rectoct" blends
; the square and octagon coefficients with alpha (0 = square corner,
; 1 = octagon corner) and uses the equivalent square of the same area
; (sqrt(width*height)) for davg and the fill ratio. It is an estimate
; only (about +-10 %); EMX has the final word.
;============================================================
procedure( mohanCoeffs(shape @optional (alpha 1.0))
    let((a c1 c2 c3 c4)
        a = max(0.0 min(1.0 alpha))
        cond(
            (equal(shape "octagon")
                list(1.07 2.29 0.00 0.19))
            (equal(shape "rectoct")
                c1 = 1.27 - 0.20*a
                c2 = 2.07 + 0.22*a
                c3 = 0.18 - 0.18*a
                c4 = 0.13 + 0.06*a
                list(c1 c2 c3 c4))
            (t
                list(1.27 2.07 0.18 0.13))
        )
    )
)
procedure( mohanPerimFactor(shape)
    cond(
        (equal(shape "octagon") 3.3137)
        (equal(shape "rectoct") 3.6)
        (t 4.0)
    )
)
procedure( mohanGetValue(plist key)
    let((i value)
        value = nil
        i = 0
        while(i < length(plist)
            when(equal(nth(i plist) key)
                value = nth(i+1 plist)
                i = length(plist)
            )
            i = i + 2
        )
        value
    )
)

; returns list("din" inner width, "davg" equivalent average diameter,
;              "rho" fill ratio, "len" conductor length, "alpha" corner factor)
procedure( mohanGeometry(n w s dout @optional (shape "octagon"))
    let((asp hout p win hin a0 b0 c0 cc len asum al i a b c dEqO dEqI davg rho)
        asp  = mohanAspectOf(shape)
        hout = asp*dout
        p    = w + s
        win  = dout - 2.0*w - 2.0*(n-1)*p
        hin  = hout - 2.0*w - 2.0*(n-1)*p
        a0   = dout/2.0 - w/2.0
        b0   = hout/2.0 - w/2.0
        c0   = cond(
                   (equal(shape "square")  0.0)
                   (equal(shape "rectoct") min(mohanChamferK 0.5858)*a0)
                   (t                      0.5858*a0)
               )

        len  = 0.0
        asum = 0.0
        for(i 0 n-1
            a  = a0 - i*p
            b  = b0 - i*p
            cc = c0 - i*0.5858*p
            c  = max(0.0 cc)
            when(and(a > 0.0 b > 0.0)
                len  = len + 4.0*(a + b) - 2.3431*c
                asum = asum + min(1.0 c/(0.5858*sqrt(a*b)))
            )
        )
        al = asum/n

        if(or(win <= 0.0 hin <= 0.0) then
            davg = 0.0
            rho  = 0.0-1.0
        else
            dEqO = sqrt(dout*hout)
            dEqI = sqrt(win*hin)
            davg = (dEqO + dEqI)/2.0
            rho  = (dEqO - dEqI)/(dEqO + dEqI)
        )
        list("din" win "davg" davg "rho" rho "len" len "alpha" al)
    )
)

procedure( mohanCurrentSheetL(n davg rho shape @optional (alpha 1.0))
    let((cc mu0)
        if(or(davg <= 0.0 rho <= 0.0 rho >= 1.0) then
            0.0
        else
            cc  = mohanCoeffs(shape alpha)
            mu0 = 4.0*3.141592653589793*1.0e-7
            mu0*n*n*davg/2.0*nth(0 cc)*(log(nth(1 cc)/rho) + nth(2 cc)*rho + nth(3 cc)*rho*rho)
        )
    )
)

; lenM (metres) = conductor length, nil = estimate from davg
procedure( mohanSeriesResistance(n w davg freq shape thUm rhoUohmM @optional (lenM nil))
    let((rhoM th len Rdc fskin)
        rhoM = rhoUohmM*1.0e-6
        th   = thUm*1.0e-6
        if(or(w <= 0.0 th <= 0.0 davg <= 0.0 freq <= 0.0) then
            0.0
        else
            len = if(lenM then lenM else mohanPerimFactor(shape)*n*davg)
            Rdc = rhoM*len/(w*th)
            fskin = rhoM/(3.141592653589793*(4.0*3.141592653589793*1.0e-7)*th*th)
            Rdc*sqrt(1.0 + freq/fskin)
        )
    )
)
procedure( mohanEstimateSRF(L dout)
    let((d cpar)
        if(or(L <= 0.0 dout <= 0.0) then
            0.0
        else
            d = dout*1.0e6
            cpar = 0.00576e-15*d*d
            1.0/(2.0*3.141592653589793*sqrt(L*cpar))
        )
    )
)
procedure( mohanEstimateQ(L Rs freq)
    if(or(L <= 0.0 Rs <= 0.0 freq <= 0.0) then
        0.0
    else
        2.0*3.141592653589793*freq*L/Rs
    )
)


;============================================================
; SYMMETRIC SPIRAL GEOMETRY  (INTEGER UNITS OF 0.01 um)
;
; Ring i has centre-line half width  a_i = a0 - i*p   (p = W + S)
;                    half height     b_i = b0 - i*p
;                    corner cut      c_i = max(0, c0 - i*(p - tstep))
;   tstep = ceil(0.41421*p) + 2  -> diagonal spacing >= S
;           (+2 pays for the outward rounding of the diagonal edges)
;   octagon : a0 = b0,  c0 = a0 - round(0.41421*a0)
;   square  : a0 = b0,  c0 = 0
;   rectoct : b0 = a0 + (height - width)/2,  c0 = round(K*a0)
; Each ring is split into a LEFT "C" and a RIGHT "C"; even rings run
; top -> bottom, odd rings bottom -> top. Top / bottom of the ring are
; at y = +-b_i, the flat half length is a_i - c_i, the vertical flat
; half length is b_i - c_i.
; The 45 deg corner cut goes from (-(a-c), b) to (-a, b-c): dx = dy = c
; EXACTLY.  Crossover diagonals go from (+-hp, .) to (-+hp, .) with
; dx = dy = p, exactly 45 deg because p is even.
; Corners in the whole structure: 90 deg and 135 deg only.
;============================================================
procedure( mohanCrossGapU(wU sU)
    mohanCeil(0.7071*wU + 1.5*sU)
)

procedure( mohanTstepU(p)
    mohanCeil(0.41421356*p) + 2
)

; outer height in units
procedure( mohanHeightU(shape dU)
    mohanEvenU(mohanAspectOf(shape)*mohanUm(dU))
)

; corner cut of the OUTER ring in units (a0 = outer half width)
procedure( mohanC0U(shape a0)
    cond(
        (equal(shape "square")  0)
        (equal(shape "rectoct") round(min(mohanChamferK 0.5858)*a0))
        (t                      a0 - round(0.41421356*a0))
    )
)

; corner cut of ring i
procedure( mohanCornerU(i p tstep c0)
    max(0 c0 - i*(p - tstep))
)

; does the innermost ring have room for the crossover + via pad ?
procedure( mohanSymFitsU(shape n wU sU dU)
    let((p hU a0 b0 gc tstep c0 al bl cl tl need i c okc)
        p  = wU + sU
        hU = mohanHeightU(shape dU)
        a0 = quotient(dU 2) - quotient(wU 2)
        b0 = quotient(hU 2) - quotient(wU 2)
        gc = mohanCrossGapU(wU sU)
        tstep = mohanTstepU(p)
        c0 = mohanC0U(shape a0)
        al = a0 - (n-1)*p
        bl = b0 - (n-1)*p
        cl = mohanCornerU(n-1 p tstep c0)
        tl = al - cl
        need = gc + fix(1.25*wU)

        ; corner cuts that are too short for the track width make the
        ; 135 deg outline loop on itself; a cut that is dropped to zero
        ; (90 deg corner) must not crowd the diagonal of the ring outside
        okc = t
        for(i 0 n-1
            c = mohanCornerU(i p tstep c0)
            when(and(c > 0 c < 0.3*wU)
                okc = nil
            )
            when(and(c > 0 i < n-1
                     mohanCornerU(i+1 p tstep c0) == 0
                     c > 0.2929*wU + 0.5858*sU - 2)
                okc = nil
            )
        )

        and(al > 0 bl > 0 tl >= need okc)
    )
)

; left half of one ring : from x = -xTop (top) to x = -xBot (bottom)
procedure( mohanSymHalfPts(a b c xTop xBot)
    let((ac bc)
        ac = a - c
        bc = b - c
        list(
            list(mohanNeg(xTop) b)
            list(mohanNeg(ac)   b)
            list(mohanNeg(a)    bc)
            list(mohanNeg(a)    mohanNeg(bc))
            list(mohanNeg(ac)   mohanNeg(b))
            list(mohanNeg(xBot) mohanNeg(b))
        )
    )
)

; points of the left ("L") or right ("R") half of ring i
procedure( mohanSymRingPts(i side a0 b0 p c0 tstep gc gp stub)
    let((a b c xTop tl pts sx)
        a    = a0 - i*p
        b    = b0 - i*p
        c    = mohanCornerU(i p tstep c0)
        xTop = if(i == 0 then gp else gc)
        sx   = if(equal(side "L") then -1 else 1)

        tl = mohanSymHalfPts(a b c xTop gc)
        when(oddp(i) tl = reverse(tl))

        if(equal(side "L") then
            pts = tl
        else
            pts = mapcar(lambda((q) list(mohanNeg(car(q)) cadr(q))) tl)
        )

        ; outer ring starts with the port stub
        when(i == 0
            pts = cons(list(sx*gp b+stub) pts)
        )
        pts
    )
)


;============================================================
; DRAW  (w s dout in METRES, like the original script)
; dout = outer WIDTH.  topName / underName : layer names, nil = settings
;============================================================
procedure( mohanDrawSymSpiral(cv n w s dout topName underName @optional (shape "octagon"))
    let((wU sU dU hU p hp a0 b0 gc gp stub xv xm2 gcx tstep c0
         topL underL cutL cutName cutRec cutU spU encU
         strand i side sg bi bj yE yS pts m2 cpts sgl yEnd plan
         minW minS msg portA portB)

        unless(cv cv = mohanGetCV())
        unless(cv error("No editable layout cellview found. Open the layout window in edit mode."))

        unless(topName   topName   = mohanSpiralLayer)
        unless(underName underName = mohanUnderLayer)

        unless(member(shape list("octagon" "square" "rectoct"))
            error("Shape must be \"octagon\", \"square\" or \"rectoct\". Hexagon (120 deg) and circle need angles other than 90/135 deg.")
        )
        when(n < 1 error("N must be >= 1"))

        ;---- integer units, even numbers ----
        wU = mohanEvenU(w*1.0e6)
        sU = mohanEvenU(s*1.0e6)
        dU = mohanEvenU(dout*1.0e6)
        hU = mohanHeightU(shape dU)

        ;---- design rules of the spiral layer ----
        minW = mohanLayerMinW(topName)
        minS = mohanLayerMinS(topName)
        when(and(minW wU < round(minW*100.0))
            msg = sprintf(nil "W = %g um is below the %s minimum width of %g um" mohanUm(wU) topName minW)
            error(msg))
        when(and(minS sU < round(minS*100.0))
            msg = sprintf(nil "S = %g um is below the %s minimum spacing of %g um" mohanUm(sU) topName minS)
            error(msg))
        when(and(mohanMaxTrackWUm wU > round(mohanMaxTrackWUm*100.0))
            msg = sprintf(nil "W = %g um exceeds mohanMaxTrackWUm = %g um for %s. Split into parallel tracks." mohanUm(wU) mohanMaxTrackWUm topName)
            error(msg))

        unless(mohanSymFitsU(shape n wU sU dU)
            error("Dout is too small for this shape / N / W / S (no room for the crossover in the innermost ring).")
        )

        ;---- layers ----
        topL   = mohanNeedLPP(cv topName   mohanMetalPurposes)
        underL = mohanNeedLPP(cv underName mohanMetalPurposes)
        plan   = mohanStackPlan(cv underName topName)
        cutName = mohanCutName(topName)
        cutL   = nth(1 plan)

        ;---- constants ----
        p     = wU + sU
        hp    = quotient(p 2)
        a0    = quotient(dU 2) - quotient(wU 2)
        b0    = quotient(hU 2) - quotient(wU 2)
        gc    = mohanCrossGapU(wU sU)
        gp    = p
        stub  = round(mohanPortStubLen*100.0)
        xv    = gc + quotient(wU 2)       ; via pad centre
        xm2   = gc + wU                   ; end of the underpass stub
        gcx   = gc + quotient(wU 2)       ; overlap of the centre connection
        tstep = mohanTstepU(p)
        c0    = mohanC0U(shape a0)

        mohanShapeCount = 0
        mohanCutCount   = 0
        mohanPadCount   = 0

        ;---- the two strands ----
        foreach(strand list("A" "B")
            pts = nil
            for(i 0 n-1
                if(equal(strand "A") then
                    side = if(oddp(i) "R" "L")
                else
                    side = if(oddp(i) "L" "R")
                )

                pts = append(pts mohanSymRingPts(i side a0 b0 p c0 tstep gc gp stub))

                ; remember the port stub (start point + next point) of each strand
                when(i == 0
                    if(equal(strand "A") then
                        portA = list(car(pts) cadr(pts))
                    else
                        portB = list(car(pts) cadr(pts))
                    )
                )

                when(i < n-1
                    sg = if(evenp(i) then -1 else 1)
                    bi = b0 - i*p
                    bj = b0 - (i+1)*p
                    yE = sg*bi
                    yS = sg*bj

                    if(equal(side "L") then
                        ; ---- this strand goes UNDER ----
                        mohanPath(cv topL pts wU)

                        m2 = list(
                            list(mohanNeg(xm2) yE)
                            list(mohanNeg(hp)  yE)
                            list(hp            yS)
                            list(xm2           yS)
                        )
                        mohanPath(cv underL m2 wU)

                        mohanCutStack(cv plan mohanNeg(xv) yE wU)
                        mohanCutStack(cv plan xv           yS wU)

                        pts = nil
                    else
                        ; ---- this strand goes OVER (45 deg diagonal) ----
                        pts = append(pts
                            list(
                                list(hp            yE)
                                list(mohanNeg(hp)  yS)
                            )
                        )
                    )
                )
            )
            mohanPath(cv topL pts wU)
        )

        ;---- centre connection joining strand A and B ----
        sgl  = if(evenp(n-1) then -1 else 1)
        yEnd = sgl*(b0 - (n-1)*p)
        cpts = list(list(mohanNeg(gcx) yEnd) list(gcx yEnd))
        mohanPath(cv topL cpts wU)

        ;---- ports ----
        ; label ON the end edge of each stub (EMX needs the label at an edge)
        if(car(car(portA)) <= car(car(portB)) then
            mohanPortLeft  = portA
            mohanPortRight = portB
        else
            mohanPortLeft  = portB
            mohanPortRight = portA
        )
        mohanLastTopL = topL
        mohanLastWU   = wU
        mohanPlacePorts(cv topL mohanPortLeft mohanPortRight wU)

        ;---- centre tap ----
        when(mohanMakeTap
            mohanDrawCentreTap(cv n wU b0 p topName underName)
        )

        mohanFitView(cv mohanUm(max(dU hU))/2.0*1.15 + mohanPortStubLen)

        printf("============================================\n")
        printf("SYMMETRIC INDUCTOR  shape=%s  N=%d\n" shape n)
        printf("W = %g um   S = %g um   Dout(width) = %g um   height = %g um\n"
            mohanUm(wU) mohanUm(sU) mohanUm(dU) mohanUm(hU))
        when(equal(shape "rectoct")
            printf("corner cut (outer ring) = %g um  (K = %g, aspect = %g)\n"
                mohanUm(c0) min(mohanChamferK 0.5858) mohanAspect))
        printf("Spiral = %L   underpass = %L   cuts = %L\n" topL underL cutL)
        printf("Polygons created: %d    cuts created: %d    stack pads: %d\n" mohanShapeCount mohanCutCount mohanPadCount)
        printf("Via stack: %s -> %s  (%d intermediate via level(s) + final %s)\n"
            underName nth(5 plan) length(car(plan)) cutName)
        printf("Corners 90/135 deg only, vertices on 0.01 um grid, 45 deg exact\n")
        printf("%s = top left,  %s = top right\n" mohanLabelP1 mohanLabelP2)
        when(mohanShapeCount == 0
            printf("!!! NOTHING WAS DRAWN - run mohanDiag() and check the messages above.\n"))
        printf("============================================\n")
        t
    )
)


;============================================================
; DESIGN SEARCH (Q-aware)
;============================================================
procedure( mohanDesignInductor(targetL freq @optional (shape "octagon") (tol 0.02) (minSrfRatio 2.5) (topName nil))
    let((cands cand best c metal mTh mRho minS minW asp
         n wi di nW nD wu su du w s dout wU sU dU
         g din davg rho len alpha L Rs Q fres Qeff k kmax)

        unless(topName topName = mohanSpiralLayer)
        cands = nil
        when(or(targetL <= 0.0 freq <= 0.0)
            error("Target inductance and frequency must be greater than zero."))

        metal = mohanEffMetal(topName)
        mTh   = car(metal)
        mRho  = cadr(metal)
        minW  = mohanLayerMinW(topName)
        minS  = mohanLayerMinS(topName)
        asp   = mohanAspectOf(shape)

        nW = fix((mohanWmaxUm - mohanWminUm)/mohanWstepUm + 0.5)
        nD = fix((mohanDoutMaxUm - mohanDoutMinUm)/mohanDoutStepUm + 0.5)

        for(n mohanNmin mohanNmax
          for(wi 0 nW
            wu = mohanWminUm + wi*mohanWstepUm
            when(and(or(null(minW) wu >= minW) or(null(mohanMaxTrackWUm) wu <= mohanMaxTrackWUm))
              foreach(su mohanSpacingListUm
                when(or(null(minS) su >= minS)
                  for(di 0 nD
                    du = mohanDoutMinUm + di*mohanDoutStepUm
                    w = wu*1.0e-6
                    s = su*1.0e-6
                    dout = du*1.0e-6
                    wU = mohanEvenU(wu)
                    sU = mohanEvenU(su)
                    dU = mohanEvenU(du)

                    g     = mohanGeometry(n w s dout shape)
                    din   = mohanGetValue(g "din")
                    davg  = mohanGetValue(g "davg")
                    rho   = mohanGetValue(g "rho")
                    len   = mohanGetValue(g "len")
                    alpha = mohanGetValue(g "alpha")

                    when(and(din > 10.0e-6 rho > 0.0 rho < 1.0
                             rho <= mohanMaxFillRatio
                             mohanSymFitsU(shape n wU sU dU))
                        L = mohanCurrentSheetL(n davg rho shape alpha)
                        when(and(L > 0.0 abs(L-targetL)/targetL <= tol)
                            fres = mohanEstimateSRF(L dout*sqrt(asp))
                            when(fres >= minSrfRatio*freq
                                Rs   = mohanSeriesResistance(n w davg freq shape mTh mRho len)
                                Q    = mohanEstimateQ(L Rs freq)
                                Qeff = Q*(1.0 - (freq/fres)*(freq/fres))
                                cand = list("n" n "w" w "s" s "dout" dout "din" din
                                            "davg" davg "rho" rho "L" L "Rs" Rs
                                            "Q" Q "Qeff" Qeff "fres" fres)
                                cands = cons(list(Qeff cand) cands)
                            )
                        )
                    )
                  )
                )
              )
            )
          )
        )

        best = nil
        if(cands then
            cands = sort(cands lambda((a b) car(a) > car(b)))
            best  = cadr(car(cands))
            printf("\n====================================================\n")
            printf("MOHAN DESIGN (best Q)   shape=%s  spiral=%s\n" shape topName)
            printf("Target L = %g nH (+/- %g %%)   f = %g GHz\n" targetL*1.0e9 tol*100.0 freq*1.0e-9)
            printf("N=%d  W=%g  S=%g  Dout(width)=%g um  height=%g um\n"
                mohanGetValue(best "n") mohanGetValue(best "w")*1.0e6
                mohanGetValue(best "s")*1.0e6 mohanGetValue(best "dout")*1.0e6
                mohanGetValue(best "dout")*1.0e6*asp)
            printf("L = %g nH   Rs = %g Ohm   Q = %g (metal loss only)   SRF = %g GHz\n"
                mohanGetValue(best "L")*1.0e9 mohanGetValue(best "Rs")
                mohanGetValue(best "Q") mohanGetValue(best "fres")*1.0e-9)
            printf("Top candidates (simulate these in EMX):\n")
            kmax = min(4 length(cands)-1)
            for(k 0 kmax
                c = cadr(nth(k cands))
                printf("  %d) N=%d W=%g S=%g Dout=%g um  L=%g nH  Q=%g  Qeff=%g\n"
                    k+1 mohanGetValue(c "n") mohanGetValue(c "w")*1.0e6
                    mohanGetValue(c "s")*1.0e6 mohanGetValue(c "dout")*1.0e6
                    mohanGetValue(c "L")*1.0e9 mohanGetValue(c "Q") mohanGetValue(c "Qeff"))
            )
            printf("====================================================\n")
        else
            printf("No design within +/- %g %% of the target. Increase tol, lower minSrfRatio or raise mohanMaxFillRatio.\n" tol*100.0)
        )
        best
    )
)


;============================================================
; CONVENIENCE WRAPPERS
;   mohanDrawSym(N W_um S_um Dout_um [shape] [spiral] [under] [freq])
;   Dout_um = outer WIDTH
;============================================================
procedure( mohanDrawSym(n wu su du @optional (shape "octagon") (topName nil) (underName nil) (freq 2.4e9))
    let((cv w s dout g davg rho L Rs Q metal len alpha asp)
        cv = mohanGetCV()
        unless(cv error("No editable layout cellview found."))
        unless(topName   topName   = mohanSpiralLayer)
        unless(underName underName = mohanUnderLayer)
        w    = wu*1.0e-6
        s    = su*1.0e-6
        dout = du*1.0e-6

        mohanDrawSymSpiral(cv n w s dout topName underName shape)

        metal = mohanEffMetal(topName)
        asp   = mohanAspectOf(shape)
        g     = mohanGeometry(n w s dout shape)
        davg  = mohanGetValue(g "davg")
        rho   = mohanGetValue(g "rho")
        len   = mohanGetValue(g "len")
        alpha = mohanGetValue(g "alpha")
        L     = mohanCurrentSheetL(n davg rho shape alpha)
        Rs    = mohanSeriesResistance(n w davg freq shape car(metal) cadr(metal) len)
        Q     = mohanEstimateQ(L Rs freq)
        printf("Mohan estimate: L = %g nH  Din(width) = %g um  rho = %g\n"
            L*1.0e9 mohanGetValue(g "din")*1.0e6 rho)
        printf("                Rs = %g Ohm  Q = %g at %g GHz (metal loss only)\n"
            Rs Q freq*1.0e-9)
        t
    )
)

procedure( mohanRunDesignAndDraw(cv targetL freq shape topName underName @optional (tol 0.02) (minSrfRatio 2.5))
    let((design)
        unless(shape shape = "octagon")
        unless(cv cv = mohanGetCV())
        unless(cv error("No editable layout cellview found."))
        unless(topName   topName   = mohanSpiralLayer)
        unless(underName underName = mohanUnderLayer)

        design = mohanDesignInductor(targetL freq shape tol minSrfRatio topName)
        unless(design error("No valid inductor geometry found."))

        mohanDrawSymSpiral(cv mohanGetValue(design "n") mohanGetValue(design "w")
                           mohanGetValue(design "s") mohanGetValue(design "dout")
                           topName underName shape)
        design
    )
)


;============================================================
; UMC 65 nm PRESET   mohanUmcSetup(spiralNum underNum)
;   mohanUmcSetup(8 7)  : spiral ME8, underpass ME7   (default, best Q)
;   mohanUmcSetup(8 6)  : spiral ME8, underpass ME6
;   mohanUmcSetup(7 5)  : spiral ME7, underpass ME5  (etc.)
; Metal thickness / rho for the Q estimate come from mohanLayerDB.
;============================================================
procedure( mohanUmcSetup(spiralNum underNum)
    let((sp un srec)
        if(and(integerp(spiralNum) integerp(underNum)
               spiralNum >= 2 spiralNum <= mohanProcMaxMetal underNum >= 1 underNum < spiralNum) then
            sp = sprintf(nil "ME%d" spiralNum)
            un = sprintf(nil "ME%d" underNum)
            mohanSpiralLayer = sp
            mohanUnderLayer  = un
            srec = mohanLayerRec(sp)
            when(srec
                mohanMetalThicknessUm = nth(1 srec)
                mohanMetalRhoUohmM    = nth(2 srec)
            )
            mohanWminUm = 4.0
            mohanWmaxUm = 30.0
            mohanSpacingListUm = list(1.0 2.0 3.0 4.0)
            printf("UMC65 setup: spiral = %s, underpass = %s, final cut = %s\n"
                sp un mohanCutName(sp))
            t
        else
            printf("Usage: mohanUmcSetup(spiralNum underNum)  e.g. mohanUmcSetup(8 7)  (1 <= under < spiral <= mohanProcMaxMetal)\n")
            nil
        )
    )
)


;============================================================
; DIAGNOSTICS
;============================================================
procedure( mohanDiag()
    let((cv tf k)
        cv = mohanGetCV()
        if(null(cv) then
            printf("No editable layout cellview found. Open the layout window in EDIT mode.\n")
        else
            printf("Cellview : %s / %s / %s   mode=%s\n" cv~>libName cv~>cellName cv~>viewName cv~>mode)
            printf("Spiral    %s -> %L\n" mohanSpiralLayer mohanProbeLPP(cv mohanSpiralLayer mohanMetalPurposes))
            printf("Underpass %s -> %L\n" mohanUnderLayer mohanProbeLPP(cv mohanUnderLayer mohanMetalPurposes))
            for(k 1 mohanProcMaxMetal
                printf("  ME%d -> %L\n" k mohanProbeLPP(cv sprintf(nil "ME%d" k) mohanMetalPurposes))
            )
            for(k 1 mohanProcMaxMetal-1
                printf("  VI%d -> %L\n" k mohanProbeLPP(cv sprintf(nil "VI%d" k) mohanCutPurposes))
            )
            printf("Label purposes that work on the spiral layer:\n")
            foreach(pur mohanLabelPurposes
                printf("  %s -> %L\n" pur mohanProbeLPP(cv mohanSpiralLayer list(pur)))
            )
            printf("(nil = cannot be drawn: wrong name or purpose for this tech)\n")
            tf = car(errset(techGetTechFile(cv) nil))
            printf("ME / VI layers in the tech file:\n")
            when(tf
                foreach(l tf~>layers
                    when(or(rexMatchp("^ME" upperCase(l~>name))
                            rexMatchp("^VI" upperCase(l~>name)))
                        printf("   %s\n" l~>name)
                    )
                )
            )
        )
        t
    )
)

printf("\nMOHAN SYMMETRIC INDUCTOR v9 (UMC 65nm, shapes: octagon | square | rectoct) LOADED\n")
printf("  1) open layout in edit mode\n")
printf("  2) mohanUmcSetup(8 7)           ; spiral ME8, underpass ME7\n")
printf("  3) mohanDiag()                  ; every layer must show a (layer purpose) pair, not nil\n")
printf("  4) mohanRunDesignAndDraw(mohanGetCV() 4.56e-9 2.4e9 \"rectoct\" nil nil 0.03 2.0)\n")
printf("     or  mohanDrawSym(5 12.0 0.5 190.0 \"rectoct\")\n")
printf("  Dout = outer WIDTH; W, S, Dout are rounded to multiples of 0.02 um.\n")
printf("  !! mohanLayerDB / mohanViaDB hold PLACEHOLDER rule values - verify with the UMC DRM.\n")
printf("  If EMX says a label is not close to an edge: mohanFixLabels()\n")
printf("  Real pins: mohanMakePins = %L (nil = labels only), purposes %L\n" mohanMakePins mohanPinPurposes)

;============================================================
; NOTES
;   - Wide W on a thin underpass metal (e.g. ME9) and the W x W stack
;     pads on intermediate metals may hit wide-metal slotting / density
;     rules of the DRM; check with DRC and reduce the underpass width
;     or add slots if needed.
;   - Add a dummy-fill / metal-density exclusion (or keep the inductor
;     away from fill) as your design flow requires.
;   - A metal-only cell may trigger substrate-tie / latch-up checks that
;     disappear when the inductor sits in the full chip.
;============================================================
