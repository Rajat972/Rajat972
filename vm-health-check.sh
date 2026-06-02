#!/bin/bash

################################################################################
# VM Health Check Script
# This script analyzes the health of a virtual machine based on CPU, memory,
# and disk utilization. It considers a VM healthy if all metrics are below 60%.
#
# Usage: ./vm-health-check.sh [OPTIONS]
# Options:
#   -h, --help              Display this help message
#   -v, --verbose           Enable verbose output
#   -t, --threshold VALUE   Set custom threshold (default: 60%)
#   -j, --json              Output results in JSON format
#   -m, --monitor           Continuous monitoring mode with interval
#   -i, --interval SECONDS  Set monitoring interval (default: 5 seconds)
################################################################################

# Color codes for terminal output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
THRESHOLD=60
VERBOSE=false
JSON_OUTPUT=false
MONITOR_MODE=false
INTERVAL=5

###############################################################################
# Function: Display help message
###############################################################################
show_help() {
    cat << EOF
VM Health Check Script
Usage: ./vm-health-check.sh [OPTIONS]

OPTIONS:
    -h, --help              Display this help message
    -v, --verbose           Enable verbose output with detailed information
    -t, --threshold VALUE   Set custom utilization threshold (default: 60%)
    -j, --json              Output results in JSON format
    -m, --monitor           Enable continuous monitoring mode
    -i, --interval SECONDS  Set monitoring interval in seconds (default: 5)

EXAMPLES:
    # Basic health check
    ./vm-health-check.sh

    # Verbose output
    ./vm-health-check.sh -v

    # Custom threshold (70%)
    ./vm-health-check.sh -t 70

    # JSON output
    ./vm-health-check.sh -j

    # Continuous monitoring every 10 seconds
    ./vm-health-check.sh -m -i 10

    # Verbose monitoring with custom threshold
    ./vm-health-check.sh -m -v -t 75 -i 3

EOF
}

###############################################################################
# Function: Get CPU utilization
###############################################################################
get_cpu_usage() {
    # Using top command to get average CPU utilization
    local cpu_usage=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    
    # Handle cases where the format might differ
    if [ -z "$cpu_usage" ]; then
        cpu_usage=$(ps aux | awk 'BEGIN {sum=0} {sum+=$3} END {print sum/NR}')
    fi
    
    echo "$cpu_usage"
}

###############################################################################
# Function: Get Memory utilization
###############################################################################
get_memory_usage() {
    # Get memory usage percentage using free command
    local mem_usage=$(free | grep Mem | awk '{printf("%.2f", $3/$2 * 100.0)}')
    echo "$mem_usage"
}

###############################################################################
# Function: Get Disk utilization
###############################################################################
get_disk_usage() {
    # Get disk usage percentage for root partition
    local disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')
    echo "$disk_usage"
}

###############################################################################
# Function: Determine health status
###############################################################################
determine_health_status() {
    local cpu=$1
    local mem=$2
    local disk=$3
    local threshold=$4
    
    # Convert to integers for comparison
    local cpu_int=${cpu%.*}
    local mem_int=${mem%.*}
    local disk_int=${disk%.*}
    
    if (( $(echo "$cpu_int > $threshold" | bc -l) )) || \
       (( $(echo "$mem_int > $threshold" | bc -l) )) || \
       (( $(echo "$disk_int > $threshold" | bc -l) )); then
        echo "NON-HEALTHY"
    else
        echo "HEALTHY"
    fi
}

###############################################################################
# Function: Get detailed health information
###############################################################################
get_health_details() {
    local cpu=$1
    local mem=$2
    local disk=$3
    local threshold=$4
    
    local cpu_int=${cpu%.*}
    local mem_int=${mem%.*}
    local disk_int=${disk%.*}
    
    echo "  CPU Utilization:    $cpu% (Threshold: $threshold%)"
    echo "  Memory Utilization: $mem% (Threshold: $threshold%)"
    echo "  Disk Utilization:   $disk% (Threshold: $threshold%)"
    
    echo ""
    
    if (( $(echo "$cpu_int > $threshold" | bc -l) )); then
        echo -e "  ${RED}✗ CPU utilization exceeds threshold${NC}"
    else
        echo -e "  ${GREEN}✓ CPU utilization within acceptable range${NC}"
    fi
    
    if (( $(echo "$mem_int > $threshold" | bc -l) )); then
        echo -e "  ${RED}✗ Memory utilization exceeds threshold${NC}"
    else
        echo -e "  ${GREEN}✓ Memory utilization within acceptable range${NC}"
    fi
    
    if (( $(echo "$disk_int > $threshold" | bc -l) )); then
        echo -e "  ${RED}✗ Disk utilization exceeds threshold${NC}"
    else
        echo -e "  ${GREEN}✓ Disk utilization within acceptable range${NC}"
    fi
}

###############################################################################
# Function: Display health status in normal format
###############################################################################
display_health_normal() {
    local cpu=$1
    local mem=$2
    local disk=$3
    local health=$4
    local threshold=$5
    
    if [ "$health" = "HEALTHY" ]; then
        echo -e "${GREEN}VM Status: HEALTHY${NC}"
    else
        echo -e "${RED}VM Status: NON-HEALTHY${NC}"
    fi
    
    echo ""
    get_health_details "$cpu" "$mem" "$disk" "$threshold"
}

###############################################################################
# Function: Display health status in JSON format
###############################################################################
display_health_json() {
    local cpu=$1
    local mem=$2
    local disk=$3
    local health=$4
    local threshold=$5
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    cat << EOF
{
  "timestamp": "$timestamp",
  "vm_status": "$health",
  "threshold": "$threshold%",
  "metrics": {
    "cpu_utilization": {
      "value": $cpu,
      "unit": "%",
      "status": "$([ $(echo "$cpu > $threshold" | bc -l) -eq 1 ] && echo "EXCEEDED" || echo "NORMAL")"
    },
    "memory_utilization": {
      "value": $mem,
      "unit": "%",
      "status": "$([ $(echo "$mem > $threshold" | bc -l) -eq 1 ] && echo "EXCEEDED" || echo "NORMAL")"
    },
    "disk_utilization": {
      "value": $disk,
      "unit": "%",
      "status": "$([ $(echo "$disk > $threshold" | bc -l) -eq 1 ] && echo "EXCEEDED" || echo "NORMAL")"
    }
  }
}
EOF
}

###############################################################################
# Function: Perform health check
###############################################################################
perform_health_check() {
    if [ "$VERBOSE" = true ]; then
        echo -e "${BLUE}Gathering system metrics...${NC}"
    fi
    
    local cpu=$(get_cpu_usage)
    local mem=$(get_memory_usage)
    local disk=$(get_disk_usage)
    
    local health=$(determine_health_status "$cpu" "$mem" "$disk" "$THRESHOLD")
    
    if [ "$JSON_OUTPUT" = true ]; then
        display_health_json "$cpu" "$mem" "$disk" "$health" "$THRESHOLD"
    else
        display_health_normal "$cpu" "$mem" "$disk" "$health" "$THRESHOLD"
    fi
}

###############################################################################
# Function: Continuous monitoring mode
###############################################################################
monitor_mode() {
    local iteration=1
    
    while true; do
        clear
        echo -e "${BLUE}VM Health Monitoring - Iteration $iteration${NC}"
        echo "Threshold: $THRESHOLD% | Interval: ${INTERVAL}s | Press Ctrl+C to exit"
        echo "==============================================================="
        echo ""
        
        perform_health_check
        
        echo ""
        echo "==============================================================="
        echo "Next check in $INTERVAL seconds..."
        
        sleep "$INTERVAL"
        ((iteration++))
    done
}

###############################################################################
# Function: Parse command-line arguments
###############################################################################
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -t|--threshold)
                THRESHOLD="$2"
                shift 2
                ;;
            -j|--json)
                JSON_OUTPUT=true
                shift
                ;;
            -m|--monitor)
                MONITOR_MODE=true
                shift
                ;;
            -i|--interval)
                INTERVAL="$2"
                shift 2
                ;;
            *)
                echo "Unknown option: $1"
                echo "Use -h or --help for usage information."
                exit 1
                ;;
        esac
    done
}

###############################################################################
# Function: Validate inputs
###############################################################################
validate_inputs() {
    # Validate threshold
    if ! [[ "$THRESHOLD" =~ ^[0-9]+$ ]]; then
        echo "Error: Threshold must be a number."
        exit 1
    fi
    
    if (( THRESHOLD < 0 || THRESHOLD > 100 )); then
        echo "Error: Threshold must be between 0 and 100."
        exit 1
    fi
    
    # Validate interval
    if ! [[ "$INTERVAL" =~ ^[0-9]+$ ]]; then
        echo "Error: Interval must be a number."
        exit 1
    fi
    
    if (( INTERVAL < 1 )); then
        echo "Error: Interval must be at least 1 second."
        exit 1
    fi
}

###############################################################################
# Main execution
###############################################################################
main() {
    parse_arguments "$@"
    validate_inputs
    
    if [ "$MONITOR_MODE" = true ]; then
        monitor_mode
    else
        perform_health_check
    fi
}

# Run main function
main "$@"
