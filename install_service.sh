#!/bin/bash

echo "Powout - Power Outage Monitor Service Installer"
echo "==============================================="

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check requirements
echo -e "\nChecking requirements..."

if ! command_exists launchctl; then
    echo "launchctl not found. This script requires macOS."
    exit 1
fi

# Get user preferences
echo -e "\nConfiguration Options:"
echo -e "======================"

read -p "Install for current user only? (y/n) [y]: " user_only
user_only="${user_only:-y}"

read -p "Service name? [com.user.poweroutmonitor]: " service_name
service_name="${service_name:-com.user.poweroutmonitor}"

read -p "Binary file path? [powout]: " binary_path
binary_path="${binary_path:-powout}"

read -p "Config file path? [config.json]: " config_path
config_path="${config_path:-config.json}"

read -p "Log file path? [power_events.log]: " log_path
log_path="${log_path:-power_events.log}"

# Expand paths to absolute paths
get_absolute_path() {
    local path="$1"
    local dir
    local base

    # Handle empty path
    if [[ -z "$path" ]]; then
        echo "$(pwd)"
        return
    fi

    # Check if it's already an absolute path
    if [[ "$path" = /* ]]; then
        # It's already absolute, just normalize it
        if [[ -d "$path" ]]; then
            echo "$(cd "$path" 2>/dev/null && pwd)"
        else
            dir=$(dirname "$path")
            echo "$(cd "$dir" 2>/dev/null && pwd)/$(basename "$path")"
        fi
    else
        # It's relative, make it absolute relative to current directory
        if [[ -d "$path" ]]; then
            echo "$(cd "$path" 2>/dev/null && pwd)"
        else
            dir=$(dirname "$path")
            if [[ "$dir" = "." ]]; then
                echo "$(pwd)/$(basename "$path")"
            else
                echo "$(cd "$dir" 2>/dev/null && pwd)/$(basename "$path")"
            fi
        fi
    fi
}

binary_path_expanded=$(get_absolute_path "$binary_path")
config_path_expanded=$(get_absolute_path "$config_path")
config_path_dirname=$(dirname "$config_path_expanded")
log_path_expanded=$(get_absolute_path "$log_path")
log_path_dirname=$(dirname "$log_path_expanded")

echo -e "\nInstallation Details:"
echo "====================="
echo "Service Name: $service_name"
echo "Binary Path: $binary_path_expanded"
echo "Config Path: $config_path_expanded"
echo "Log Path: $log_path_expanded"
echo "User Only: $user_only"

# Create service directory
service_dir="$HOME/Library/LaunchAgents"
if [ "$user_only" != "y" ]; then
    service_dir="/Library/LaunchAgents"
    echo "Installing system-wide. You may need admin privileges."
fi

mkdir -p "$service_dir"

# Create the launch agent plist
plist_path="$service_dir/$service_name.plist"

cat > "$plist_path" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>com.user.poweroutmonitor</string>
    <key>ProgramArguments</key>
    <array>
        <string>$binary_path_expanded</string>
        <string>--config</string>
        <string>$config_path_expanded</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$log_path_dirname/launchctl.std.log</string>
    <key>StandardErrorPath</key>
    <string>$log_path_dirname/launchctl.err.log</string>
    <key>WorkingDirectory</key>
    <string>$config_path_dirname</string>
    <key>EnvironmentVariables</key>
    <dict>
        <key>PATH</key>
        <string>/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
    </dict>
</dict>
</plist>
EOF

echo "Created launch agent: $plist_path"

# Make sure config file exists
if [ ! -f "$config_path_expanded" ]; then
    echo -e "\nCreating default config file..."
    mkdir -p "$config_path_dirname"

    cat > "$config_path_expanded" << EOF
{
  "logFilePath": "$log_path_expanded",
  "enableMessaging": true,
  "messagingMethod": "imessage",
  "imessage": {
    "contacts": ["your-email@icloud.com"]
  },
  "messages": {
    "powerOutage": "Power Outage Alert! Your home is now running on battery power.",
    "powerRestored": "Power Restored! Your home is back on AC power."
  }
}
EOF
    echo "Created default config file"
else
    echo "Using existing config file"
fi

# Load the service
echo -e "\nLoading service..."
if launchctl load "$plist_path" 2>/dev/null; then
    echo "Service loaded successfully"
else
    echo "Failed to load service. Try with sudo..."
fi

echo -e "\nInstallation Complete!"
echo "======================"
echo "Service: $service_name"
echo "Binary: $binary_path_expanded"
echo "Config: $config_path_expanded"
echo "Logs: $log_path_expanded"
echo ""
echo "To start: launchctl start $service_name"
echo "To stop: launchctl stop $service_name"
echo "To check status: launchctl list | grep $service_name"
echo "To uninstall: launchctl unload $plist_path"

echo -e "\nNext Steps:"
echo "============"
echo "1. Edit $config_path_expanded with your settings"
echo "2. Run: launchctl start $service_name"
echo "3. Check logs: tail -f $log_path_expanded"
echo "4. Test by disconnecting power (briefly)"

echo -e "\nManagement Commands:"
echo "====================="
echo "Start: launchctl start $service_name"
echo "Stop: launchctl stop $service_name"
echo "Restart: launchctl stop $service_name && launchctl start $service_name"
echo "Check: launchctl list | grep $service_name"
