# ============================================================
# Sentaurus Visual (Svisual) Tcl script : Ion, Ioff, Ion/Ioff, Vt, SS
# Run in the Svisual Tcl console:   source ion_ioff_svisual.tcl
# Can be re-run any number of times (dataset gets a unique name).
# ============================================================
set PLT  "IdVg_IdVg_nMOSFET_des.plt"   ;# Id-Vg result (Vd = VDD)
set VDD  1.0
set Icc  1e-7      ;# constant-current Vt criterion (A/um)
set Ilo  1e-10     ;# SS lower current (A/um)
set Ihi  1e-9      ;# SS upper current (A/um)
set OUT  "ion_ioff_results.txt"

# unique dataset name so re-running never clashes with an old one
set DS "PLT_[clock seconds]"
load_file $PLT -name $DS

# ---- read the data (method A: straight from the dataset, no plot needed)
set X {}
set Yraw {}
if {[catch {
      set X    [get_variable_data "gate OuterVoltage"   -dataset $DS]
      set Yraw [get_variable_data "drain TotalCurrent"  -dataset $DS]
   }]} {
   # ---- method B: through a curve in a new plot
   set PN "P_$DS"
   create_plot -name $PN -dataset $DS
   set CN [create_curve -plot $PN -dataset $DS -axisX "gate OuterVoltage" -axisY "drain TotalCurrent"]
   set X    [get_curve_data $CN -axisX -plot $PN]
   set Yraw [get_curve_data $CN -axisY -plot $PN]
}
puts "points read: [llength $X]"

set Y {}
foreach y $Yraw { lappend Y [expr {abs($y)}] }

# Id at a given Vg (linear interpolation)
proc yat {X Y x0} {
  set n [llength $X]
  for {set i 0} {$i < $n-1} {incr i} {
    set x1 [lindex $X $i]; set x2 [lindex $X [expr {$i+1}]]
    if {($x0 >= $x1 - 1e-12 && $x0 <= $x2 + 1e-12)} {
      set y1 [lindex $Y $i]; set y2 [lindex $Y [expr {$i+1}]]
      if {$x2 == $x1} { return $y1 }
      return [expr {$y1 + ($y2-$y1)*($x0-$x1)/($x2-$x1)}]
    }
  }
  return "n/a"
}

# Vg at a given Id (log interpolation, first rising crossing)
proc xat {X Y y0} {
  set n [llength $X]
  for {set i 0} {$i < $n-1} {incr i} {
    set y1 [lindex $Y $i]; set y2 [lindex $Y [expr {$i+1}]]
    if {$y1 > 0 && $y2 > 0 && $y1 <= $y0 && $y0 <= $y2} {
      set x1 [lindex $X $i]; set x2 [lindex $X [expr {$i+1}]]
      set f [expr {(log10($y0)-log10($y1))/(log10($y2)-log10($y1))}]
      return [expr {$x1 + $f*($x2-$x1)}]
    }
  }
  return "n/a"
}

set Ioff  [yat $X $Y 0.0]
set Ion   [yat $X $Y $VDD]
set ratio "n/a"
if {$Ioff ne "n/a" && $Ion ne "n/a" && $Ioff > 0} { set ratio [expr {$Ion/$Ioff}] }
set Vt [xat $X $Y $Icc]
set V1 [xat $X $Y $Ilo]
set V2 [xat $X $Y $Ihi]
set SS "n/a"
if {$V1 ne "n/a" && $V2 ne "n/a"} {
  set SS [expr {1000.0*($V2-$V1)/(log10($Ihi)-log10($Ilo))}]
}

puts "----------------------------------------"
puts "Ioff (Vg=0)    = $Ioff A/um"
puts "Ion  (Vg=$VDD) = $Ion A/um"
puts "Ion/Ioff       = $ratio"
puts "Vt (Id=$Icc)   = $Vt V"
puts "SS             = $SS mV/dec"
puts "----------------------------------------"

# ---- save results (never stops the script if the folder is not writable)
set text "Ioff_A_per_um  $Ioff\nIon_A_per_um   $Ion\nIon_over_Ioff  $ratio\nVt_V           $Vt\nSS_mV_per_dec  $SS\n"
set saved ""
foreach dir [list [pwd] $env(HOME) /tmp] {
  set f [file join $dir [file tail $OUT]]
  if {![catch {
        set fp [open $f w]
        puts -nonewline $fp $text
        close $fp
     }]} {
    set saved $f
    break
  }
}
if {$saved ne ""} {
  puts "Results saved to: $saved"
} else {
  puts "Could not save a results file - copy the values printed above."
}

