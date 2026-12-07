# Gerador HIERARQUICO ULTRA-COMPACTO (v3.3 final):
# - Mantem subcelulas (nand3_dly_1v8, inv_dly_1v8, moscap_1v8, st_buf_1v8_core, buf_inv1_1v8, buf_inv2_1v8) visiveis em Cells no KLayout!
# - st_buf_1v8 unitario: 4.90 x 3.00 um = 14.70 um2 (0 DRC)
# - Macro ro_custom_macro: 13.50 x 17.60 um = 237.60 um2 (0 DRC, LVS 63/63)

# Configura grade interna de 0.005 um, desbloqueia todas as camadas e ativa DRC em tempo real
snap internal
tech unlock *
drc on

# ------------------------------------------------------------------------------
# Primitivas geometricas, contatos, vias e instanciacao hierarquica
# ------------------------------------------------------------------------------
# Define caixa de selecao/pintura em micrometros
proc box_um {x1 y1 x2 y2} {
    box values ${x1}um ${y1}um ${x2}um ${y2}um
}

# Converte coordenada relativa dy para coordenada absoluta considerando espelhamento (dir=+1 normal, -1 invertido)
proc ry {y0 dir dy} {
    expr {$y0 + $dir * $dy}
}

# Pinta retangulo arbitrario normalizando ordenacao de cantos
proc paint_rect {layer x1 y1 x2 y2} {
    if {$x1 > $x2} {set t $x1; set x1 $x2; set x2 $t}
    if {$y1 > $y2} {set t $y1; set y1 $y2; set y2 $t}
    box_um $x1 $y1 $x2 $y2
    paint $layer
}

# Desenha contato mcon (li <-> met1) e vias inter-metal (via1..via3) usando macros nativas da PDK
proc put_mcon {x y {dir vert}} {
    box_um [expr {$x - 0.085}] [expr {$y - 0.085}] [expr {$x + 0.085}] [expr {$y + 0.085}]
    sky130::mcon_draw $dir
}

proc put_via1 {x y} {
    box_um [expr {$x - 0.13}] [expr {$y - 0.13}] [expr {$x + 0.13}] [expr {$y + 0.13}]
    sky130::via1_draw
}

proc put_via2 {x y} {
    box_um [expr {$x - 0.14}] [expr {$y - 0.14}] [expr {$x + 0.14}] [expr {$y + 0.14}]
    sky130::via2_draw
}

proc put_via3 {x y} {
    box_um [expr {$x - 0.16}] [expr {$y - 0.16}] [expr {$x + 0.16}] [expr {$y + 0.16}]
    sky130::via3_draw
}

# Desenha coluna de contatos de difusao (pdc ou ndc) com faixa vertical de local interconnect (li)
proc put_diff_cont {x y1 y2 ctype} {
    if {$y1 > $y2} {set t $y1; set y1 $y2; set y2 $t}
    paint_rect $ctype [expr {$x - 0.085}] $y1 [expr {$x + 0.085}] $y2
    paint_rect li     [expr {$x - 0.085}] [expr {$y1 - 0.08}] [expr {$x + 0.085}] [expr {$y2 + 0.08}]
}

# Desenha contato de polysilicon (poly + pc + li) respeitando encapsulamento minimo sky130
proc put_poly_cont {x y} {
    paint_rect poly [expr {$x - 0.165}] [expr {$y - 0.165}] [expr {$x + 0.165}] [expr {$y + 0.165}]
    paint_rect pc   [expr {$x - 0.085}] [expr {$y - 0.085}] [expr {$x + 0.085}] [expr {$y + 0.085}]
    paint_rect li   [expr {$x - 0.085}] [expr {$y - 0.165}] [expr {$x + 0.085}] [expr {$y + 0.165}]
}

proc pad_m1 {x y} {
    paint_rect m1 [expr {$x - 0.15}] [expr {$y - 0.15}] [expr {$x + 0.15}] [expr {$y + 0.15}]
}

proc wire_m1_h {x1 x2 y {hw 0.09}} {
    if {$x1 > $x2} {set t $x1; set x1 $x2; set x2 $t}
    paint_rect m1 [expr {$x1 - $hw}] [expr {$y - $hw}] [expr {$x2 + $hw}] [expr {$y + $hw}]
}

proc wire_m1_v {x y1 y2 {hw 0.09}} {
    if {$y1 > $y2} {set t $y1; set y1 $y2; set y2 $t}
    paint_rect m1 [expr {$x - $hw}] [expr {$y1 - $hw}] [expr {$x + $hw}] [expr {$y2 + $hw}]
}

proc wire_m2_h {x1 x2 y {hw 0.09}} {
    if {$x1 > $x2} {set t $x1; set x1 $x2; set x2 $t}
    paint_rect m2 [expr {$x1 - $hw}] [expr {$y - $hw}] [expr {$x2 + $hw}] [expr {$y + $hw}]
}

proc wire_m2_v {x y1 y2 {hw 0.09}} {
    if {$y1 > $y2} {set t $y1; set y1 $y2; set y2 $t}
    paint_rect m2 [expr {$x - $hw}] [expr {$y1 - $hw}] [expr {$x + $hw}] [expr {$y2 + $hw}]
}

proc wire_m3_v {x y1 y2 {hw 0.15}} {
    if {$y1 > $y2} {set t $y1; set y1 $y2; set y2 $t}
    paint_rect m3 [expr {$x - $hw}] [expr {$y1 - $hw}] [expr {$x + $hw}] [expr {$y2 + $hw}]
}

# Desenha fita continua de tap de substrato/poco (psd/nsd + li com altura +-0.17 um + mcon selecionados)
proc draw_tap_strip {x1 x2 y ctype dtype {mcon_xs {}}} {
    paint_rect $dtype $x1 [expr {$y - 0.16}]  $x2 [expr {$y + 0.16}]
    paint_rect li     [expr {$x1 + 0.02}] [expr {$y - 0.17}] [expr {$x2 - 0.02}] [expr {$y + 0.17}]
    for {set xc [expr {$x1 + 0.25}]} {$xc <= [expr {$x2 - 0.25}]} {set xc [expr {$xc + 0.50}]} {
        paint_rect $ctype [expr {$xc - 0.085}] [expr {$y - 0.085}] [expr {$xc + 0.085}] [expr {$y + 0.085}]
    }
    foreach xm $mcon_xs {
        put_mcon $xm $y horz
    }
}

# Adiciona trilhos m1 simetricos (0..W, y=-0.24..0.24 e H-0.24..H+0.24) para bbox exato em getcell/upsidedown
proc add_sym_m1_rails {W H} {
    paint_rect m1 0.00 -0.24 $W 0.24
    paint_rect m1 0.00 [expr {$H - 0.24}] $W [expr {$H + 0.24}]
}

# Instancia subcelula de bbox (min_x,-0.24)..(max_x, max_y) em (bx, y_row_gnd) com dir=+1 (N) ou -1 (flip V)
proc place_subcell {name bx y0 dir min_x max_y} {
    set x_pos [expr {$bx + $min_x}]
    if {$dir == 1} {
        set y_bot [expr {$y0 - 0.24}]
        box_um $x_pos $y_bot $x_pos $y_bot
        getcell $name
    } else {
        set y_bot [expr {$y0 - $max_y}]
        box_um $x_pos $y_bot $x_pos $y_bot
        getcell $name
        upsidedown
    }
    select clear
}

# ==============================================================================
# 1. CELULA UNITARIA st_buf_1v8 (4.90 x 3.00 um = 14.70 um2) e nucleos para macro
#    Topologia 1.8V L=0.15um: pilha MP1/MP2 + MN1/MN2 em nf=2, feedback MP3/MN3 (2:1)
#    e inversor de saida MP4 (nf=2) / MN4, no passo minimo diff.2 (0.27um) e gate (0.46um).
# ==============================================================================
proc build_st_buf_content {bx y0 {dir 1} {include_rails 0} {row_h 3.00}} {
    # row_h=3.00 nos estagios 1..4 ou 3.60 no estagio 0 (desloca PMOS para y superior)
    set yp_shift [expr {$row_h - 3.00}]
    set y_gnd [ry $y0 $dir 0.00]
    set y_pwr [ry $y0 $dir $row_h]

    # include_rails=1 pinta nwell + m1 (subcelula); include_rails=2 acrescenta taps (celula isolada)
    if {$include_rails >= 1} {
        paint_rect nwell [expr {$bx - 0.05}] [ry $y0 $dir [expr {1.49 + $yp_shift}]] [expr {$bx + 4.95}] [ry $y0 $dir [expr {$row_h + 0.36}]]
        paint_rect m1 $bx [expr {$y_gnd - 0.24}] [expr {$bx + 4.90}] [expr {$y_gnd + 0.24}]
        paint_rect m1 $bx [expr {$y_pwr - 0.24}] [expr {$bx + 4.90}] [expr {$y_pwr + 0.24}]
    }
    if {$include_rails >= 2} {
        draw_tap_strip [expr {$bx + 0.22}] [expr {$bx + 4.68}] $y_gnd psc psd {0.55 2.35 4.25}
        draw_tap_strip [expr {$bx + 0.22}] [expr {$bx + 4.68}] $y_pwr nsc nsd {0.55 2.35 4.25}
    }

    set p_bot [expr {1.69 + $yp_shift}]
    set p_top [expr {2.53 + $yp_shift}]
    # Coluna 1: MP1/MP2 (nf=2) + MN1/MN2 (nf=2)
    paint_rect pdiff [expr {$bx + 0.15}] [ry $y0 $dir $p_bot] [expr {$bx + 2.27}] [ry $y0 $dir $p_top]
    paint_rect ndiff [expr {$bx + 0.15}] [ry $y0 $dir 0.43]    [expr {$bx + 2.27}] [ry $y0 $dir 0.85]

    # Coluna 2: MP3 + MN3 (realimentacao)
    paint_rect pdiff [expr {$bx + 2.54}] [ry $y0 $dir $p_bot] [expr {$bx + 3.28}] [ry $y0 $dir $p_top]
    paint_rect ndiff [expr {$bx + 2.54}] [ry $y0 $dir 0.43]    [expr {$bx + 3.28}] [ry $y0 $dir 0.85]

    # Coluna 3: MP4 (nf=2) + MN4 (inversor de saida, passo minimo 0.46)
    set p4_bot [expr {1.90 + $yp_shift}]
    paint_rect pdiff [expr {$bx + 3.55}] [ry $y0 $dir $p4_bot] [expr {$bx + 4.75}] [ry $y0 $dir $p_top]
    paint_rect ndiff [expr {$bx + 3.55}] [ry $y0 $dir 0.43]    [expr {$bx + 4.29}] [ry $y0 $dir 1.06]

    set g0 [expr {$bx + 0.52}]
    set g1 [expr {$bx + 0.98}]
    set g2 [expr {$bx + 1.44}]
    set g3 [expr {$bx + 1.90}]
    set g4 [expr {$bx + 2.91}]
    set g5 [expr {$bx + 3.92}]
    set g6 [expr {$bx + 4.38}]

    set poly_top [expr {$p_top + 0.13}]
    foreach gx [list $g0 $g1 $g2 $g3 $g4 $g5] {
        paint_rect poly [expr {$gx - 0.075}] [ry $y0 $dir 0.30] [expr {$gx + 0.075}] [ry $y0 $dir $poly_top]
    }
    paint_rect poly [expr {$g6 - 0.075}] [ry $y0 $dir 1.265] [expr {$g6 + 0.075}] [ry $y0 $dir $poly_top]
    paint_rect poly [expr {$g0 - 0.075}] [ry $y0 $dir 1.265] [expr {$g3 + 0.075}] [ry $y0 $dir 1.415]
    paint_rect poly [expr {$g4 - 0.075}] [ry $y0 $dir 1.265] [expr {$g6 + 0.075}] [ry $y0 $dir 1.415]

    set pdc_b [expr {$p_bot + 0.07}]
    set pdc_t [expr {$p_top - 0.07}]
    set p4c_b [expr {$p4_bot + 0.07}]

    set y_pwr_li [ry $y0 $dir [expr {$row_h + 0.17}]]
    set y_gnd_li [ry $y0 $dir -0.17]
    foreach dx [list [expr {$bx + 0.29}] [expr {$bx + 2.13}]] {
        put_diff_cont $dx [ry $y0 $dir $pdc_b] [ry $y0 $dir $pdc_t] pdc
        paint_rect li [expr {$dx - 0.085}] [ry $y0 $dir [expr {$pdc_t - 0.05}]] [expr {$dx + 0.085}] $y_pwr_li
        put_diff_cont $dx [ry $y0 $dir 0.50] [ry $y0 $dir 0.78] ndc
        paint_rect li [expr {$dx - 0.085}] $y_gnd_li [expr {$dx + 0.085}] [ry $y0 $dir 0.59]
    }

    foreach dx [list [expr {$bx + 0.75}] [expr {$bx + 1.67}]] {
        put_diff_cont $dx [ry $y0 $dir $pdc_b] [ry $y0 $dir $pdc_t] pdc
        put_diff_cont $dx [ry $y0 $dir 0.50]   [ry $y0 $dir 0.78]   ndc
    }

    put_diff_cont [expr {$bx + 1.21}] [ry $y0 $dir $pdc_b] [ry $y0 $dir $pdc_t] pdc
    put_diff_cont [expr {$bx + 1.21}] [ry $y0 $dir 0.50]   [ry $y0 $dir 0.78]   ndc
    paint_rect li [expr {$bx + 1.125}] [ry $y0 $dir 0.42]  [expr {$bx + 1.295}] [ry $y0 $dir [expr {$pdc_t + 0.08}]]

    # Coluna 2 contatos: S (s0_mp / s0_mn) em 2.68; D (MP3->VGND / MN3->VPWR) em 3.14
    put_diff_cont [expr {$bx + 2.68}] [ry $y0 $dir $pdc_b] [ry $y0 $dir $pdc_t] pdc
    put_diff_cont [expr {$bx + 2.68}] [ry $y0 $dir 0.50]   [ry $y0 $dir 0.78]   ndc
    put_diff_cont [expr {$bx + 3.14}] [ry $y0 $dir $pdc_b] [ry $y0 $dir $pdc_t] pdc
    put_diff_cont [expr {$bx + 3.14}] [ry $y0 $dir 0.50]   [ry $y0 $dir 0.78]   ndc

    # Coluna 3 contatos: S1 (3.69) VPWR/VGND, D (4.15) saida X, S2 (4.61) VPWR
    put_diff_cont [expr {$bx + 3.69}] [ry $y0 $dir $p4c_b] [ry $y0 $dir $pdc_t] pdc
    paint_rect li [expr {$bx + 3.605}] [ry $y0 $dir [expr {$pdc_t - 0.05}]] [expr {$bx + 3.775}] $y_pwr_li
    put_diff_cont [expr {$bx + 3.69}] [ry $y0 $dir 0.50] [ry $y0 $dir 0.99] ndc
    paint_rect li [expr {$bx + 3.605}] $y_gnd_li [expr {$bx + 3.775}] [ry $y0 $dir 0.59]

    put_diff_cont [expr {$bx + 4.15}] [ry $y0 $dir $p4c_b] [ry $y0 $dir $pdc_t] pdc
    put_diff_cont [expr {$bx + 4.15}] [ry $y0 $dir 0.50]   [ry $y0 $dir 0.99]   ndc
    paint_rect li [expr {$bx + 4.065}] [ry $y0 $dir 0.42]  [expr {$bx + 4.235}] [ry $y0 $dir [expr {$pdc_t + 0.08}]]

    put_diff_cont [expr {$bx + 4.61}] [ry $y0 $dir $p4c_b] [ry $y0 $dir $pdc_t] pdc
    paint_rect li [expr {$bx + 4.525}] [ry $y0 $dir [expr {$pdc_t - 0.05}]] [expr {$bx + 4.695}] $y_pwr_li

    # Contatos de gate A (g0) e s0_yn (g4)
    put_poly_cont $g0 [ry $y0 $dir 1.34]
    put_mcon      $g0 [ry $y0 $dir 1.34] horz
    pad_m1        $g0 [ry $y0 $dir 1.34]
    put_via1      $g0 [ry $y0 $dir 1.34]

    put_poly_cont $g4 [ry $y0 $dir 1.34]
    put_mcon      $g4 [ry $y0 $dir 1.34] horz

    # Roteamento s0_yn: (1.21, 1.94) -> (1.21, 1.34) -> (g4, 1.34)
    put_mcon  [expr {$bx + 1.21}] [ry $y0 $dir 1.94] vert
    wire_m1_v [expr {$bx + 1.21}] [ry $y0 $dir 1.34] [ry $y0 $dir 1.94]
    wire_m1_h [expr {$bx + 1.21}] $g4 [ry $y0 $dir 1.34]

    # Nos internos s0_mp (y=2.38) e s0_mn (y=0.54) terminando em 2.68
    set ys_mp [expr {2.38 + $yp_shift}]
    foreach xm [list [expr {$bx + 0.75}] [expr {$bx + 1.67}] [expr {$bx + 2.68}]] {
        put_mcon $xm [ry $y0 $dir $ys_mp] vert
        put_mcon $xm [ry $y0 $dir 0.54]   vert
    }
    wire_m1_h [expr {$bx + 0.75}] [expr {$bx + 2.68}] [ry $y0 $dir $ys_mp]
    wire_m1_h [expr {$bx + 0.75}] [expr {$bx + 2.68}] [ry $y0 $dir 0.54]

    # Saida X em 4.15
    put_mcon [expr {$bx + 4.15}] [ry $y0 $dir 1.04] horz
    pad_m1   [expr {$bx + 4.15}] [ry $y0 $dir 1.04]
    put_via1 [expr {$bx + 4.15}] [ry $y0 $dir 1.04]

    # MN3.D (3.14, 0.54) -> VPWR em m2
    put_mcon  [expr {$bx + 3.14}] [ry $y0 $dir 0.54] horz
    pad_m1    [expr {$bx + 3.14}] [ry $y0 $dir 0.54]
    put_via1  [expr {$bx + 3.14}] [ry $y0 $dir 0.54]
    put_mcon  [expr {$bx + 3.14}] $y_pwr horz
    put_via1  [expr {$bx + 3.14}] $y_pwr
    wire_m2_v [expr {$bx + 3.14}] [ry $y0 $dir 0.54] $y_pwr 0.13

    # MP3.D (3.14, 1.94) -> VGND em m1 pela direita (4.61)
    set y_mp3d [expr {1.94 + $yp_shift}]
    put_mcon  [expr {$bx + 3.14}] [ry $y0 $dir $y_mp3d] vert
    wire_m1_h [expr {$bx + 3.14}] [expr {$bx + 4.61}] [ry $y0 $dir $y_mp3d]
    wire_m1_v [expr {$bx + 4.61}] $y_gnd [ry $y0 $dir $y_mp3d]

    foreach gx [list $g0 $g1 $g2 $g3 $g4] {
        paint_rect pfet [expr {$gx - 0.075}] [ry $y0 $dir $p_bot] [expr {$gx + 0.075}] [ry $y0 $dir $p_top]
        paint_rect nfet [expr {$gx - 0.075}] [ry $y0 $dir 0.43]   [expr {$gx + 0.075}] [ry $y0 $dir 0.85]
    }
    paint_rect pfet [expr {$g5 - 0.075}] [ry $y0 $dir $p4_bot] [expr {$g5 + 0.075}] [ry $y0 $dir $p_top]
    paint_rect nfet [expr {$g5 - 0.075}] [ry $y0 $dir 0.43]    [expr {$g5 + 0.075}] [ry $y0 $dir 1.06]
    paint_rect pfet [expr {$g6 - 0.075}] [ry $y0 $dir $p4_bot] [expr {$g6 + 0.075}] [ry $y0 $dir $p_top]
}

# Celula unitaria standalone (nwell + taps + LEF/GDS)
load st_buf_1v8 -force
tech unlock *
build_st_buf_content 0.0 0.0 1 2 3.00
box_um 0.39 1.21 0.65 1.47
label A c m2
select area label ; port make ; port use signal ; port class input ; select clear
box_um 4.02 0.91 4.28 1.17
label X c m2
select area label ; port make ; port use signal ; port class output ; select clear
box_um 0.30 2.84 1.30 3.16
label VPWR c m1
select area label ; port make ; port use power ; port class inout ; select clear
box_um 0.30 -0.16 1.30 0.16
label VGND c m1
select area label ; port make ; port use ground ; port class inout ; select clear
box_um 0.00 0.00 4.90 3.00
property FIXED_BBOX [box values]
select clear
save st_buf_1v8.mag
drc check
drc catchup
box_um -1 -1 6 4
puts stdout "=== ST_BUF_1V8 UNIT CELL DRC ==="
drc count
drc why
gds write st_buf_1v8.gds
lef write st_buf_1v8.lef -hide

# Subcelulas Schmitt para instanciacao hierarquica (trilhos m1 simetricos, nwell no topo)
load st_buf_1v8_core -force
tech unlock *
build_st_buf_content 0.0 0.0 1 1 3.00
save st_buf_1v8_core.mag

load st_buf_1v8_row0 -force
tech unlock *
build_st_buf_content 0.0 0.0 1 1 3.60
save st_buf_1v8_row0.mag

# ==============================================================================
# 2. SUBCELULAS DO ANEL (nand3_dly_1v8, inv_dly_1v8, moscap_*, buf_inv1/2_1v8)
#    Cada subcelula inclui nwell proprio sobre os PMOS para passar GDS drc(full)
# ==============================================================================
# Porta NAND3 de entrada (L=0.50um): garante partida limpa (en & rst_n & n4)
load nand3_dly_1v8 -force
tech unlock *
add_sym_m1_rails 3.30 3.60
paint_rect nwell -0.15 2.11 3.43 3.45
paint_rect pdiff 0.05 2.31 3.25 3.15
paint_rect ndiff 0.05 0.43 3.25 1.69
foreach gx {0.65 1.65 2.65} {
    paint_rect poly [expr {$gx - 0.25}] 0.30 [expr {$gx + 0.25}] 3.28
    put_poly_cont $gx 1.98
    put_mcon $gx 1.98 horz
    pad_m1   $gx 1.98
    put_via1 $gx 1.98
}
put_diff_cont 0.20 2.38 3.08 pdc
put_diff_cont 0.20 0.51 1.60 ndc
paint_rect li 0.115 0.43 0.285 3.16
put_mcon 0.20 2.62 horz
pad_m1   0.20 2.62
put_via1 0.20 2.62

put_diff_cont 1.15 2.38 3.08 pdc
paint_rect li 1.065 3.00 1.235 3.70
put_mcon 1.15 3.60 horz

put_diff_cont 2.15 2.38 3.08 pdc
put_mcon  2.15 2.62 horz
wire_m1_h 0.20 2.15 2.62

put_diff_cont 3.10 2.38 3.08 pdc
paint_rect li 3.015 3.00 3.185 3.70
put_mcon 3.10 3.60 horz
put_diff_cont 3.10 0.51 1.60 ndc
paint_rect li 3.015 0.00 3.185 0.61

foreach gx {0.65 1.65 2.65} {
    paint_rect pfet [expr {$gx - 0.25}] 2.31 [expr {$gx + 0.25}] 3.15
    paint_rect nfet [expr {$gx - 0.25}] 0.43 [expr {$gx + 0.25}] 1.69
}
save nand3_dly_1v8.mag

# Inversor de atraso dos estagios 1..4 (PMOS 0.84/0.50, NMOS 0.42/0.50)
load inv_dly_1v8 -force
tech unlock *
add_sym_m1_rails 1.30 3.00
paint_rect nwell -0.15 1.49 1.44 3.36
paint_rect pdiff 0.05 1.69 1.25 2.53
paint_rect ndiff 0.05 0.43 1.25 0.85
paint_rect poly  0.40 0.30 0.90 2.66
put_poly_cont 0.65 1.34
put_mcon 0.65 1.34 horz
pad_m1   0.65 1.34
put_via1 0.65 1.34

put_diff_cont 0.20 1.76 2.46 pdc
paint_rect li 0.115 2.38 0.285 3.00
put_diff_cont 0.20 0.50 0.78 ndc
paint_rect li 0.115 0.00 0.285 0.59

put_diff_cont 1.10 1.76 2.46 pdc
put_diff_cont 1.10 0.50 0.78 ndc
paint_rect li 1.015 0.42 1.185 2.54
put_mcon 1.10 2.28 vert
pad_m1   1.10 2.28
put_via1 1.10 2.28

paint_rect pfet 0.40 1.69 0.90 2.53
paint_rect nfet 0.40 0.43 0.90 0.85
save inv_dly_1v8.mag

# Capacitor MOS NMOS (w=2.20, l=2.00) ligado a VGND que calibra o atraso RC por estagio
proc build_moscap_cell {cname H pc_y} {
    load $cname -force
    tech unlock *
    add_sym_m1_rails 3.20 $H
    paint_rect ndiff 0.10 0.43 2.70 2.63
    paint_rect poly  0.40 0.30 2.40 2.76
    put_diff_cont 0.25 0.51 2.55 ndc
    paint_rect li 0.165 0.00 0.335 0.62
    put_diff_cont 2.55 0.51 2.55 ndc
    paint_rect li 2.465 0.00 2.635 0.62

    set tab_y 2.79
    paint_rect poly 1.40 [expr {$tab_y - 0.075}] 3.075 [expr {$tab_y + 0.075}]
    paint_rect poly 2.925 $pc_y 3.075 [expr {$tab_y + 0.075}]
    put_poly_cont 3.00 $pc_y
    put_mcon      3.00 $pc_y horz
    pad_m1        3.00 $pc_y
    put_via1      3.00 $pc_y
    paint_rect nfet 0.40 0.43 2.40 2.63
    save ${cname}.mag
}
build_moscap_cell moscap_1v8      3.00 1.34
build_moscap_cell moscap_row0_1v8 3.60 1.98

# Primeiro estagio do buffer de saida do anel (inversor 1x em fileira 3): n4 -> yb
load buf_inv1_1v8 -force
tech unlock *
add_sym_m1_rails 1.15 3.00
paint_rect nwell -0.05 1.49 1.25 3.36
paint_rect pdiff 0.15 1.69 1.05 2.53
paint_rect ndiff 0.15 0.43 1.05 0.85
paint_rect poly  0.455 0.30 0.605 2.66
put_poly_cont 0.53 1.34
put_mcon 0.53 1.34 horz
pad_m1   0.53 1.34
put_via1 0.53 1.34

put_diff_cont 0.30 1.76 2.46 pdc
paint_rect li 0.215 2.38 0.385 3.00
put_diff_cont 0.30 0.50 0.78 ndc
paint_rect li 0.215 0.00 0.385 0.59

put_diff_cont 0.90 1.76 2.46 pdc
put_diff_cont 0.90 0.50 0.78 ndc
paint_rect li 0.815 0.42 0.985 2.54
put_mcon 0.90 2.28 horz
pad_m1   0.90 2.28
put_via1 0.90 2.28

paint_rect pfet 0.455 1.69 0.605 2.53
paint_rect nfet 0.455 0.43 0.605 0.85
save buf_inv1_1v8.mag

# Segundo estagio do buffer de saida (nf=2, 3.36/1.68 em fileira 2): yb -> ro_clk
load buf_inv2_1v8 -force
tech unlock *
add_sym_m1_rails 2.60 3.00
paint_rect nwell -0.05 1.49 2.67 3.36
paint_rect pdiff 0.15 1.69 2.49 2.53
paint_rect ndiff 0.15 0.43 2.49 0.85
foreach gx {0.53 1.20 1.66 2.12} {
    paint_rect poly [expr {$gx - 0.075}] 0.30 [expr {$gx + 0.075}] 2.66
}
paint_rect poly 0.455 1.265 2.195 1.415
put_poly_cont 0.53 1.34
put_mcon      0.53 1.34 horz
pad_m1        0.53 1.34
put_via1      0.53 1.34

foreach dx {0.30 1.43 2.35} {
    put_diff_cont $dx 1.76 2.46 pdc
    paint_rect li [expr {$dx - 0.085}] 2.38 [expr {$dx + 0.085}] 3.00
    put_diff_cont $dx 0.50 0.78 ndc
    paint_rect li [expr {$dx - 0.085}] 0.00 [expr {$dx + 0.085}] 0.59
}
foreach dx {0.97 1.89} {
    put_diff_cont $dx 1.76 2.46 pdc
    put_diff_cont $dx 0.50 0.78 ndc
    put_mcon $dx 0.64 vert
    put_mcon $dx 2.04 vert
    wire_m1_v $dx 0.64 2.04
}
wire_m1_h 0.97 1.89 2.04
pad_m1    1.89 2.04
put_via1  1.89 2.04
foreach gx {0.53 1.20 1.66 2.12} {
    paint_rect pfet [expr {$gx - 0.075}] 1.69 [expr {$gx + 0.075}] 2.53
    paint_rect nfet [expr {$gx - 0.075}] 0.43 [expr {$gx + 0.075}] 0.85
}
save buf_inv2_1v8.mag

# ==============================================================================
# 3. MONTAGEM HIERARQUICA: ro_custom_macro (13.50 x 17.60 um = 237.60 um2)
#    Empilhamento espelhado (N/FS/N/FS/N) com trilhos VPWR/VGND e nwells fundidos
# ==============================================================================
load ro_custom_macro -force
tech unlock *

# Trilhos horizontais de m1 + taps P (VGND em 0.00/6.60/12.60) e taps N (VPWR em 3.60/9.60/15.60)
# Os taps N comecam em 5.42 um para manter >= 0.38 um (nsdm.2) ate o ndiff dos moscaps
foreach yr {0.00 6.60 12.60} {
    paint_rect m1 0.02 [expr {$yr - 0.24}] 12.56 [expr {$yr + 0.24}]
    draw_tap_strip 0.45 12.44 $yr psc psd {0.75 2.75 4.75 6.75 8.75 11.15}
}
paint_rect m1 0.32 [expr {3.60 - 0.24}] 12.88 [expr {3.60 + 0.24}]
draw_tap_strip 0.45  1.15 3.60 nsc nsd {0.75}
draw_tap_strip 5.42 12.44 3.60 nsc nsd {5.75 7.55 11.15}

paint_rect m1 0.32 [expr {9.60 - 0.24}] 12.88 [expr {9.60 + 0.24}]
draw_tap_strip 0.45  1.15 9.60 nsc nsd {0.75}
draw_tap_strip 5.42 12.44 9.60 nsc nsd {5.75 7.55 11.15}

paint_rect m1 0.32 [expr {15.60 - 0.24}] 12.88 [expr {15.60 + 0.24}]
draw_tap_strip 0.45  1.15 15.60 nsc nsd {0.75}
draw_tap_strip 5.42 12.44 15.60 nsc nsd {5.75 7.55 11.15}

# Pocos nwell no topo (nwell.5a >= 0.34 um de ndiff dos moscaps em 4.70 / 6.70)
paint_rect nwell 0.17 2.11  1.76 5.11
paint_rect nwell 1.76 2.11  3.75 3.45
paint_rect nwell 7.05 2.11 12.69 3.96
paint_rect nwell 5.05 3.26 12.69 5.11

paint_rect nwell 0.17 8.01  1.76 11.19
paint_rect nwell 5.05 8.01 12.69 11.19

paint_rect nwell 0.17 14.09  1.76 15.96
paint_rect nwell 5.05 14.09 12.69 15.96

# Instanciacao hierarquica compactada (no limite nwell.5a = 0.34 um entre subcelulas)
# Estagio 0 (y0=0.00, dir=+1, H=3.60)
place_subcell nand3_dly_1v8   0.32 0.00  1 -0.15 3.84
place_subcell moscap_row0_1v8 4.00 0.00  1  0.00 3.84
place_subcell st_buf_1v8_row0 7.10 0.00  1 -0.05 3.96
wire_m2_h 0.52 7.00 2.60 0.09
wire_m2_v 7.00 1.98 2.60 0.09
wire_m2_h 7.00 7.62 1.98 0.09
wire_m2_v 7.62 1.34 1.98 0.09

# Estagio 1 (y0=6.60, dir=-1, H=3.00)
place_subcell inv_dly_1v8     0.32 6.60 -1 -0.15 3.36
place_subcell moscap_1v8      2.00 6.60 -1  0.00 3.24
place_subcell st_buf_1v8_core 5.10 6.60 -1 -0.05 3.36
wire_m2_h 1.42 5.00 4.32 0.09
wire_m2_v 5.00 4.32 5.26 0.09
wire_m2_h 5.00 5.62 5.26 0.09

# Estagio 2 (y0=6.60, dir=+1, H=3.00)
place_subcell inv_dly_1v8     0.32 6.60  1 -0.15 3.36
place_subcell moscap_1v8      2.00 6.60  1  0.00 3.24
place_subcell st_buf_1v8_core 5.10 6.60  1 -0.05 3.36
place_subcell buf_inv2_1v8   10.02 6.60  1 -0.05 3.36
wire_m2_h 1.42 5.00 8.88 0.09
wire_m2_v 5.00 7.94 8.88 0.09
wire_m2_h 5.00 5.62 7.94 0.09

# Estagio 3 (y0=12.60, dir=-1, H=3.00)
place_subcell inv_dly_1v8     0.32 12.60 -1 -0.15 3.36
place_subcell moscap_1v8      2.00 12.60 -1  0.00 3.24
place_subcell st_buf_1v8_core 5.10 12.60 -1 -0.05 3.36
place_subcell buf_inv1_1v8   10.02 12.60 -1 -0.05 3.36
wire_m2_h 1.42 5.00 10.32 0.09
wire_m2_v 5.00 10.32 11.26 0.09
wire_m2_h 5.00 5.62 11.26 0.09

# Ligacao yb: buf_inv1.Y (10.92, 10.32) -> buf_inv2.A (10.55, 7.94)
wire_m2_h 10.55 10.92 10.32 0.09
wire_m2_v 10.55  7.94 10.32 0.09

# Estagio 4 (y0=12.60, dir=+1, H=3.00)
place_subcell inv_dly_1v8     0.32 12.60  1 -0.15 3.36
place_subcell moscap_1v8      2.00 12.60  1  0.00 3.24
place_subcell st_buf_1v8_core 5.10 12.60  1 -0.05 3.36
wire_m2_h 1.42 5.00 14.88 0.09
wire_m2_v 5.00 13.94 14.88 0.09
wire_m2_h 5.00 5.62 13.94 0.09

# Conexoes inter-estagios n0..n3 (ponte m3 em n0/n2 pula o trilho VPWR m2 em 10.24 e 8.24)
put_via2 11.25 1.04 ; wire_m3_v 11.25 1.04 3.05 ; put_via2 11.25 3.05
paint_rect m3 [expr {9.75 - 0.15}] [expr {3.05 - 0.15}] [expr {11.25 + 0.15}] [expr {3.05 + 0.15}]
put_via2  9.75 3.05 ; wire_m2_h 0.97  9.75 3.05 0.09
put_via2  0.97 3.05 ; wire_m3_v 0.97  3.05 5.26 ; put_via2  0.97 5.26

put_via2  9.25 5.56 ; wire_m3_v 9.25  5.56 6.60 ; put_via2  9.25 6.60
wire_m2_h 0.97 9.25 6.60 0.09
put_via2  0.97 6.60 ; wire_m3_v 0.97  6.60 7.94 ; put_via2  0.97 7.94

put_via2  9.25 7.64 ; wire_m3_v 9.25  7.64 9.60 ; put_via2  9.25 9.60
paint_rect m3 [expr {7.75 - 0.15}] [expr {9.60 - 0.15}] [expr {9.25 + 0.15}] [expr {9.60 + 0.15}]
put_via2  7.75 9.60 ; wire_m2_h 0.97  7.75 9.60 0.09
put_via2  0.97 9.60 ; wire_m3_v 0.97  9.60 11.26 ; put_via2 0.97 11.26

put_via2  9.25 11.56 ; wire_m3_v 9.25 11.56 12.60 ; put_via2 9.25 12.60
wire_m2_h 0.97  9.25 12.60 0.09
put_via2  0.97 12.60 ; wire_m3_v 0.97 12.60 13.94 ; put_via2 0.97 13.94

# Realimentacao n4 (coluna m3 em 11.92: >=0.31 um livre de n0=11.25 e VPWR m3=12.42)
put_via2  9.25 13.64 ; wire_m3_v  9.25 13.64 16.05 ; put_via2  9.25 16.05
wire_m2_h 9.25 11.92 16.05 0.09
put_via2 11.92 16.05 ; wire_m3_v 11.92 -0.50 16.05
put_via2 11.92 11.26 ; wire_m2_h 10.55 11.92 11.26 0.09
put_via2 11.92 -0.50 ; wire_m2_h  0.97 11.92 -0.50 0.09
put_via2  0.97 -0.50 ; wire_m3_v  0.97 -0.50  1.98 ; put_via2  0.97  1.98

# Conectividade externa: pinos de sinal (en/rst_n na borda Sul, ro_clk na borda Leste) em met3
# Pinos externos
put_via2 1.97 1.98 ; wire_m3_v 1.97 -0.75 1.98 ; paint_rect m3 1.67 -1.00 2.27 -0.45
put_via2 2.97 1.98 ; wire_m3_v 2.97 -0.75 1.98 ; paint_rect m3 2.67 -1.00 3.27 -0.45

wire_m2_h 11.91 12.67 8.64 0.09
put_via2  12.67  8.64
paint_rect m3 12.42 8.24 13.50 9.04

# Grade PDN interna em met4 ligada pelos via1->via2->via3 nos extremos dos trilhos
# Grade PDN m4 (VGND 0.00..1.60 via3=0.22; VPWR 11.32..12.92 via3=12.67)
paint_rect m4  0.00 -1.00  1.60 16.60
paint_rect m4 11.32 -1.00 12.92 16.60

foreach yg {0.00 6.60 12.60} {
    paint_rect m4 0.00 [expr {$yg - 0.40}] 10.90 [expr {$yg + 0.40}]
    put_via1 0.22 $yg ; put_via2 0.22 $yg
    paint_rect m3 0.00 [expr {$yg - 0.32}] 0.44 [expr {$yg + 0.32}]
    put_via3 0.22 $yg
}
foreach yp {3.60 9.60 15.60} {
    paint_rect m4 2.00 [expr {$yp - 0.40}] 12.92 [expr {$yp + 0.40}]
    put_via1 12.67 $yp ; put_via2 12.67 $yp
    paint_rect m3 12.42 [expr {$yp - 0.25}] 12.92 [expr {$yp + 0.25}]
    put_via3 12.67 $yp
}

# Desloca toda a macro para origem (0,0)..(13.50, 17.60) e cria os 5 pinos LEF (en, rst_n, VPWR, VGND, ro_clk)
# Alinha tudo (instancias + trilhas) para (0,0)..(13.50, 17.60) SEM achatar
select clear
box_um -5 -5 20 22
select area
move n 1.00um
select clear

box_um 1.72 0.05 2.22 0.50
label en c m3
select area label ; port make ; port use signal ; port class input ; select clear

box_um 2.72 0.05 3.22 0.50
label rst_n c m3
select area label ; port make ; port use signal ; port class input ; select clear

box_um 11.32 0.00 12.92 17.60
label VPWR c m4
select area label ; port make ; port use power ; port class inout ; select clear

box_um 0.00 0.00 1.60 17.60
label VGND c m4
select area label ; port make ; port use ground ; port class inout ; select clear

box_um 13.00 9.27 13.45 10.01
label ro_clk c m3
select area label ; port make ; port use signal ; port class output ; select clear

box_um 0.00 0.00 13.50 17.60
property FIXED_BBOX [box values]
select clear

# Executa DRC nativo na celula macro hierarquica antes do streamout
save ro_custom_macro.mag
drc check
drc catchup
box_um -5 -5 20 22
puts stdout "=== MAGIC DRC COUNT (ro_custom_macro HIERARQUICO ULTRA v3.2) ==="
drc count
drc why
puts stdout "=== MACRO LISTALL ==="
foreach item [drc listall why] { puts stdout "MACRO_DRC: $item" }

# Grava GDS e LEF hierarquicos
gds write ro_custom_macro.gds
lef write ro_custom_macro.lef -hide

# Extrai copia plana em memoria para Netgen LVS (sem tocar no .mag/.gds/.lef hierarquicos!)
flatten ro_flat_tmp
load ro_flat_tmp
extract all
ext2spice lvs
ext2spice -o ro_custom_macro_extracted.spice
set f_in [open ro_custom_macro_extracted.spice r]
set sp_txt [read $f_in]
close $f_in
set f_out [open ro_custom_macro_extracted.spice w]
puts -nonewline $f_out [string map {ro_flat_tmp ro_custom_macro} $sp_txt]
close $f_out

puts stdout "=== MAGIC BUILD HIERARQUICO ULTRA v3.2 CONCLUIDO ==="
quit -noprompt
