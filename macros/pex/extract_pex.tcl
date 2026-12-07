# macros/pex/extract_pex.tcl
# Extracao PEX unificada da celula st_buf_1v8 (R+C) e da macro ro_custom_macro (C-only e R+C).
# ==============================================================================

# === SECAO 1: Extracao PEX R+C da celula unitaria st_buf_1v8 (7/7 redes) ===
load st_buf_1v8
select top cell
extract do local
extract all
ext2sim labels on
ext2sim
extresist tolerance 0.01
extresist all
ext2spice lvs
ext2spice cthresh 0
ext2spice rthresh 0
ext2spice extresist on
ext2spice -o st_buf_1v8_pex_rc.spice

# === SECAO 2: Extracao PEX C-only da macro ro_custom_macro (sem resistencias) ===
load ro_custom_macro
flatten ro_pex_tmp
load ro_pex_tmp
save ro_pex_tmp.mag
select top cell
extract do local
extract all
ext2spice lvs
ext2spice cthresh 0
ext2spice extresist off
ext2spice -o ro_custom_macro_pex_c.spice

set f_in [open ro_custom_macro_pex_c.spice r]
set sp_txt [read $f_in]
close $f_in
set f_out [open ro_custom_macro_pex_c.spice w]
puts -nonewline $f_out [string map {ro_pex_tmp ro_custom_macro} $sp_txt]
close $f_out

# === SECAO 3: Extracao PEX R+C da macro ro_custom_macro (33/33 redes) ===
ext2sim labels on
ext2sim
extresist tolerance 0.01
extresist all
ext2spice lvs
ext2spice cthresh 0
ext2spice rthresh 0
ext2spice extresist on
ext2spice -o ro_custom_macro_pex_rc.spice

set f_in [open ro_custom_macro_pex_rc.spice r]
set sp_txt [read $f_in]
close $f_in
set f_out [open ro_custom_macro_pex_rc.spice w]
puts -nonewline $f_out [string map {ro_pex_tmp ro_custom_macro} $sp_txt]
close $f_out

puts stdout "=== PEX UNIFICADA (st_buf_1v8 R+C + ro_custom_macro C-only e R+C) CONCLUIDA ==="
quit -noprompt
