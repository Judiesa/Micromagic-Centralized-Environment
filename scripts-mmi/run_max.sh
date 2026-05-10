#!/bin/bash
MAX_EXECUTABLE="/home/sara/cad/mmi_pd/bin/max"
LOG_FILE="/tmp/micromagic_tool.log"
$MAX_EXECUTABLE "$@" > $LOG_FILE 2>&1
