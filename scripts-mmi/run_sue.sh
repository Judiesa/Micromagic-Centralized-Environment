#!/bin/bash
SUE_EXECUTABLE="/home/sara/cad/mmi_pd/bin/sue"
LOG_FILE="/tmp/micromagic_tool.log"
$SUE_EXECUTABLE "$@" > $LOG_FILE 2>&1
