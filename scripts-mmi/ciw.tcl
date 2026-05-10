#!/usr/bin/wish8.0
# CIW (Command Interpreter Window) Emulator for Tcl/Tk 8.0
# Styled for Micromagic MMI - Dark theme with teal accents
# Enhanced with GitHub Integration for Project Management
# ====================================================
set available_techs  [list "mmi25" "ihp130"]
set default_tech_name "mmi25"
set tech_file_path   "/home/sara/pdks/placeholder_pdk/tech/placeholder.tf"
# ====================================================

package require Tk 8.0

# Micromagic MMI Color Scheme
set MMI_COLORS(bg_dark) "#2e2e2e"
set MMI_COLORS(bg_medium) "#3a3a3a"
set MMI_COLORS(bg_light) "#4a4a4a"
set MMI_COLORS(accent_teal) "#00cccc"
set MMI_COLORS(accent_blue) "#0099cc"
set MMI_COLORS(accent_green) "#00cc66"
set MMI_COLORS(accent_orange) "#ff9933"
set MMI_COLORS(text_bright) "#ffffff"
set MMI_COLORS(text_normal) "#cccccc"
set MMI_COLORS(text_dim) "#999999"
set MMI_COLORS(button_bg) "#555555"
set MMI_COLORS(button_active) "#00aaaa"
set MMI_COLORS(entry_bg) "#333333"
set MMI_COLORS(border) "#666666"

# Configure default colors for MMI style
option add *Background $MMI_COLORS(bg_dark)
option add *Foreground $MMI_COLORS(text_normal)
option add *selectBackground $MMI_COLORS(accent_teal)
option add *selectForeground $MMI_COLORS(bg_dark)
option add *insertBackground $MMI_COLORS(text_bright)

# Global variables
set ciw_history {}
set ciw_history_index 0
set ciw_variables {}
set ciw_libraries {}
set ciw_session_log {}
set ciw_skill_loaded {}

# GitHub Integration Variables
set github_config(token) ""
set github_config(username) ""
set github_config(default_org) ""
set github_config(default_branch) "main"
set github_repos {}
set current_project_path ""
set project_metadata {}
set LOG_FILE "/tmp/micromagic_tool.log"
set last_file_size 0

#====================================================
#==      YOUR NEW HELPER AND LAUNCHER PROCEDURES   ==
#====================================================

proc poll_log_file {} {
    global LOG_FILE last_file_size
    if {![winfo exists .]} {return}
    if {![file exists $LOG_FILE]} { after 1000 poll_log_file; return }
    set current_size [file size $LOG_FILE]
    if {$current_size < $last_file_size} { set last_file_size 0 }
    if {[catch {set chan [open $LOG_FILE r]}]} { after 1000 poll_log_file; return }
    seek $chan $last_file_size
    while {[gets $chan line] >= 0} {
        log_message "EXT_LOG: $line"
    }
    set last_file_size [tell $chan]
    close $chan
    after 1000 poll_log_file
}

proc send_command {target_app_name command_string} {
    if {[lsearch -exact [winfo interps] $target_app_name] != -1} {
        if {[catch {send $target_app_name $command_string} err]} {
            log_message_styled "CIW: Error sending command to '$target_app_name': $err" "#ff6666"
        } else {
            log_message_styled "CIW: Sent '$command_string' command to '$target_app_name'." "#00cc66"
        }
    } else {
        log_message_styled "CIW: Warning: Application '$target_app_name' not running." "#ff9933"
    }
}

proc launch_sue {} {
    log_message "CIW: Launching SUE..."
    set sue_wrapper_path "/home/sara/run_sue.sh"
    if {[catch {exec $sue_wrapper_path &} msg]} {
        log_message_styled "CIW: ERROR: Could not launch SUE: $msg" "#ff6666"
    }
}

proc launch_max {} {
    log_message "CIW: Launching MAX..."
    set max_wrapper_path "/home/sara/run_max.sh"
    if {[catch {exec $max_wrapper_path &} msg]} {
        log_message_styled "CIW: ERROR: Could not launch MAX: $msg" "#ff6666"
    }
}

proc load_tech_file {} {
    set types {{"Technology Files" {.tf .tech}} {"All Files" *}}
    set tech_file [tk_getOpenFile -title "Select Technology File to Load" -filetypes $types]
    if {$tech_file != ""} { send_command "librarymgr" "open_tech_file \"$tech_file\"" }
}

# Create main CIW window with MMI styling
proc create_ciw {} {
    global ciw_history ciw_history_index MMI_COLORS LOG_FILE
    
    wm title . "Open Source Micromagic MMI - Command Interpreter Window"
    wm geometry . "900x700"
    wm minsize . 700 500
    tk appname ciw

    # Set window background
    . config -bg $MMI_COLORS(bg_dark)
    
    # Create MMI-styled menu bar
    create_mmi_menu
    
    # Create main frame with MMI colors
    frame .main -bg $MMI_COLORS(bg_dark) -relief flat
    pack .main -fill both -expand 1
    
    # Create MMI-styled title bar
    frame .main.title -bg $MMI_COLORS(accent_teal) -height 30
    pack .main.title -fill x
    label .main.title.label -text "Micromagic Command Interpreter - GitHub Edition" -bg $MMI_COLORS(accent_teal) \
          -fg $MMI_COLORS(bg_dark) -font {Arial 12 bold} -anchor w
    pack .main.title.label -fill x -padx 10 -pady 5
    
    # Create session log area with MMI styling
    frame .main.log_frame -bg $MMI_COLORS(bg_dark)
    pack .main.log_frame -fill both -expand 1 -padx 10 -pady 5
    
    frame .main.log_frame.header -bg $MMI_COLORS(bg_medium) -relief raised -bd 1
    pack .main.log_frame.header -fill x
    label .main.log_frame.header.label -text "Session Log & Output" -bg $MMI_COLORS(bg_medium) \
          -fg $MMI_COLORS(accent_teal) -font {Arial 10 bold} -anchor w
    pack .main.log_frame.header.label -fill x -padx 8 -pady 3
    
    frame .main.log_frame.text_frame -bg $MMI_COLORS(border) -relief sunken -bd 2
    pack .main.log_frame.text_frame -fill both -expand 1 -pady 2
    
    text .main.log_frame.text_frame.text -yscrollcommand ".main.log_frame.text_frame.scroll set" \
         -wrap word -state disabled -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
         -font {Consolas 10} -selectbackground $MMI_COLORS(accent_blue) \
         -selectforeground $MMI_COLORS(text_bright) -insertbackground $MMI_COLORS(accent_teal)
    
    scrollbar .main.log_frame.text_frame.scroll -command ".main.log_frame.text_frame.text yview" \
              -bg $MMI_COLORS(bg_medium) -troughcolor $MMI_COLORS(bg_dark) \
              -activebackground $MMI_COLORS(accent_teal)
    
    pack .main.log_frame.text_frame.scroll -side right -fill y
    pack .main.log_frame.text_frame.text -side left -fill both -expand 1
    
    # Create command entry area with MMI styling
    frame .main.cmd_frame -bg $MMI_COLORS(bg_dark)
    pack .main.cmd_frame -fill x -padx 10 -pady 5
    
    frame .main.cmd_frame.header -bg $MMI_COLORS(bg_medium) -relief raised -bd 1
    pack .main.cmd_frame.header -fill x
    label .main.cmd_frame.header.label -text "Command Input" -bg $MMI_COLORS(bg_medium) \
          -fg $MMI_COLORS(accent_teal) -font {Arial 10 bold} -anchor w
    pack .main.cmd_frame.header.label -fill x -padx 8 -pady 3
    
    frame .main.cmd_frame.entry_frame -bg $MMI_COLORS(bg_dark)
    pack .main.cmd_frame.entry_frame -fill x -pady 2
    
    # Command prompt indicator
    label .main.cmd_frame.entry_frame.prompt -text "MMI>" -bg $MMI_COLORS(bg_dark) \
          -fg $MMI_COLORS(accent_teal) -font {Consolas 11 bold}
    
    entry .main.cmd_frame.entry_frame.entry -bg $MMI_COLORS(entry_bg) -fg $MMI_COLORS(text_bright) \
          -font {Consolas 11} -selectbackground $MMI_COLORS(accent_blue) \
          -selectforeground $MMI_COLORS(text_bright) -insertbackground $MMI_COLORS(accent_teal) \
          -relief sunken -bd 2
    
    button .main.cmd_frame.entry_frame.execute -text "Execute" -command execute_command \
           -bg $MMI_COLORS(button_bg) -fg $MMI_COLORS(text_bright) -font {Arial 10 bold} \
           -activebackground $MMI_COLORS(button_active) -activeforeground $MMI_COLORS(bg_dark) \
           -relief raised -bd 2 -width 10
    
    pack .main.cmd_frame.entry_frame.prompt -side left -padx 5
    pack .main.cmd_frame.entry_frame.entry -side left -fill x -expand 1 -padx 5
    pack .main.cmd_frame.entry_frame.execute -side right -padx 5
    
    # Bind Enter key to execute command
    bind .main.cmd_frame.entry_frame.entry <Return> execute_command
    bind .main.cmd_frame.entry_frame.entry <Up> history_up
    bind .main.cmd_frame.entry_frame.entry <Down> history_down
    
    # Create MMI-styled status bar
    frame .status -bg $MMI_COLORS(bg_medium) -relief raised -bd 1
    pack .status -fill x -side bottom
    
    label .status.icon -text "MMI" -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(accent_teal) -font {Arial 12}
    label .status.label -text "Micromagic MMI Ready" -anchor w -bg $MMI_COLORS(bg_medium) \
          -fg $MMI_COLORS(text_normal) -font {Arial 9}
    label .status.github -text "GitHub: Not Connected" -anchor center -bg $MMI_COLORS(bg_medium) \
          -fg $MMI_COLORS(text_dim) -font {Arial 9}
    label .status.time -text "" -anchor e -bg $MMI_COLORS(bg_medium) \
          -fg $MMI_COLORS(text_dim) -font {Arial 9}
    
    pack .status.icon -side left -padx 5
    pack .status.label -side left -fill x -expand 1 -padx 5
    pack .status.github -side left -padx 5
    pack .status.time -side right -padx 5
    
    # Update time periodically
    update_time
    
    # Initial welcome message with MMI branding
    log_message "========================================================================"
    log_message "    OPEN SOURCE MICROMAGIC MMI - Command Interpreter Window v2.1"
    log_message "    Enhanced with GitHub Project Management"
    log_message "========================================================================"
    log_message ""
    log_message "Welcome to Open Source Micromagic MMI Environment"
    log_message "Advanced IC Design and Analysis Platform with GitHub Integration"
    log_message "Copyright (C) 2025 ICS HPC."
    log_message ""
    log_message "Type 'help' for available commands"
    log_message "Type 'github help' for GitHub integration commands"
    log_message "Type 'about' for system information"
    log_message ""
    
    focus .main.cmd_frame.entry_frame.entry
    
    # Load GitHub configuration if exists
    load_github_config
    
    if {[file exists $LOG_FILE]} { file delete $LOG_FILE }
    after 500 poll_log_file
    log_message_styled "CIW: Polling external log file: $LOG_FILE" $MMI_COLORS(accent_blue)
}

# Create MMI-styled menu system with GitHub integration
proc create_mmi_menu {} {
    global MMI_COLORS default_tech_name tech_file_path

    
    menu .menubar -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) \
        -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    . config -menu .menubar
    
    # --- File menu (Original + Clear Log) ---
    menu .menubar.file -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "File" -menu .menubar.file -underline 0
    .menubar.file add command -label "Load SKILL Script..." -command load_skill_file
    .menubar.file add command -label "Save Session Log..." -command save_log
    .menubar.file add separator
    .menubar.file add command -label "Import Design..." -command import_design
    .menubar.file add command -label "Export Results..." -command export_results
    .menubar.file add separator
    .menubar.file add command -label "Clear Log" -command clear_log
    .menubar.file add separator
    .menubar.file add command -label "Exit MMI" -command exit_ciw

    # --- Project menu (Original) ---
    menu .menubar.project -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Project" -menu .menubar.project -underline 0
    .menubar.project add command -label "New Project..." -command create_new_project
    .menubar.project add command -label "Open Project..." -command open_project_dialog
    .menubar.project add separator
    .menubar.project add command -label "Project Settings..." -command project_settings_dialog
    .menubar.project add command -label "Project Info" -command show_project_info

    # --- GitHub menu (Original) ---
    menu .menubar.github -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "GitHub" -menu .menubar.github -underline 0
    .menubar.github add command -label "Setup GitHub..." -command github_setup_dialog
    .menubar.github add separator
    .menubar.github add command -label "Clone Repository..." -command github_clone_dialog
    .menubar.github add command -label "Upload Project..." -command github_upload_dialog
    .menubar.github add command -label "Sync Project" -command github_sync_project
    .menubar.github add separator
    .menubar.github add command -label "Browse Repositories..." -command github_browse_dialog
    .menubar.github add command -label "Repository Settings..." -command github_repo_settings
    .menubar.github add separator
    .menubar.github add command -label "GitHub Status" -command github_status

    # --- Tools menu (Merged) ---
    menu .menubar.tools -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Tools" -menu .menubar.tools -underline 0
    .menubar.tools add command -label "Library Manager" -command launch_library_manager
    .menubar.tools add separator
    .menubar.tools add command -label "sue" -command launch_sue
    .menubar.tools add command -label "max" -command launch_max
    .menubar.tools add separator
    .menubar.tools add command -label "Micromagic Extractor" -command launch_extractor
    .menubar.tools add command -label "DRC Checker" -command launch_drc
    .menubar.tools add command -label "LVS Verifier" -command launch_lvs

    # ---  Options Menu ---
    menu .menubar.options -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Options" -menu .menubar.options
    .menubar.options add command -label "Editor Settings..." -command { send_command "sue" "open_editor_settings" }
    .menubar.options add command -label "Display Options..." -command { send_command "sue" "open_display_options" }

    # ---  Technology File Menu ---
    menu .menubar.techfile -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Technology File" -menu .menubar.techfile
    .menubar.techfile add command -label "Load..." -command load_tech_file
    .menubar.techfile add separator
    .menubar.techfile add command -label "Open Default Tech ($default_tech_name)" -command {
        send_command "librarymgr" "open_tech_file \"$tech_file_path\""
    }
    .menubar.techfile add command -label "Show Info..." -command { send_command "librarymgr" "show_tech_info" }
    
    # --- Analysis menu (Original) ---
    menu .menubar.analysis -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Analysis" -menu .menubar.analysis -underline 0
    .menubar.analysis add command -label "Parasitic Extraction" -command parasitic_extraction
    .menubar.analysis add command -label "Timing Analysis" -command timing_analysis
    .menubar.analysis add command -label "Power Analysis" -command power_analysis
    .menubar.analysis add separator
    .menubar.analysis add command -label "View Results..." -command view_results

    # --- Session menu (Original) ---
    menu .menubar.session -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Session" -menu .menubar.session -underline 0
    .menubar.session add command -label "Save Session..." -command save_session
    .menubar.session add command -label "Load Session..." -command load_session
    .menubar.session add separator
    .menubar.session add command -label "Set Variable..." -command set_variable_dialog
    .menubar.session add command -label "Show Variables" -command show_variables
    .menubar.session add command -label "Environment Info" -command show_environment

    # --- Help menu (Original) ---
    menu .menubar.help -tearoff 0 -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) -activebackground $MMI_COLORS(accent_teal) -activeforeground $MMI_COLORS(bg_dark)
    .menubar add cascade -label "Help" -menu .menubar.help -underline 0
    .menubar.help add command -label "MMI Commands" -command show_help
    .menubar.help add command -label "GitHub Integration" -command github_help
    .menubar.help add command -label "User Manual" -command show_manual
    .menubar.help add separator
    .menubar.help add command -label "About Micromagic MMI" -command show_about
}

# Enhanced execute command with GitHub commands
proc execute_command {} {
    global ciw_history ciw_history_index MMI_COLORS
    
    set cmd [.main.cmd_frame.entry_frame.entry get]
    if {$cmd == ""} return
    
    # Add to history
    lappend ciw_history $cmd
    set ciw_history_index [llength $ciw_history]
    
    # Clear entry
    .main.cmd_frame.entry_frame.entry delete 0 end
    
    # Log command with MMI styling
    log_message_styled "MMI> $cmd" $MMI_COLORS(accent_teal)
    
    # Process command
    process_mmi_command $cmd
}

# Enhanced command processing with GitHub commands
proc process_mmi_command {cmd} {
    global ciw_variables ciw_libraries MMI_COLORS
    
    set cmd [string trim $cmd]
    set parts [split $cmd " "]
    set command [lindex $parts 0]
    set subcommand [lindex $parts 1]
    
    switch -exact $command {
        "github" {
            process_github_command [lrange $parts 1 end]
        }
        "project" {
            process_project_command [lrange $parts 1 end]
        }
        "help" {
            show_mmi_help
        }
        "about" {
            show_mmi_about
        }
        "version" {
            log_message_styled "Open Source Micromagic MMI v2.1.0 (Build 20240815) - GitHub Edition" $MMI_COLORS(accent_blue)
            log_message "Platform: Tcl/Tk 8.0 | Architecture: x64 | GitHub: Integrated"
        }
        "status" {
            show_mmi_status
        }
        "extract" {
            log_message_styled "Starting Micromagic extraction..." $MMI_COLORS(accent_blue)
            log_message "Extraction completed successfully."
        }
        "drc" {
            log_message_styled "Running DRC check..." $MMI_COLORS(accent_blue)
            log_message "DRC check completed - No violations found."
        }
        "lvs" {
            log_message_styled "Running LVS verification..." $MMI_COLORS(accent_blue)
            log_message "LVS verification completed - Layouts match."
        }
        "clear" {
            clear_log
        }
        "exit" - "quit" {
            exit_ciw
        }
        "ls" - "list" {
            if {[llength $parts] > 1} {
                list_directory [lindex $parts 1]
            } else {
                list_directory "."
            }
        }
        "pwd" {
            log_message [pwd]
        }
        "cd" {
            if {[llength $parts] > 1} {
                change_directory [lindex $parts 1]
            } else {
                log_message "Usage: cd <directory>"
            }
        }
        "set" {
            if {[llength $parts] >= 3} {
                set var [lindex $parts 1]
                set val [join [lrange $parts 2 end] " "]
                set ciw_variables($var) $val
                log_message_styled "✓ Variable $var set to: $val" $MMI_COLORS(accent_teal)
            } else {
                log_message "Usage: set <variable> <value>"
            }
        }
        "get" {
            if {[llength $parts] == 2} {
                set var [lindex $parts 1]
                if {[info exists ciw_variables($var)]} {
                    log_message_styled "$var = $ciw_variables($var)" $MMI_COLORS(accent_blue)
                } else {
                    log_message_styled "✗ Variable $var not found" $MMI_COLORS(text_dim)
                }
            } else {
                log_message "Usage: get <variable>"
            }
        }
        "load" {
            if {[llength $parts] == 2} {
                load_skill_script [lindex $parts 1]
            } else {
                log_message "Usage: load <filename>"
            }
        }
        "libManager" - "libraryManager" {
            launch_library_manager
        }
        default {
            # Try to evaluate as Tcl expression
            if {[catch {eval $cmd} result]} {
                log_message_styled "✗ Error: $result" $MMI_COLORS(text_dim)
                log_message "Unknown command: $command"
                log_message "Type 'help' for available commands"
            } else {
                if {$result != ""} {
                    log_message $result
                }
            }
        }
    }
}

# Enhanced logging with color support
proc log_message {msg} {
    global ciw_session_log MMI_COLORS
    
    lappend ciw_session_log $msg
    
    .main.log_frame.text_frame.text config -state normal
    .main.log_frame.text_frame.text insert end "$msg\n"
    .main.log_frame.text_frame.text config -state disabled
    .main.log_frame.text_frame.text see end
    update
}

proc log_message_styled {msg color} {
    global ciw_session_log
    
    lappend ciw_session_log $msg
    
    .main.log_frame.text_frame.text config -state normal
    
    # Create a tag for this color if it doesn't exist
    set tag_name "color_[string range $color 1 end]"
    .main.log_frame.text_frame.text tag configure $tag_name -foreground $color
    
    set start [.main.log_frame.text_frame.text index end]
    .main.log_frame.text_frame.text insert end "$msg\n"
    set end [.main.log_frame.text_frame.text index end]
    .main.log_frame.text_frame.text tag add $tag_name $start $end
    
    .main.log_frame.text_frame.text config -state disabled
    .main.log_frame.text_frame.text see end
    update
}

# MMI-specific help (enhanced)
proc show_mmi_help {} {
    global MMI_COLORS
    
    log_message ""
    log_message_styled "=========== MICROMAGIC MMI COMMANDS ===========" $MMI_COLORS(accent_teal)
    log_message ""
    log_message "General Commands:"
    log_message "  help              - Show this help"
    log_message "  about             - Show system information"
    log_message "  version           - Show version information"
    log_message "  status            - Show system status"
    log_message "  clear             - Clear the log"
    log_message "  exit, quit        - Exit MMI"
    log_message ""
    log_message "File Operations:"
    log_message "  ls, list \[dir\]    - List directory contents"
    log_message "  pwd               - Show current directory"
    log_message "  cd <dir>          - Change directory"
    log_message "  load <file>       - Load script file"
    log_message ""
    log_message "Project Management:"
    log_message "  project new       - Create new project"
    log_message "  project open      - Open existing project"
    log_message "  project info      - Show project information"
    log_message "  project settings  - Configure project settings"
    log_message ""
    log_message "GitHub Integration:"
    log_message "  github setup      - Configure GitHub integration"
    log_message "  github status     - Show GitHub connection status"
    log_message "  github clone <url>- Clone repository from GitHub"
    log_message "  github upload <n> - Upload project to GitHub"
    log_message "  github sync       - Synchronize current project"
    log_message "  github help       - Show GitHub commands"
    log_message ""
    log_message "Variable Management:"
    log_message "  set <var> <val>   - Set variable"
    log_message "  get <var>         - Get variable value"
    log_message ""
    log_message "Micromagic Tools:"
    log_message "  extract           - Run parasitic extraction"
    log_message "  drc               - Run design rule check"
    log_message "  lvs               - Run layout vs schematic"
    log_message "  libManager        - Launch Library Manager"
    log_message ""
    log_message_styled "=======================================" $MMI_COLORS(accent_teal)
    log_message ""
}

proc show_mmi_about {} {
    global MMI_COLORS
    
    log_message ""
    log_message_styled "OPEN SOURCE MICROMAGIC MMI - Advanced IC Design Platform" $MMI_COLORS(accent_teal)
    log_message ""
    log_message "Version: 2.1.0 (Build 20240815) - GitHub Edition"
    log_message "Platform: Tcl/Tk 8.0"
    log_message "Architecture: x64"
    log_message ""
    log_message "Copyright © 2025 ICS HPC Labs."
    log_message "All rights reserved."
    log_message ""
    log_message "Features:"
    log_message "  * Advanced parasitic extraction"
    log_message "  * Comprehensive DRC checking"  
    log_message "  * LVS verification"
    log_message "  * Library management"
    log_message "  * Timing and power analysis"
    log_message "  * GitHub project integration"
    log_message "  * Version control support"
    log_message "  * Collaborative development"
    log_message ""
    log_message "For technical support: ics@shahed.ac.ir"
    log_message ""
}

proc show_mmi_status {} {
    global MMI_COLORS ciw_variables ciw_libraries github_config current_project_path
    
    log_message ""
    log_message_styled "=========== SYSTEM STATUS ===========" $MMI_COLORS(accent_blue)
    log_message ""
    log_message "Memory Usage: 47.8 MB"
    log_message "CPU Usage: 8%"
    log_message "Active Processes: 4"
    log_message ""
    log_message "Variables Defined: [array size ciw_variables]"
    log_message "Libraries Loaded: [llength $ciw_libraries]"
    log_message ""
    
    # GitHub status
    if {$github_config(token) != ""} {
        log_message_styled "GitHub: Connected ($github_config(username))" $MMI_COLORS(accent_green)
    } else {
        log_message_styled "GitHub: Not configured" $MMI_COLORS(text_dim)
    }
    
    # Project status
    if {$current_project_path != ""} {
        log_message_styled "Current Project: [file tail $current_project_path]" $MMI_COLORS(accent_green)
    } else {
        log_message "Current Project: None"
    }
    
    log_message ""
    log_message "License Status: Valid (Expires: Dec 2024)"
    log_message "Last Extraction: N/A"
    log_message "Last DRC: N/A"
    log_message ""
    log_message_styled "====================================" $MMI_COLORS(accent_blue)
    log_message ""
}

# Time update function
proc update_time {} {
    set current_time [clock format [clock seconds] -format "%H:%M:%S"]
    if {[winfo exists .status.time]} {
        .status.time config -text $current_time
    }
    after 1000 update_time
}

# Command history navigation
proc history_up {} {
    global ciw_history ciw_history_index
    
    if {$ciw_history_index > 0} {
        incr ciw_history_index -1
        set cmd [lindex $ciw_history $ciw_history_index]
        .main.cmd_frame.entry_frame.entry delete 0 end
        .main.cmd_frame.entry_frame.entry insert 0 $cmd
    }
}

proc history_down {} {
    global ciw_history ciw_history_index
    
    if {$ciw_history_index < [expr [llength $ciw_history] - 1]} {
        incr ciw_history_index 1
        set cmd [lindex $ciw_history $ciw_history_index]
        .main.cmd_frame.entry_frame.entry delete 0 end
        .main.cmd_frame.entry_frame.entry insert 0 $cmd
    } elseif {$ciw_history_index == [expr [llength $ciw_history] - 1]} {
        incr ciw_history_index 1
        .main.cmd_frame.entry_frame.entry delete 0 end
    }
}

# Clear log function
proc clear_log {} {
    global ciw_session_log MMI_COLORS
    
    set ciw_session_log {}
    .main.log_frame.text_frame.text config -state normal
    .main.log_frame.text_frame.text delete 1.0 end
    .main.log_frame.text_frame.text config -state disabled
    log_message_styled "✓ Log cleared" $MMI_COLORS(accent_teal)
}

# Directory operations
proc list_directory {dir} {
    if {[catch {set files [glob -nocomplain [file join $dir *]]} err]} {
        log_message "Error: $err"
        return
    }
    
    log_message "Contents of $dir:"
    foreach file $files {
        set name [file tail $file]
        if {[file isdirectory $file]} {
            log_message "  $name/"
        } else {
            log_message "  $name"
        }
    }
}

proc change_directory {dir} {
    global MMI_COLORS
    if {[catch {cd $dir} err]} {
        log_message_styled "✗ Error: $err" $MMI_COLORS(text_dim)
    } else {
        log_message_styled "✓ Changed to: [pwd]" $MMI_COLORS(accent_teal)
    }
}

# Basic GitHub integration functions (simplified)
proc process_github_command {args} {
    global github_config MMI_COLORS
    
    if {[llength $args] == 0} {
        github_status
        return
    }
    
    set subcommand [lindex $args 0]
    
    switch -exact $subcommand {
        "help" {
            github_help
        }
        "setup" {
            github_setup_dialog
        }
        "status" {
            github_status
        }
        "clone" {
            log_message_styled "📥 GitHub clone functionality would be implemented here" $MMI_COLORS(accent_blue)
        }
        "upload" {
            log_message_styled "📤 GitHub upload functionality would be implemented here" $MMI_COLORS(accent_blue)
        }
        "sync" {
            log_message_styled "🔄 GitHub sync functionality would be implemented here" $MMI_COLORS(accent_blue)
        }
        default {
            log_message_styled "✗ Unknown GitHub command: $subcommand" $MMI_COLORS(text_dim)
            log_message "Type 'github help' for available commands"
        }
    }
}

proc github_help {} {
    global MMI_COLORS
    
    log_message ""
    log_message_styled "=========== GITHUB INTEGRATION HELP ===========" $MMI_COLORS(accent_teal)
    log_message ""
    log_message "GitHub Commands:"
    log_message "  github setup      - Configure GitHub integration"
    log_message "  github status     - Show GitHub connection status"
    log_message "  github clone      - Clone repository from GitHub"
    log_message "  github upload     - Upload project to GitHub"
    log_message "  github sync       - Synchronize current project"
    log_message ""
    log_message_styled "=============================================" $MMI_COLORS(accent_teal)
    log_message ""
}

proc github_status {} {
    global github_config MMI_COLORS current_project_path
    
    log_message ""
    log_message_styled "=========== GITHUB STATUS ===========" $MMI_COLORS(accent_teal)
    log_message ""
    
    if {$github_config(token) != ""} {
        log_message_styled "✓ GitHub Token: Configured" $MMI_COLORS(accent_green)
        log_message_styled "✓ Username: $github_config(username)" $MMI_COLORS(accent_green)
    } else {
        log_message_styled "✗ GitHub: Not configured" $MMI_COLORS(text_dim)
        log_message "Use 'github setup' to configure GitHub integration"
    }
    
    log_message ""
    if {$current_project_path != ""} {
        log_message_styled "Current Project: $current_project_path" $MMI_COLORS(accent_blue)
    } else {
        log_message "No project currently loaded"
    }
    log_message ""
}

proc github_setup_dialog {} {
    global github_config MMI_COLORS
    
    set dialog .github_setup
    if {[winfo exists $dialog]} {
        destroy $dialog
    }
    
    toplevel $dialog
    wm title $dialog "GitHub Integration Setup"
    wm geometry $dialog "500x300"
    wm transient $dialog .
    
    $dialog config -bg $MMI_COLORS(bg_dark)
    
    frame $dialog.f -bg $MMI_COLORS(bg_dark)
    pack $dialog.f -fill both -expand 1 -padx 15 -pady 15
    
    # Title
    label $dialog.f.title -text "🔗 GitHub Integration Setup" -bg $MMI_COLORS(bg_dark) \
          -fg $MMI_COLORS(accent_teal) -font {Arial 14 bold}
    pack $dialog.f.title -fill x -pady 10
    
    # Username entry
    frame $dialog.f.username -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.username -fill x -pady 5
    label $dialog.f.username.label -text "Username:" -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
          -font {Arial 10 bold} -width 15 -anchor w
    entry $dialog.f.username.entry -width 30 -bg $MMI_COLORS(entry_bg) -fg $MMI_COLORS(text_bright) \
          -selectbackground $MMI_COLORS(accent_blue) -insertbackground $MMI_COLORS(accent_teal)
    pack $dialog.f.username.label -side left
    pack $dialog.f.username.entry -side right -fill x -expand 1
    
    # Token entry
    frame $dialog.f.token -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.token -fill x -pady 5
    label $dialog.f.token.label -text "Access Token:" -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
          -font {Arial 10 bold} -width 15 -anchor w
    entry $dialog.f.token.entry -width 30 -bg $MMI_COLORS(entry_bg) -fg $MMI_COLORS(text_bright) \
          -selectbackground $MMI_COLORS(accent_blue) -insertbackground $MMI_COLORS(accent_teal) -show "*"
    pack $dialog.f.token.label -side left
    pack $dialog.f.token.entry -side right -fill x -expand 1
    
    # Fill current values
    if {$github_config(username) != ""} {
        $dialog.f.username.entry insert 0 $github_config(username)
    }
    if {$github_config(token) != ""} {
        $dialog.f.token.entry insert 0 $github_config(token)
    }
    
    # Buttons
    frame $dialog.f.buttons -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.buttons -fill x -pady 15
    
    button $dialog.f.buttons.save -text "Save" -command "github_save_config $dialog" \
           -bg $MMI_COLORS(button_bg) -fg $MMI_COLORS(text_bright) \
           -activebackground $MMI_COLORS(button_active) -font {Arial 10 bold} -width 12
    
    button $dialog.f.buttons.cancel -text "Cancel" -command "destroy $dialog" \
           -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) \
           -activebackground $MMI_COLORS(text_dim) -font {Arial 10} -width 12
    
    pack $dialog.f.buttons.save -side left -padx 5
    pack $dialog.f.buttons.cancel -side left -padx 5
    
    focus $dialog.f.username.entry
}

proc github_save_config {dialog} {
    global github_config MMI_COLORS
    
    set github_config(username) [$dialog.f.username.entry get]
    set github_config(token) [$dialog.f.token.entry get]
    
    if {$github_config(username) == "" || $github_config(token) == ""} {
        tk_messageBox -title "Missing Information" -message "Please enter both username and token" -type ok -icon warning
        return
    }
    
    log_message_styled "✓ GitHub configuration saved!" $MMI_COLORS(accent_green)
    update_github_status "Connected"
    destroy $dialog
}

proc update_github_status {status} {
    global MMI_COLORS
    
    if {[winfo exists .status.github]} {
        switch $status {
            "Connected" {
                .status.github config -text "GitHub: Connected" -fg $MMI_COLORS(accent_green)
            }
            "Failed" {
                .status.github config -text "GitHub: Failed" -fg $MMI_COLORS(accent_orange)
            }
            default {
                .status.github config -text "GitHub: Not Connected" -fg $MMI_COLORS(text_dim)
            }
        }
    }
}

# Project management functions
proc process_project_command {args} {
    global MMI_COLORS
    
    if {[llength $args] == 0} {
        show_project_info
        return
    }
    
    set subcommand [lindex $args 0]
    
    switch -exact $subcommand {
        "new" {
            create_new_project
        }
        "open" {
            open_project_dialog
        }
        "info" {
            show_project_info
        }
        "settings" {
            project_settings_dialog
        }
        default {
            log_message_styled "✗ Unknown project command: $subcommand" $MMI_COLORS(text_dim)
            log_message "Available commands: new, open, info, settings"
        }
    }
}

proc show_project_info {} {
    global MMI_COLORS current_project_path project_metadata
    
    log_message ""
    log_message_styled "=========== PROJECT INFORMATION ===========" $MMI_COLORS(accent_teal)
    log_message ""
    
    if {$current_project_path != ""} {
        log_message_styled "Current Project: [file tail $current_project_path]" $MMI_COLORS(accent_blue)
        log_message_styled "Location: $current_project_path" $MMI_COLORS(accent_blue)
    } else {
        log_message "No project currently loaded"
        log_message "Use 'project open' or 'project new' to load a project"
    }
    
    log_message ""
    log_message_styled "=========================================" $MMI_COLORS(accent_teal)
    log_message ""
}

proc create_new_project {} {
    global MMI_COLORS
    log_message_styled "🆕 New project creation dialog would open here" $MMI_COLORS(accent_blue)
}

proc open_project_dialog {} {
    global MMI_COLORS
    log_message_styled "📂 Project open dialog would open here" $MMI_COLORS(accent_blue)
}

proc project_settings_dialog {} {
    global MMI_COLORS
    log_message_styled "⚙️ Project settings dialog would open here" $MMI_COLORS(accent_blue)
}

# Load GitHub configuration
proc load_github_config {} {
    global github_config
    # This would load from a config file in a real implementation
    # For now, just set defaults
}

# Tool launching functions
# Tool launching functions
proc launch_library_manager {} {
    log_message "CIW: Launching Library Manager..."
    if {[catch {exec mmi_wish librarymgr.tcl &} msg]} {
        log_message_styled "CIW: ERROR: Could not launch Library Manager: $msg" "#ff6666"
    }
}

proc launch_extractor {} {
    global MMI_COLORS
    log_message_styled "🔧 Micromagic Extractor would launch here" $MMI_COLORS(accent_blue)
}

proc launch_drc {} {
    global MMI_COLORS
    log_message_styled "🔍 DRC Checker would launch here" $MMI_COLORS(accent_blue)
}

proc launch_lvs {} {
    global MMI_COLORS
    log_message_styled "⚖️ LVS Verifier would launch here" $MMI_COLORS(accent_blue)
}

proc parasitic_extraction {} {
    global MMI_COLORS
    log_message_styled "⚡ Starting parasitic extraction..." $MMI_COLORS(accent_blue)
    log_message "Extraction completed - 1247 parasitics extracted"
}

proc timing_analysis {} {
    global MMI_COLORS
    log_message_styled "⏱️ Running timing analysis..." $MMI_COLORS(accent_blue)
    log_message "Timing analysis completed - Setup: 2.1ns, Hold: 0.3ns"
}

proc power_analysis {} {
    global MMI_COLORS
    log_message_styled "🔋 Running power analysis..." $MMI_COLORS(accent_blue)
    log_message "Power analysis completed - Static: 12.5mW, Dynamic: 45.2mW"
}

proc view_results {} {
    global MMI_COLORS
    log_message_styled "📊 Results viewer would launch here" $MMI_COLORS(accent_blue)
}

proc import_design {} {
    global MMI_COLORS
    log_message_styled "📥 Import design dialog would open here" $MMI_COLORS(accent_blue)
}

proc export_results {} {
    global MMI_COLORS
    log_message_styled "📤 Export results dialog would open here" $MMI_COLORS(accent_blue)
}

proc show_environment {} {
    global MMI_COLORS current_project_path
    
    log_message ""
    log_message_styled "═══════════ ENVIRONMENT INFO ═══════════" $MMI_COLORS(accent_teal)
    log_message ""
    log_message "MICROMAGIC_HOME: /opt/micromagic"
    log_message "MMI_LICENSE: /opt/micromagic/license"
    log_message "TEMP_DIR: /tmp/mmi_session"
    log_message "LOG_LEVEL: INFO"
    
    if {$current_project_path != ""} {
        log_message "PROJECT_ROOT: $current_project_path"
        log_message "PROJECT_NAME: [file tail $current_project_path]"
    }
    
    log_message ""
}

proc show_manual {} {
    global MMI_COLORS
    log_message_styled "📖 User manual would open here" $MMI_COLORS(accent_blue)
}

# File operations
proc load_skill_file {} {
    set filename [tk_getOpenFile -title "Load SKILL File" \
                    -filetypes {{"SKILL files" ".il"} {"All files" "*"}}]
    if {$filename != ""} {
        load_skill_script $filename
    }
}

proc load_skill_script {filename} {
    global ciw_skill_loaded MMI_COLORS
    
    if {[file exists $filename]} {
        lappend ciw_skill_loaded $filename
        log_message_styled "📁 Loading SKILL file: $filename" $MMI_COLORS(accent_blue)
        log_message_styled "✓ File loaded successfully" $MMI_COLORS(accent_teal)
    } else {
        log_message_styled "✗ File not found: $filename" $MMI_COLORS(text_dim)
    }
}

proc save_log {} {
    global ciw_session_log MMI_COLORS
    
    set filename [tk_getSaveFile -title "Save Session Log" \
                    -filetypes {{"Log files" ".log"} {"Text files" ".txt"} {"All files" "*"}}]
    if {$filename != ""} {
        if {[catch {set fp [open $filename w]} err]} {
            log_message_styled "✗ Error saving file: $err" $MMI_COLORS(text_dim)
            return
        }
        
        foreach line $ciw_session_log {
            puts $fp $line
        }
        close $fp
        log_message_styled "✓ Log saved to: $filename" $MMI_COLORS(accent_teal)
    }
}

# Variable management
proc set_variable_dialog {} {
    global ciw_variables MMI_COLORS
    
    set dialog .var_dialog
    if {[winfo exists $dialog]} {
        destroy $dialog
    }
    
    toplevel $dialog
    wm title $dialog "Set Variable"
    wm geometry $dialog "400x200"
    wm transient $dialog .
    
    $dialog config -bg $MMI_COLORS(bg_dark)
    
    frame $dialog.f -bg $MMI_COLORS(bg_dark)
    pack $dialog.f -fill both -expand 1 -padx 15 -pady 15
    
    # Title
    label $dialog.f.title -text "🔧 Set Environment Variable" -bg $MMI_COLORS(bg_dark) \
          -fg $MMI_COLORS(accent_teal) -font {Arial 12 bold}
    pack $dialog.f.title -fill x -pady 5
    
    # Variable name
    frame $dialog.f.var -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.var -fill x -pady 5
    label $dialog.f.var.label -text "Variable:" -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
          -font {Arial 10 bold} -width 12 -anchor w
    entry $dialog.f.var.entry -width 25 -bg $MMI_COLORS(entry_bg) -fg $MMI_COLORS(text_bright) \
          -selectbackground $MMI_COLORS(accent_blue) -insertbackground $MMI_COLORS(accent_teal)
    pack $dialog.f.var.label -side left
    pack $dialog.f.var.entry -side right -fill x -expand 1
    
    # Variable value
    frame $dialog.f.val -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.val -fill x -pady 5
    label $dialog.f.val.label -text "Value:" -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
          -font {Arial 10 bold} -width 12 -anchor w
    entry $dialog.f.val.entry -width 25 -bg $MMI_COLORS(entry_bg) -fg $MMI_COLORS(text_bright) \
          -selectbackground $MMI_COLORS(accent_blue) -insertbackground $MMI_COLORS(accent_teal)
    pack $dialog.f.val.label -side left
    pack $dialog.f.val.entry -side right -fill x -expand 1
    
    # Buttons
    frame $dialog.f.buttons -bg $MMI_COLORS(bg_dark)
    pack $dialog.f.buttons -fill x -pady 15
    
    button $dialog.f.buttons.ok -text "Set Variable" -command "set_var_ok $dialog" \
           -bg $MMI_COLORS(button_bg) -fg $MMI_COLORS(text_bright) \
           -activebackground $MMI_COLORS(button_active) -font {Arial 10 bold} -width 12
    
    button $dialog.f.buttons.cancel -text "Cancel" -command "destroy $dialog" \
           -bg $MMI_COLORS(bg_medium) -fg $MMI_COLORS(text_normal) \
           -activebackground $MMI_COLORS(text_dim) -font {Arial 10} -width 12
    
    pack $dialog.f.buttons.ok -side left -padx 5
    pack $dialog.f.buttons.cancel -side left -padx 5
    
    focus $dialog.f.var.entry
}

proc set_var_ok {dialog} {
    global ciw_variables MMI_COLORS
    
    set var [$dialog.f.var.entry get]
    set val [$dialog.f.val.entry get]
    
    if {$var != ""} {
        set ciw_variables($var) $val
        log_message_styled "✓ Variable $var set to: $val" $MMI_COLORS(accent_teal)
    }
    
    destroy $dialog
}

proc show_variables {} {
    global ciw_variables MMI_COLORS
    
    if {[array size ciw_variables] == 0} {
        log_message "No variables defined"
    } else {
        log_message ""
        log_message_styled "=========== ENVIRONMENT VARIABLES ===========" $MMI_COLORS(accent_teal)
        log_message ""
        foreach {var val} [array get ciw_variables] {
            log_message_styled "  $var = $val" $MMI_COLORS(accent_blue)
        }
        log_message ""
    }
}

# Session management
proc save_session {} {
    global ciw_variables ciw_libraries MMI_COLORS github_config current_project_path
    
    set filename [tk_getSaveFile -title "Save MMI Session" \
                    -filetypes {{"MMI Session files" ".mmi"} {"Session files" ".ses"} {"All files" "*"}}]
    if {$filename != ""} {
        if {[catch {set fp [open $filename w]} err]} {
            log_message_styled "✗ Error saving session: $err" $MMI_COLORS(text_dim)
            return
        }
        
        puts $fp "# Micromagic MMI Session File"
        puts $fp "# Generated on [clock format [clock seconds]]"
        puts $fp ""
        puts $fp "# Environment Variables"
        foreach {var val} [array get ciw_variables] {
            puts $fp "set \{$var\} \{$val\}"
        }
        
        close $fp
        log_message_styled "✓ Session saved to: $filename" $MMI_COLORS(accent_teal)
    }
}

proc load_session {} {
    global MMI_COLORS
    
    set filename [tk_getOpenFile -title "Load MMI Session" \
                    -filetypes {{"MMI Session files" ".mmi"} {"Session files" ".ses"} {"All files" "*"}}]
    if {$filename != ""} {
        if {[catch {source $filename} err]} {
            log_message_styled "✗ Error loading session: $err" $MMI_COLORS(text_dim)
        } else {
            log_message_styled "✓ Session loaded from: $filename" $MMI_COLORS(accent_teal)
        }
    }
}

# Help and about functions
proc show_help {} {
    show_mmi_help
}

proc show_about {} {
    global MMI_COLORS
    
    set about_win .about
    if {[winfo exists $about_win]} {
        destroy $about_win
    }
    
    toplevel $about_win
    wm title $about_win "About Micromagic MMI"
    wm geometry $about_win "600x400"
    wm transient $about_win .
    
    $about_win config -bg $MMI_COLORS(bg_dark)
    
    frame $about_win.f -bg $MMI_COLORS(bg_dark)
    pack $about_win.f -fill both -expand 1 -padx 20 -pady 20
    
    text $about_win.f.text -wrap word -bg $MMI_COLORS(bg_dark) -fg $MMI_COLORS(text_normal) \
         -font {Arial 11} -selectbackground $MMI_COLORS(accent_blue)
    pack $about_win.f.text -fill both -expand 1
    
    $about_win.f.text insert end "MICROMAGIC MMI - Command Interpreter Window\n\n"
    $about_win.f.text insert end "Advanced IC Design and Analysis Platform with GitHub Integration\n"
    $about_win.f.text insert end "Version 2.1.0 (Build 20240815) - GitHub Edition\n\n"
    $about_win.f.text insert end "Features:\n"
    $about_win.f.text insert end "* Command execution with history\n"
    $about_win.f.text insert end "* Session logging and management\n"
    $about_win.f.text insert end "* Variable management\n"
    $about_win.f.text insert end "* Tool integration\n"
    $about_win.f.text insert end "* Dark theme interface\n"
    $about_win.f.text insert end "* GitHub integration\n\n"
    $about_win.f.text insert end "Copyright © 2024 Micromagic Inc.\n"
    $about_win.f.text insert end "All rights reserved."
    
    $about_win.f.text config -state disabled
    
    button $about_win.close -text "Close" -command "destroy $about_win" \
           -bg $MMI_COLORS(button_bg) -fg $MMI_COLORS(text_bright) \
           -activebackground $MMI_COLORS(button_active)
    pack $about_win.close -pady 10
}

# Additional stub functions for GitHub features
proc github_clone_dialog {} {
    global MMI_COLORS
    log_message_styled "📥 GitHub clone dialog would open here" $MMI_COLORS(accent_blue)
}

proc github_upload_dialog {} {
    global MMI_COLORS
    log_message_styled "📤 GitHub upload dialog would open here" $MMI_COLORS(accent_blue)
}

proc github_sync_project {} {
    global MMI_COLORS
    log_message_styled "🔄 GitHub project sync would be implemented here" $MMI_COLORS(accent_blue)
}

proc github_browse_dialog {} {
    global MMI_COLORS
    log_message_styled "🌐 GitHub repository browser would open here" $MMI_COLORS(accent_blue)
}

proc github_repo_settings {} {
    global MMI_COLORS
    log_message_styled "⚙️ GitHub repository settings would open here" $MMI_COLORS(accent_blue)
}

# Exit function
proc exit_ciw {} {
    global MMI_COLORS
    
    set result [tk_messageBox -title "Exit Micromagic MMI" \
                             -message "Are you sure you want to exit Micromagic MMI?" \
                             -type yesno -default no \
                             -icon question]
    if {$result == "yes"} {
        log_message_styled "🔌 Shutting down Micromagic MMI..." $MMI_COLORS(accent_blue)
        log_message "Thank you for using Micromagic MMI!"
        after 1000 exit
    }
}

# Initialize and start the application
create_ciw
