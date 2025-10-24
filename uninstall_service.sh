#!/bin/bash

echo "Powout - Power Outage Monitor Service Uninstaller"
echo "=========+++++++++==============================="

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Default values
SERVICE_NAME="${1:-com.user.poweroutmonitor}"
CONFIG_DIR="${2:-config.json}"

echo -e "\nUninstallation Details:"
echo "======================="
echo "Service Name: $SERVICE_NAME"
echo "Config Directory: $CONFIG_DIR"

# Stop and unload the service
echo -e "\nStopping service..."
launchctl stop "$SERVICE_NAME" 2>/dev/null
launchctl unload "$HOME/Library/LaunchAgents/$SERVICE_NAME.plist" 2>/dev/null

if [ -f "/Library/LaunchAgents/$SERVICE_NAME.plist" ]; then
    echo "Stopping system service..."
    sudo launchctl stop "$SERVICE_NAME" 2>/dev/null
    sudo launchctl unload "/Library/LaunchAgents/$SERVICE_NAME.plist" 2>/dev/null
fi

# Remove service files
echo -e "\nRemoving service files..."
rm -f "$HOME/Library/LaunchAgents/$SERVICE_NAME.plist"
sudo rm -f "/Library/LaunchAgents/$SERVICE_NAME.plist"

echo -e "\nUninstallation Complete!"
echo "========================"
echo "Service: $SERVICE_NAME"
echo "Config: $CONFIG_DIR"
echo ""
echo "Powout, the power outage monitor, was uninstalled from your system."

# Check if any services are still running
if launchctl list | grep -q "$SERVICE_NAME" 2>/dev/null; then
    echo -e "\nWarning: Service may still be running."
    echo "Run this command to force stop it:"
    echo "launchctl remove $SERVICE_NAME"
else
    echo -e "\nService completely stopped and removed."
fi
