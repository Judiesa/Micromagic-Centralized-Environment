#!/usr/bin/env wishensure_base_libraries_exist 
# ----------------------------------------------------
# Micromagic Library Manager v8.5 (Final Corrected)
# - New moved to Edit menu.
# - Rename added to Edit menu.
# - Open opens a file dialog for .sue, .scm, .lay.
# - All commands defined before use.
# ----------------------------------------------------
# ====================================================
set available_techs  [list "mmi25" "ihp130"]
set default_tech_name "mmi25"
set tech_file_path   "/home/sara/pdks/placeholder_pdk/tech/placeholder.tf"
# ====================================================

wm title . "Library Manager"
wm geometry . 800x600
tk appname librarymgr
# --- Global variables ---
set designs_base_path "/home/sara/cad/midterm/directory"

set sue_system_libs_path "/home/sara/cad/mmi_pd/sue/schematics"

array set system_library_map {
    "analog"  "mspice"
    "digital" "devices"
}

array set libraries {}
array set cell_views {}
set db_file "micromagic.db"
set micromagic_dialog_result ""
set selected_library ""
set selected_cell ""
set libraryFilter ""
set cellFilter ""
set viewFilter ""
set current_tech_file ""

# ====================================================
# ** CIW Communication Procedure **
# ====================================================
proc log_to_ciw {message} {
    # The application name of the main CIW window must be 'ciw'
    # We use 'catch' to prevent errors if the ciw window doesn't exist.
    if {[catch {send ciw "log_message \"Library Manager: $message\""} err]} {
        # If sending fails (e.g., ciw is not open),
        # print the log to the terminal with a prefix.
        puts "ciw not found: Library Manager: $message"
    }
}


# ====================================================
# ** Dialog and Callback Procedures **
# ====================================================
proc create_dialog {title prompt callback} {
    global micromagic_dialog_result
    set micromagic_dialog_result ""
    set d .dialog
    if {[winfo exists $d]} { destroy $d }
    toplevel $d
    wm title $d $title
    wm transient $d .
    label $d.l -text $prompt
    entry $d.e -textvariable micromagic_dialog_result -width 30
    pack $d.l $d.e -pady 10 -padx 10
    frame $d.f
    button $d.f.ok -text "OK" -width 8 -command $callback
    button $d.f.cancel -text "Cancel" -width 8 -command "destroy $d"
    pack $d.f.ok $d.f.cancel -side left -expand 1 -padx 10 -pady 5
    pack $d.f
    bind $d.e <Return> "$d.f.ok invoke"
    set x [expr {[winfo rootx .] + ([winfo width .] / 2) - ([winfo reqwidth $d] / 2)}]
    set y [expr {[winfo rooty .] + ([winfo height .] / 2) - ([winfo reqheight $d] / 2)}]
    wm geometry $d "+$x+$y"
    focus $d.e
    grab $d
}

# ====================================================
# ** REPLACEMENT PROCEDURES FOR MULTI-PATH SUPPORT **
# ====================================================
proc register_sue_libraries {} {
    global libraries
    
    array set sue_libs {
        "devices" "/home/sara/cad/mmi_pd/sue/schematics/devices"
        "mspice"  "/home/sara/cad/mmi_pd/sue/schematics/mspice"
    }

    foreach {name path} [array get sue_libs] {
        if {[file isdirectory $path]} {
            set libraries($name) $path
        }
    }
}

proc save_data_to_file {} {
    global db_file libraries cell_views
    if {[catch {open $db_file w} f]} { return }
    foreach lib [array names libraries] {
        puts $f "LIB:$lib,$libraries($lib)"
    }
    foreach key [array names cell_views] {
        set views $cell_views($key)
        if {"$views" != ""} {
            puts $f "CELL:$key,$views"
        }
    }
    close $f
}
proc load_data_from_file {} {
    global db_file libraries cell_views designs_base_path

    set all_items [glob -nocomplain [file join $designs_base_path *]]
    foreach item $all_items {
        if {[file isdirectory $item]} {
            set lib_name [file tail $item]
            set libraries($lib_name) $item
        }
    }

    if {![file exists $db_file]} {
        save_data_to_file
        return
    }
    if {[catch {open $db_file r} f]} { return }
    while {[gets $f line] >= 0} {
        if {[regexp {^LIB:([^,]+),(.+)$} $line -> name path]} {
            if {[file isdirectory $path] && ![info exists libraries($name)]} {
                set libraries($name) $path
            }
        }
        if {[regexp {^CELL:(.+),(.+),(.+)$} $line -> lib cell views]} {
            if {[info exists libraries($lib)]} {
                set cell_views($lib,$cell) $views
            }
        }
    }
    close $f
}

proc finish_add_library {} {
    global libraries micromagic_dialog_result designs_base_path
    set libname [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$libname == "" || [string first "/" $libname] != -1} {
        tk_messageBox -icon error -message "Invalid library name."
        return
    }
    if {[info exists libraries($libname)]} {
        tk_messageBox -icon error -message "Library '$libname' already exists."
        return
    }

    set lib_dir [file join $designs_base_path $libname]

    if {[catch {file mkdir $lib_dir} err]} {
        tk_messageBox -icon error -title "Library Creation Failed" -message "Could not create library directory:\n$lib_dir\n\nReason: $err"
        return
    }

    set libraries($libname) $lib_dir
    log_to_ciw "Library '$libname' created successfully in user path."
    save_data_to_file
    update_library_listbox
}
proc finish_add_cell {} {
    global cell_views selected_library micromagic_dialog_result
    set cellname [string trim $micromagic_dialog_result]
    set lib $selected_library
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$cellname == "" || [string first "/" $cellname] != -1} {
        tk_messageBox -icon error -message "Invalid cell name."
        return
    }
    if {[info exists cell_views($lib,$cellname)]} {
        tk_messageBox -icon error -message "Cell '$cellname' already exists."
        return
    }

    set cell_views($lib,$cellname) ""
    log_to_ciw "Cell '$cellname' created in library '$lib'."
    save_data_to_file
    update_cell_listbox $lib
}
proc get_library_path {lib_name} {
    global libraries
    if {[info exists libraries($lib_name)]} {
        return $libraries($lib_name)
    }
    return ""
}
proc finish_add_view {} {
    global cell_views selected_library selected_cell micromagic_dialog_result designs_base_path

    set viewname [string trim [string tolower $micromagic_dialog_result]]
    set lib $selected_library
    set cell $selected_cell

    if {[winfo exists .dialog]} { destroy .dialog }
    if {$viewname == ""} { return }
    if {[lsearch -exact $cell_views($lib,$cell) $viewname] != -1} { 
        tk_messageBox -icon error -message "View '$viewname' already exists."
        return 
    }

    set ext ""
    set is_layout 0
    switch -glob $viewname {
        "schematic" - "sym" { set ext ".sue" }
        "layout" - "lay"    { set ext ".max"; set is_layout 1 }
        default             { set ext ".$viewname" }
    }
    if {$ext == ""} { 
        tk_messageBox -icon error -message "Unknown view type '$viewname'."
        return 
    }

    set tech_to_use "mmi25"
    if {$is_layout} {
        log_to_ciw "Layout view detected. Opening technology selection dialog..."
        set choice [choose_technology_dialog]
        if {$choice == ""} {
            log_to_ciw "Layout creation cancelled by user."
            return
        }
        set tech_to_use $choice
        log_to_ciw "Technology '$tech_to_use' selected."
    }

    set lib_path [get_library_path $lib]
    if {$lib_path == ""} {
        tk_messageBox -icon error -message "FATAL: Could not find path for library '$lib'."
        return
    }

    set filepath [file join $lib_path "$cell$ext"]
    log_to_ciw "Attempting to create file at: $filepath"

    if {![file exists $filepath]} {
        if {[catch {open $filepath w} f]} { 
            tk_messageBox -icon error -message "Could not create view file:\n$filepath"
            return 
        }

        if {$ext == ".sue"} {
            puts $f "# SUE version MMI_SUE4.4.0\n"
            puts $f "proc SCHEMATIC_${cell} {} {\n  # Empty schematic for cell '$cell'\n}\n"
            puts $f "proc ICON_${cell} args {\n  # Default icon\n  icon_setup \$args \{\{origin \{0 0\}\} \{orient R0\}\}\n}"
        } elseif {$ext == ".max"} {
            puts $f "max 3"
            puts $f "tech $tech_to_use"
            puts $f "resolution 0.001\n"
            puts $f "CELL $cell $lib\n"
            puts $f "  SECTION RECTS {\n  } SECTION RECTS\n"
            puts $f "ENDCELL"
        } else {
            puts $f "# Micromagic Library Manager\n# View: $viewname\n# Cell: $cell"
        }
        close $f
        log_to_ciw "Successfully created file."
    }
    
    lappend cell_views($lib,$cell) $viewname
    save_data_to_file
    update_view_listbox $lib $cell
    update idletasks
}
proc choose_technology_dialog {} {
    global micromagic_internal_tech_choice

    set d .tech_dialog
    toplevel $d
    wm title $d "Select Technology"
    wm transient $d .

    set available_techs [list "mmi25" "ihp130"]
    set selected_tech [lindex $available_techs 0]
    set micromagic_internal_tech_choice "CANCEL"

    label $d.l -text "Choose a technology for the new layout:" -pady 10
    pack $d.l

    foreach tech $available_techs {
        radiobutton $d.rb_$tech -text $tech -variable selected_tech -value $tech
        pack $d.rb_$tech -anchor w -padx 20
    }
    
    frame $d.f
    button $d.f.ok -text "OK" -width 8 -command "set micromagic_internal_tech_choice \$selected_tech"
    button $d.f.cancel -text "Cancel" -width 8 -command {set micromagic_internal_tech_choice CANCEL}
    pack $d.f.ok $d.f.cancel -side left -expand 1 -padx 10 -pady 10
    pack $d.f
    
    set x [expr {[winfo rootx .] + ([winfo width .] / 2) - ([winfo reqwidth $d] / 2)}]
    set y [expr {[winfo rooty .] + ([winfo height .] / 2) - ([winfo reqheight $d] / 2)}]
    wm geometry $d "+$x+$y"
    grab $d
    
    tkwait variable micromagic_internal_tech_choice
    
    destroy $d
    
    if {$micromagic_internal_tech_choice == "CANCEL"} { return "" }
    return $micromagic_internal_tech_choice
}
proc scan_library_for_cells {lib_name lib_path} {
    global cell_views
    
    foreach filepath [glob -nocomplain [file join $lib_path *.sue]] {
        set cell_name [file rootname [file tail $filepath]]
        
        if {![info exists cell_views($lib_name,$cell_name)]} {
            set cell_views($lib_name,$cell_name) [list "schematic"]
        } else {
            if {[lsearch -exact $cell_views($lib_name,$cell_name) "schematic"] == -1} {
                lappend cell_views($lib_name,$cell_name) "schematic"
            }
        }
    }
    
    foreach filepath [glob -nocomplain [file join $lib_path *.max]] {
        set cell_name [file rootname [file tail $filepath]]
        if {![info exists cell_views($lib_name,$cell_name)]} {
            set cell_views($lib_name,$cell_name) [list "layout"]
        } else {
            if {[lsearch -exact $cell_views($lib_name,$cell_name) "layout"] == -1} {
                lappend cell_views($lib_name,$cell_name) "layout"
            }
        }
    }
}
proc initialize_all_libraries {} {
    global libraries designs_base_path system_library_map sue_system_libs_path
    
    foreach item [glob -nocomplain [file join $designs_base_path *]] {
        if {[file isdirectory $item]} {
            set lib_name [file tail $item]
            set libraries($lib_name) $item
        }
    }

    foreach {name path_suffix} [array get system_library_map] {
        set full_path [file join $sue_system_libs_path $path_suffix]
        if {[file isdirectory $full_path]} {
            set libraries($name) $full_path
        } else {
            log_to_ciw "Warning: SUE system library not found at $full_path"
        }
    }
}
# ====================================================
# ** Core GUI Procedures **
# ====================================================
proc update_library_listbox {} {
    global libraries libraryFilter cell_views
    .mainFrame.libFrame.libList delete 0 end
    
    foreach lib [lsort [array names libraries]] {
        if {("$libraryFilter" == "") || [string match $libraryFilter $lib]} {
            .mainFrame.libFrame.libList insert end $lib
            

            scan_library_for_cells $lib $libraries($lib)
        }
    }
    set libraryFilter ""
}
proc update_cell_listbox {lib} {
    global cell_views cellFilter
    .mainFrame.cellFrame.cellList delete 0 end
    .mainFrame.viewFrame.viewList delete 0 end
    if {$lib == ""} { return }
    set unique_cells {}
    foreach key [array names cell_views] {
        if {[regexp "^$lib," $key]} {
            lappend unique_cells [lindex [split $key ","] 1]
        }
    }
    set sorted_cells [lsort $unique_cells]
    set final_cells {}
    foreach cell $sorted_cells {
        if {[lsearch -exact $final_cells $cell] == -1} {
            lappend final_cells $cell
        }
    }
    foreach cell $final_cells {
        if {("$cellFilter" == "") || [string match $cellFilter $cell]} {
            .mainFrame.cellFrame.cellList insert end $cell
        }
    }
    set cellFilter ""
}
proc update_view_listbox {lib cell} {
    global cell_views viewFilter
    .mainFrame.viewFrame.viewList delete 0 end
    if {$lib == "" || $cell == ""} { return }
    if {[info exists cell_views($lib,$cell)]} {
        foreach view [lsort $cell_views($lib,$cell)] {
            if {("$viewFilter" == "") || [string match $viewFilter $view]} {
                .mainFrame.viewFrame.viewList insert end $view
            }
        }
    }
    set viewFilter ""
}
proc on_library_select {} {
    global selected_library
    set index [.mainFrame.libFrame.libList curselection]
    if {$index == ""} {
        set selected_library ""
        return
    }
    set selected_library [.mainFrame.libFrame.libList get $index]
    update_cell_listbox $selected_library
}
proc on_cell_select {} {
    global selected_library selected_cell
    set cell_idx [.mainFrame.cellFrame.cellList curselection]
    if {$cell_idx == ""} {
        set selected_cell ""
        return
    }
    set selected_cell [.mainFrame.cellFrame.cellList get $cell_idx]
    update_view_listbox $selected_library $selected_cell
}
proc on_view_open {} {
    global selected_library selected_cell
    set view_idx [.mainFrame.viewFrame.viewList curselection]
    if {$selected_library == "" || $selected_cell == "" || $view_idx == ""} { return }
    set view [.mainFrame.viewFrame.viewList get $view_idx]
    open_cellview_in_editor $selected_library $selected_cell $view
}

proc open_cellview_in_editor {lib cell view} {
    set lib_path [get_library_path $lib]

    if {$lib_path == "" || ![file isdirectory $lib_path]} {
        show_message "Error" "Could not find a valid directory for library '$lib'.\nPath: '$lib_path'"
        return
    }

    set editor_command "gedit"
    set sue_wrapper_path "/home/sara/run_sue.sh"
    set max_wrapper_path "/home/sara/run_max.sh"

    set ext ""
    switch -glob [string tolower $view] {
        "schematic" - "sym" { set ext ".sue"; set editor_command $sue_wrapper_path }
        "layout" - "lay"    { set ext ".max"; set editor_command $max_wrapper_path }
        default             { set ext ".$view" }
    }
    if {$ext == ""} { 
        show_message "Error" "Could not determine file type for view '$view'."
        return 
    }
    
    set full_filepath [file join $lib_path "$cell$ext"]
    
    if {![file exists $full_filepath]} {
        show_message "Error" "File does not exist:\n$full_filepath"
        return
    }
    
    log_to_ciw "Launching '$full_filepath' with editor '$editor_command'."
    
    if {[catch {exec $editor_command $full_filepath &} error_msg]} {
        show_message "Execution Failed" "Could not launch editor.\nCommand: $editor_command $full_filepath\n\nError: $error_msg"
    }
}
proc show_message {title message} {
    tk_messageBox -title $title -message $message
}
proc add_cell_from_gui {} {
    global selected_library
    if {$selected_library == ""} {
        tk_messageBox -icon warning -message "No library selected."
        return
    }
    create_dialog "New Cell" "Enter cell name for library '$selected_library':" "finish_add_cell"
}
proc add_view_from_gui {} {
    global selected_library selected_cell
    if {$selected_library == "" || $selected_cell == ""} {
        tk_messageBox -icon warning -message "Select a library and a cell first."
        return
    }
    create_dialog "New View" "Enter view name for cell '$selected_cell':" "finish_add_view"
}
proc delete_library_from_gui {} {
    global libraries cell_views selected_library designs_base_path
    if {$selected_library == ""} { show_message "Warning" "No library selected."; return }
    set confirm [tk_messageBox -type yesno -icon question -title "Confirm" -message "Delete library '$selected_library' and all its contents?"]
    if {$confirm == "yes"} {
        log_to_ciw "library '$selected_library' deleted."
        set libpath [file join $designs_base_path $selected_library]
        if {[file isdirectory $libpath]} { file delete -force $libpath }
        unset libraries($selected_library)
        foreach key [array names cell_views] {
            if {[regexp "^$selected_library," $key]} { unset cell_views($key) }
        }
        set selected_library ""
        save_data_to_file
        update_library_listbox
        update_cell_listbox ""
    }
}
proc delete_cell_from_gui {} {
    global cell_views selected_library selected_cell designs_base_path
    if {$selected_library == "" || $selected_cell == ""} { show_message "Warning" "No cell selected."; return }
    set confirm [tk_messageBox -type yesno -icon question -title "Confirm" -message "Delete all files for cell '$selected_cell' from library '$selected_library'?"]
    if {$confirm == "yes"} {
        log_to_ciw "cell '$selected_cell' from library '$selected_library' deleted."
        set lib_dir [file join $designs_base_path $selected_library]

        set files_to_delete [glob -nocomplain [file join $lib_dir "$selected_cell.*"]]
        if {[llength $files_to_delete] > 0} {
            if {[catch {foreach f $files_to_delete {file delete $f}} err]} {
                 show_message "Error" "Could not delete all cell files:\n$err"
            }
        }


        if {[info exists cell_views($selected_library,$selected_cell)]} {
            unset cell_views($selected_library,$selected_cell)
        }
        set selected_cell ""
        save_data_to_file
        update_cell_listbox $selected_library
    }
}
proc delete_view_from_gui {} {
    global cell_views selected_library selected_cell designs_base_path
    set view_idx [.mainFrame.viewFrame.viewList curselection]
    if {$selected_library == "" || $selected_cell == "" || $view_idx == ""} { show_message "Warning" "No view selected."; return }
    set view_to_delete [.mainFrame.viewFrame.viewList get $view_idx]
    set confirm [tk_messageBox -type yesno -icon question -title "Confirm" -message "Delete view '$view_to_delete' from cell '$selected_cell'?\nThis will delete the associated file if it exists."]
    if {$confirm == "yes"} {
        log_to_ciw "view '$view_to_delete' from cell '$selected_library/$selected_cell' deleted."
        set current_views $cell_views($selected_library,$selected_cell)
        set idx [lsearch -exact $current_views $view_to_delete]
        if {$idx != -1} {
            set ext ""
            switch -glob [string tolower $view_to_delete] {
                "schematic" - "sym" { set ext ".sue" }
                "layout" - "lay"    { set ext ".max" }
                default             { set ext ".$view_to_delete" }
            }
            if {$ext != ""} {
                set file_to_delete [file join $designs_base_path $selected_library "$selected_cell$ext"]
                if {[file exists $file_to_delete]} {
                    file delete $file_to_delete
                }
            }            

            set new_views [lreplace $current_views $idx $idx]
            set cell_views($selected_library,$selected_cell) $new_views
            save_data_to_file
            update_view_listbox $selected_library $selected_cell
        }
    }
}
# ====================================================
# ** Rename Procedures (Fixed syntax errors) **
# ====================================================
proc rename_library_gui {} {
    global selected_library
    if {$selected_library == ""} {
        tk_messageBox -icon warning -message "No library selected."
        return
    }
    create_dialog "Rename Library" "Enter new name for library '$selected_library':" "finish_rename_library"
}

proc finish_rename_library {} {
    global micromagic_dialog_result selected_library libraries cell_views designs_base_path
    set newname [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$newname == "" || $newname == $selected_library} { return }
    if {[info exists libraries($newname)]} { tk_messageBox -icon error -message "Library '$newname' already exists."; return }

    set old_path [file join $designs_base_path $selected_library]
    set new_path [file join $designs_base_path $newname]
    if {[file isdirectory $old_path]} {
        if {[catch {file rename $old_path $new_path} err]} { tk_messageBox -icon error -message "Could not rename library directory:\n$err"; return }
    }

    set libraries($newname) 1
    unset libraries($selected_library)
    log_to_ciw "Library '$selected_library' renamed to '$newname'."   
    foreach key [array names cell_views "$selected_library,*"] {
        set rest [lindex [split $key ","] 1]
        set cell_views($newname,$rest) $cell_views($key)
        unset cell_views($key)
    }

    set selected_library $newname
    save_data_to_file
    update_library_listbox
    update_cell_listbox $selected_library
    show_message "Success" "Library renamed to '$newname'."
}

proc rename_cell_gui {} {
    global selected_library selected_cell
    if {$selected_library == "" || $selected_cell == ""} {
        tk_messageBox -icon warning -message "No cell selected."
        return
    }
    create_dialog "Rename Cell" "Enter new name for cell '$selected_cell':" "finish_rename_cell"
}

proc finish_rename_cell {} {
    global micromagic_dialog_result selected_library selected_cell cell_views designs_base_path
    set newname [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$newname == "" || $newname == $selected_cell} { return }
    set lib $selected_library
    if {[info exists cell_views($lib,$newname)]} { tk_messageBox -icon error -message "Cell '$newname' already exists in library '$lib'."; return }

  
    if {![info exists cell_views($lib,$selected_cell)]} {
        return
    }
    set views_to_rename $cell_views($lib,$selected_cell)

    foreach view $views_to_rename {
        set ext ""
        switch -glob [string tolower $view] {
            "schematic" - "sym" { set ext ".sue" }
            "layout" - "lay"   { set ext ".max" }
            default             { set ext ".$view" }
        }
        if {$ext == ""} { continue }

        set old_filepath [file join $designs_base_path $lib "$selected_cell$ext"]
        set new_filepath [file join $designs_base_path $lib "$newname$ext"]

        if {[file exists $old_filepath]} {
            if {[catch {file rename $old_filepath $new_filepath} err]} {
                tk_messageBox -icon error -message "Could not rename file '$old_filepath':\n$err"
                return
            }
        }
    }
    
    set cell_views($lib,$newname) $views_to_rename
    unset cell_views($lib,$selected_cell)

    
    log_to_ciw "Cell '$selected_cell' in library '$lib' renamed to '$newname'."   
    set selected_cell $newname
    save_data_to_file
    update_cell_listbox $lib
    update_view_listbox $lib $newname
    show_message "Success" "Cell renamed to '$newname'."
}

proc rename_view_gui {} {
    global selected_library selected_cell
    set view_idx [.mainFrame.viewFrame.viewList curselection]
    if {$selected_library == "" || $selected_cell == "" || $view_idx == ""} {
        tk_messageBox -icon warning -message "No view selected."
        return
    }
    set oldview [.mainFrame.viewFrame.viewList get $view_idx]
    create_dialog "Rename View" "Enter new name for view '$oldview':" "finish_rename_view"
}

proc finish_rename_view {} {
    global micromagic_dialog_result selected_library selected_cell cell_views
    set newname [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$newname == ""} { return }
    set lib $selected_library
    set cell $selected_cell
    set view_idx [.mainFrame.viewFrame.viewList curselection]
    if {$view_idx == ""} { return }
    set oldview [.mainFrame.viewFrame.viewList get $view_idx]
    if {[string equal $newname $oldview]} { return }
    if {[lsearch -exact $cell_views($lib,$cell) $newname] != -1} {
        tk_messageBox -icon error -message "View '$newname' already exists."
        return
    }
    set views $cell_views($lib,$cell)
    set idx [lsearch -exact $views $oldview]
    set views [lreplace $views $idx $idx $newname]
    set cell_views($lib,$cell) $views
    log_to_ciw "View '$oldview' in cell '$lib/$cell' renamed to '$newname'."    
    save_data_to_file
    update_view_listbox $lib $cell
    show_message "Success" "View '$oldview' renamed to '$newname'."
}

# ====================================================
# ** Filter Procedures **
# ====================================================
proc filter_libraries {} {
    global libraryFilter
    set libraryFilter ""
    create_dialog "Filter Libraries" "Enter library filter pattern (e.g., test*):" "finish_filter_libs"
}
proc finish_filter_libs {} {
    global micromagic_dialog_result libraryFilter
    set libraryFilter $micromagic_dialog_result
    if {[winfo exists .dialog]} { destroy .dialog }
    update_library_listbox
}
proc filter_cells {} {
    global cellFilter selected_library
    if {$selected_library == ""} {return}
    set cellFilter ""
    create_dialog "Filter Cells" "Enter cell filter pattern:" "finish_filter_cells"
}
proc finish_filter_cells {} {
    global micromagic_dialog_result cellFilter selected_library
    set cellFilter $micromagic_dialog_result
    if {[winfo exists .dialog]} { destroy .dialog }
    update_cell_listbox $selected_library
}
proc filter_views {} {
    global viewFilter selected_library selected_cell
    if {$selected_cell == ""} {return}
    set viewFilter ""
    create_dialog "Filter Views" "Enter view filter pattern:" "finish_filter_views"
}
proc finish_filter_views {} {
    global micromagic_dialog_result viewFilter selected_library selected_cell
    set viewFilter $micromagic_dialog_result
    if {[winfo exists .dialog]} { destroy .dialog }
    update_view_listbox $selected_library $selected_cell
}
# ====================================================
# ** Design Manager Procedures **
# ====================================================
proc copy_cell_from_gui {} {
    global selected_library selected_cell
    if {$selected_library == "" || $selected_cell == ""} {
        tk_messageBox -icon warning -message "Select a library and a cell first."
        return
    }
    create_dialog "Copy Cell" "Enter destination (library:new_cell_name):" "finish_copy_cell"
}

proc finish_copy_cell {} {
    global micromagic_dialog_result selected_library selected_cell libraries cell_views designs_base_path
    set dest_info [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$dest_info == "" || [llength [split $dest_info ":"]] != 2} { show_message "Error" "Invalid format. Use: library:new_cell_name"; return }
    set dest_lib [lindex [split $dest_info ":"] 0]
    set dest_cell [lindex [split $dest_info ":"] 1]

    if {![info exists libraries($dest_lib)]} {
        set confirm [tk_messageBox -type yesno -icon question -title "Create Library?" -message "Destination library '$dest_lib' does not exist.\nDo you want to create it now?"]
        if {$confirm == "no"} { return }
        set lib_dir [file join $designs_base_path $dest_lib]
        if {[catch {file mkdir $lib_dir} err]} { show_message "Error" "Could not create new library directory:\n$err"; return }
        set libraries($dest_lib) 1
        log_to_ciw "Library '$dest_lib' created automatically during copy operation."
        update_library_listbox
    }

    if {[info exists cell_views($dest_lib,$dest_cell)]} { show_message "Error" "Cell '$dest_cell' already exists in library '$dest_lib'."; return }
    if {![info exists cell_views($selected_library,$selected_cell)]} { show_message "Error" "Source cell has no views to copy."; return }
    
    set source_views $cell_views($selected_library,$selected_cell)
    
    foreach view $source_views {
        set ext ""
        switch -glob [string tolower $view] {
            "schematic" - "sym" { set ext ".sue" }
            "layout" - "lay"   { set ext ".max" }
            default             { set ext ".$view" }
        }
        if {$ext == ""} { continue }
        
        set source_filepath [file join $designs_base_path $selected_library "$selected_cell$ext"]
        set dest_filepath [file join $designs_base_path $dest_lib "$dest_cell$ext"]
        
        if {[file exists $source_filepath]} {
            if {$ext == ".sue"} {
                if {[catch {
                    set chan [open $source_filepath r]
                    set content [read $chan]
                    close $chan
                   
                    regsub -all "SCHEMATIC_${selected_cell}" $content "SCHEMATIC_${dest_cell}" content
                    regsub -all "ICON_${selected_cell}" $content "ICON_${dest_cell}" content
                    regsub -all "'$selected_cell'" $content "'$dest_cell'" content
                    
                    set chan [open $dest_filepath w]
                    puts -nonewline $chan $content
                    close $chan
                } err]} {
                    show_message "Error" "Failed to copy and patch .sue file: $err"
                    return
                }
            } else {
                if {[catch {
                    set in_chan [open $source_filepath r]
                    fconfigure $in_chan -translation binary
                    set content [read $in_chan]
                    close $in_chan
                    set out_chan [open $dest_filepath w]
                    fconfigure $out_chan -translation binary
                    puts -nonewline $out_chan $content
                    close $out_chan
                } err]} {
                    show_message "Error" "Failed to copy file '$source_filepath': $err"
                    return
                }
            }
        }
    }
    set cell_views($dest_lib,$dest_cell) $source_views
    log_to_ciw "Copied cell '$selected_library/$selected_cell' to '$dest_lib/$dest_cell'."
    save_data_to_file
    update_cell_listbox $dest_lib
    show_message "Success" "Cell '$selected_cell' copied to '$dest_lib' as '$dest_cell'."
}
proc check_out_gui {} {
    global selected_library selected_cell designs_base_path
    if {$selected_library == "" || $selected_cell == ""} {tk_messageBox -icon warning -message "Select a cell to check out."; return}
    set lock_file [file join $designs_base_path $selected_library $selected_cell ".lock"]
    if {[file exists $lock_file]} { show_message "Warning" "Cell '$selected_cell' is already checked out."; return }
    if {[catch {open $lock_file w} f]} { show_message "Error" "Could not create lock file."; return }
    close $f
    show_message "Success" "Cell '$selected_cell' checked out successfully."
}
proc check_in_gui {} {
    global selected_library selected_cell designs_base_path
    if {$selected_library == "" || $selected_cell == ""} {tk_messageBox -icon warning -message "Select a cell to check in."; return}
    set lock_file [file join $designs_base_path $selected_library $selected_cell ".lock"]
    if {![file exists $lock_file]} { show_message "Warning" "Cell '$selected_cell' was not checked out."; return }
    file delete $lock_file
    show_message "Success" "Cell '$selected_cell' checked in successfully."
}
# ====================================================
# ** NEW Procedures for Cadence-like Menu Items **
# ====================================================
proc open_from_gui {} {
    global designs_base_path

    set types {
        {"SUE Files" {.sue .sym}}
        {"Scheme Files" {.scm}}
        {"Layout Files" {.lay .max .layout}}
        {"All Files" *}
    }
    set filename [tk_getOpenFile -title "Open Schematic/Layout" -filetypes $types]
    if {$filename != ""} {
        set editor_command "gedit"
        set ext [file extension $filename]
        

        set ext [string tolower $ext]

        switch -glob $ext {
            ".sue" - ".scm" - ".sym" { set editor_command "sue" }
            ".lay" - ".max" - ".layout" { set editor_command "max" }
            default         { set editor_command "gedit" }
        }

        if {[catch {exec $editor_command $filename &} error_msg]} {
            show_message "Error" "Failed to open file '$filename'.\n$error_msg"
        }
    }
}
proc open_tech_file {filepath} {
    log_to_ciw "INFO: Received request to open technology file: $filepath"

    if {![file exists $filepath]} {
        set msg "Technology file not found at path: $filepath"
        log_to_ciw "ERROR: $msg"
        show_message "Error" $msg
        return
    }

    set editor "gedit"
    if {[catch {exec $editor $filepath &} err]} {
        set msg "Failed to open technology file with '$editor'.\nError: $err"
        log_to_ciw "ERROR: $msg"
        show_message "Error" $msg
    } else {
        log_to_ciw "INFO: Successfully launched editor for technology file."
    }
}
proc add_cell_view_from_gui {} {
    global selected_library
    if {$selected_library == ""} {
        show_message "Warning" "Please select a library first."
        return
    }
    create_dialog "New Cell View (Step 1/2)" "Enter new CELL name:" "finish_add_cell_view_step1"
}
proc finish_add_cell_view_step1 {} {
    global micromagic_dialog_result selected_library selected_cell designs_base_path
    set cellname [string trim $micromagic_dialog_result]
    if {[winfo exists .dialog]} { destroy .dialog }
    if {$cellname == ""} { return }
    global cell_views designs_base_path
    if {[info exists cell_views($selected_library,$cellname)]} {
        tk_messageBox -icon error -message "Cell '$cellname' already exists in library '$selected_library'."
        return
    }
    file mkdir [file join $designs_base_path $selected_library $cellname]
    set cell_views($selected_library,$cellname) ""
    save_data_to_file
    update_cell_listbox $selected_library
    set selected_cell $cellname
    create_dialog "New Cell View (Step 2/2)" "Enter new VIEW name for cell '$cellname':" "finish_add_view"
}
proc add_category_from_gui {} {
    show_message "Info: What is a Category?" "In Cadence, a Category is a logical folder used to group similar cells within a library (e.g., 'amplifiers', 'mixers').
This feature is not yet implemented, but the menu item is here for similarity."
}
proc open_shell_window {} {
    if {[catch {exec gnome-terminal &} msg]} {
        catch {exec xterm &}
    }
}
proc verify_and_clean_db {} {
    global designs_base_path libraries cell_views

    set items_changed 0
    set libs_to_remove {}
    set cells_to_remove {}
    
    foreach lib [array names libraries] {
        set lib_path $libraries($lib) 
        if {![file isdirectory $lib_path]} {
            lappend libs_to_remove $lib
            set items_changed 1
        }
    }
    foreach lib $libs_to_remove {
        unset libraries($lib)
    }

    foreach key [array names cell_views] {
        set lib [lindex [split $key ","] 0]
        set cell [lindex [split $key ","] 1]
        
        if {[lsearch -exact $libs_to_remove $lib] != -1} {
            lappend cells_to_remove $key
            continue
        }

        set current_views $cell_views($key)
        set verified_views {}
        foreach view $current_views {
            set ext ""
            switch -glob [string tolower $view] {
                "schematic" - "sym" { set ext ".sue" }
                "layout" - "lay"    { set ext ".max" }
                default             { set ext ".$view" }
            }
            set lib_path $libraries($lib)
            set file_path [file join $lib_path "$cell$ext"]
            
            if {[file exists $file_path]} {
                lappend verified_views $view
            }
        }
        
        if {[llength $verified_views] < [llength $current_views]} {
            set items_changed 1
            if {[llength $verified_views] == 0} {
                lappend cells_to_remove $key
            } else {
                set cell_views($key) $verified_views
            }
        }
    }
    
    foreach cell_key $cells_to_remove {
        unset cell_views($cell_key)
    }

    if {$items_changed} {
        save_data_to_file
    }
}
# ====================================================
# ** Tech Selection Dialog for Layouts **
# ====================================================
# STEP 1: This new procedure performs the actual file creation
proc _finish_layout_creation {d lib cell viewname} {
    global available_techs cell_views designs_base_path

    set sel_idx [$d.lb curselection]
    if {$sel_idx == ""} {
        tk_messageBox -icon warning -message "Please select a technology."
        return
    }
    set selected_tech [$d.lb get $sel_idx]
    destroy $d

    # --- File creation logic ---
    set ext ".max"
    set filepath [file join $designs_base_path $lib "$cell$ext"]

    if {[catch {open $filepath w} f]} {
        tk_messageBox -icon error -message "Could not create view file:\n$filepath"
        return
    }
    puts $f "max 3"
    puts $f "tech $selected_tech"
    puts $f "resolution 0.001\n"
    puts $f "CELL $cell $lib\n"
    puts $f "  SECTION RECTS {\n  } SECTION RECTS\n"
    puts $f "ENDCELL"
    close $f
    # --- End of file creation logic ---

    lappend cell_views($lib,$cell) $viewname
    log_to_ciw "Layout view '$viewname' for cell '$lib/$cell' created with tech '$selected_tech'."
    save_data_to_file
    update_view_listbox $lib $cell
}

# STEP 2: This procedure now only creates the dialog window
proc create_tech_choice_dialog {lib cell viewname} {
    global available_techs

    set d .tech_choice
    if {[winfo exists $d]} { destroy $d }
    toplevel $d
    wm title $d "Select Technology"
    wm transient $d .

    label $d.l -text "Select technology for layout '$cell/$viewname':"
    listbox $d.lb -height [llength $available_techs]
    foreach tech $available_techs {
        $d.lb insert end $tech
    }
    $d.lb selection set 0

    pack $d.l $d.lb -pady 10 -padx 10

    # The OK button now calls the new procedure with the correct variables
    button $d.ok -text "Create Layout" -command [list _finish_layout_creation $d $lib $cell $viewname]
    pack $d.ok -pady 5
    grab $d
    focus $d.lb
}


# ** GUI Layout **
# ====================================================
frame .mainFrame -bg "#f0f0f0"
pack .mainFrame -fill both -expand 1
frame .mainFrame.libFrame -borderwidth 2 -relief groove
label .mainFrame.libFrame.label -text "Libraries"
scrollbar .mainFrame.libFrame.vscroll -command {.mainFrame.libFrame.libList yview}
listbox .mainFrame.libFrame.libList -yscrollcommand {.mainFrame.libFrame.vscroll set} -width 25
pack .mainFrame.libFrame.label -side top -fill x -pady 2
pack .mainFrame.libFrame.vscroll -side right -fill y
pack .mainFrame.libFrame.libList -side left -fill both -expand 1
pack .mainFrame.libFrame -side left -fill both -expand 1 -padx 5 -pady 5
frame .mainFrame.cellFrame -borderwidth 2 -relief groove
label .mainFrame.cellFrame.label -text "Cells"
scrollbar .mainFrame.cellFrame.vscroll -command {.mainFrame.cellFrame.cellList yview}
listbox .mainFrame.cellFrame.cellList -yscrollcommand {.mainFrame.cellFrame.vscroll set} -width 25
pack .mainFrame.cellFrame.label -side top -fill x -pady 2
pack .mainFrame.cellFrame.vscroll -side right -fill y
pack .mainFrame.cellFrame.cellList -side left -fill both -expand 1
pack .mainFrame.cellFrame -side left -fill both -expand 1 -padx 5 -pady 5
frame .mainFrame.viewFrame -borderwidth 2 -relief groove
label .mainFrame.viewFrame.label -text "Views"
scrollbar .mainFrame.viewFrame.vscroll -command {.mainFrame.viewFrame.viewList yview}
listbox .mainFrame.viewFrame.viewList -yscrollcommand {.mainFrame.viewFrame.vscroll set} -width 25
pack .mainFrame.viewFrame.label -side top -fill x -pady 2
pack .mainFrame.viewFrame.vscroll -side right -fill y
pack .mainFrame.viewFrame.viewList -side left -fill both -expand 1
pack .mainFrame.viewFrame -side left -fill both -expand 1 -padx 5 -pady 5
# ====================================================
# ** Bindings and Menu (Revised Structure) **
# ====================================================
bind .mainFrame.libFrame.libList <Double-1> { on_library_select }
bind .mainFrame.cellFrame.cellList <Double-1> { on_cell_select }
bind .mainFrame.viewFrame.viewList <Double-1> { on_view_open }
bind .mainFrame.libFrame.libList <<ListboxSelect>> { on_library_select }
bind .mainFrame.cellFrame.cellList <<ListboxSelect>> { on_cell_select }
bind .mainFrame.viewFrame.viewList <<ListboxSelect>> { on_view_open }
menu .menubar
. configure -menu .menubar
# --- File Menu ---
menu .menubar.file
.menubar add cascade -label "File" -menu .menubar.file -underline 0
.menubar.file add command -label "Open..." -command {open_from_gui}
.menubar.file add separator
.menubar.file add command -label "Open Shell Window" -command {open_shell_window}
.menubar.file add separator
.menubar.file add command -label "Exit" -command {exit}
# --- Edit Menu ---
menu .menubar.edit
.menubar add cascade -label "Edit" -menu .menubar.edit -underline 0
# New Submenu
menu .menubar.edit.new -tearoff 0
.menubar.edit.new add command -label "Library..." -command {create_dialog "New Library" "Enter library name:" finish_add_library}
.menubar.edit.new add command -label "Cell..." -command {add_cell_from_gui}
.menubar.edit.new add command -label "View..." -command {add_view_from_gui}
.menubar.edit.new add command -label "Category..." -command {add_category_from_gui}
.menubar.edit add cascade -label "New" -menu .menubar.edit.new -underline 0
# Delete Submenu
menu .menubar.edit.delete -tearoff 0
.menubar.edit.delete add command -label "Library" -command {delete_library_from_gui}
.menubar.edit.delete add command -label "Cell" -command {delete_cell_from_gui}
.menubar.edit.delete add command -label "View" -command {delete_view_from_gui}
.menubar.edit add cascade -label "Delete" -menu .menubar.edit.delete -underline 0
# Rename Submenu
menu .menubar.edit.rename -tearoff 0
.menubar.edit.rename add command -label "Library..." -command {rename_library_gui}
.menubar.edit.rename add command -label "Cell..." -command {rename_cell_gui}
.menubar.edit.rename add command -label "View..." -command {rename_view_gui}
.menubar.edit add cascade -label "Rename" -menu .menubar.edit.rename -underline 0
# --- View Menu ---
menu .menubar.view
.menubar add cascade -label "View" -menu .menubar.view -underline 0
.menubar.view add command -label "Refresh" -command { load_data_from_file; verify_and_clean_db; update_library_listbox; update_cell_listbox ""; update_view_listbox "" "" }
.menubar.view add separator
menu .menubar.view.filter -tearoff 0
.menubar.view.filter add command -label "Libraries..." -command {filter_libraries}
.menubar.view.filter add command -label "Cells..." -command {filter_cells}
.menubar.view.filter add command -label "Views..." -command {filter_views}
.menubar.view add cascade -label "Filter" -menu .menubar.view.filter -underline 0
# --- Design Manager Menu ---
menu .menubar.dm
.menubar add cascade -label "Design Manager" -menu .menubar.dm -underline 0
.menubar.dm add command -label "Copy Cell..." -command {copy_cell_from_gui}
.menubar.dm add separator
.menubar.dm add command -label "Check Out..." -command {check_out_gui}
.menubar.dm add command -label "Check In..." -command {check_in_gui}
# --- Help Menu ---
menu .menubar.help
.menubar add cascade -label "Help" -menu .menubar.help -underline 0
.menubar.help add command -label "About..." -command { show_message "About" "Micromagic Library Manager v8.5" }
# ====================================================
# ** Initialization **
# ====================================================
if {![file isdirectory $designs_base_path]} {
    if {[catch {file mkdir $designs_base_path} err]} {
        tk_messageBox -icon error -title "Fatal Error" -message "Could not create the base design directory:\n$designs_base_path\n\nReason: $err"
        exit
    }
}
initialize_all_libraries
load_data_from_file
foreach {libname libpath} [array get libraries] {
    scan_library_for_cells $libname $libpath
}
update_library_listbox
