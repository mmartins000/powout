#!/bin/bash

# Power Outage Monitor - Service Manager
# Unified script for managing the powout launch agent service
# Usage: ./service.sh [start|stop|restart|status]

# Configuration
SERVICE_NAME="com.user.powoutmonitor"
SCRIPT_NAME="$(basename "$0")"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper function to print colored output
print_status() {
    local color="$1"
    local message="$2"
    echo -e "${color}${message}${NC}"
}

# Helper function to check if service is running
is_running() {
    launchctl list | grep -q "$SERVICE_NAME"
}

# Helper function to show service status
show_status() {
    if is_running; then
        print_status "$GREEN" "✓ Service is running"
        return 0
    else
        print_status "$RED" "✗ Service is stopped"
        return 1
    fi
}

# Function to start the service
start_service() {
    if is_running; then
        print_status "$YELLOW" "! Service is already running"
        return 0
    fi

    print_status "$BLUE" "Starting service..."
    if launchctl start "$SERVICE_NAME" 2>/dev/null; then
        print_status "$GREEN" "✓ Service started successfully"
        return 0
    else
        print_status "$RED" "✗ Failed to start service"
        print_status "$YELLOW" "Hint: Try running ./install_service.sh first to install the service"
        return 1
    fi
}

# Function to stop the service
stop_service() {
    if ! is_running; then
        print_status "$YELLOW" "! Service is already stopped"
        return 0
    fi

    print_status "$BLUE" "Stopping service..."
    if launchctl stop "$SERVICE_NAME" 2>/dev/null; then
        print_status "$GREEN" "✓ Service stopped successfully"
        return 0
    else
        print_status "$RED" "✗ Failed to stop service"
        return 1
    fi
}

# Function to restart the service
restart_service() {
    print_status "$BLUE" "Restarting service..."
    if ! is_running; then
        print_status "$YELLOW" "! Service is not running, starting instead..."
        start_service
        return $?
    fi

    stop_service
    sleep 1  # Brief pause to let service fully stop
    start_service
    return $?
}

# Function to check service status
check_service() {
    print_status "$BLUE" "Service Status: $SERVICE_NAME"
    echo "----------------------------------------"
    show_status
}

# Function to show help
show_help() {
    echo "Power Outage Monitor - Service Manager"
    echo ""
    echo "Usage: $SCRIPT_NAME [command]"
    echo ""
    echo "Commands:"
    echo "  start   - Start the service"
    echo "  stop    - Stop the service"
    echo "  restart - Restart the service"
    echo "  status  - Show service status"
    echo "  help    - Show this help message"
    echo ""
    echo "Examples:"
    echo "  $SCRIPT_NAME start"
    echo "  $SCRIPT_NAME stop"
    echo "  $SCRIPT_NAME status"
    echo "  $SCRIPT_NAME restart"
}

# Main script logic
main() {
    local command="$1"

    case "$command" in
        start)
            start_service
            ;;
        stop)
            stop_service
            ;;
        restart)
            restart_service
            ;;
        status)
            check_service
            ;;
        help|--help|-h)
            show_help
            ;;
        "")
            # No command provided, show status by default
            check_service
            ;;
        *)
            print_status "$RED" "Error: Unknown command '$command'"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

# Run main function with all arguments
main "$@"
