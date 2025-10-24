# Powout: Power Outage Monitor

I got tired of wondering if the power went out at home while I was away, so I built this. It's a simple Swift program that runs on your Mac and texts you when the power goes out (and when it comes back). You will need an UPS for your Internet router or be in different power grids.

## Why?

I had a few power outages at home, where some malfunctioning device was activating the circuit breaker. I called an electrician (twice), but everything seemed just fine. The issue was intermitent and happening at random times of the day, sometimes with an interval of more than one month. While I couldn't figure out what was going on, I wanted to keep my fridge on as much as possible. If I'm close, I could just go back and turn the circuit breaker off again.

## How it works

The program monitors your Mac's power source. When it switches from AC power to battery, it sends an alert. When power comes back, you get another message.

If your UPS has a feature to send notifications and your router connected to it, you might not need this app.

## Setup

### Option 1: Manual Installation

1. **Compile the Swift program**:
   ```bash
   swiftc powout.swift -o powout
   ```
   or
   ```bash
   ./compile.sh
   ```

2. **Edit `config.json`** with your settings (see Configuration section below)

3. **Test manually**:
   ```bash
   ./powout
   ```

### Option 2: Service Installation (Recommended)

For automatic startup and background monitoring:

1. **Compile and install as launch agent** (handles path resolution automatically):
   ```bash
   ./compile.sh
   ./install_service.sh
   ```

2. **Start the service**:
   ```bash
   ./service.sh start
   ```
   or
   ```bash
   launchctl start com.user.powoutmonitor
   ```

3. **Check status**:
   ```bash
   ./service.sh status
   ```
   or
   ```bash
   launchctl list | grep powoutmonitor
   ```

4. **View logs**:
   ```bash
   tail -f power_events.log
   ```

### Option 3: Custom Config Path

Use a specific config file:
```bash
./powout --config /absolute/path/to/your/config.json
```

## Configuration

The `config.json` file controls the behavior of the power outage monitor. Here are the available options:

### Required Settings

- `"logFilePath"`: Path to the log file (automatically set by install script)
- `"enableMessaging"`: `true` to enable notifications, `false` to disable
- `"messagingMethod"`: Currently supports `"imessage"` only

### iMessage Settings

- `"contacts"`: Array of email addresses (iCloud email for iMessage)
- `"messages"`: Custom notification messages

### Complete Configuration Example

```json
{
  "logFilePath": "/Users/username/power_events.log",
  "enableMessaging": true,
  "messagingMethod": "imessage",
  "imessage": {
    "contacts": ["your-email@icloud.com", "another-email@icloud.com"]
  },
  "messages": {
    "powerOutage": "Power Outage Alert! Home is now on battery power.",
    "powerRestored": "Power Restored! Home is back on AC power."
  }
}
```

### Configuration Tips

- Use your iCloud email address for iMessage notifications
- Multiple contacts will all receive the same notifications
- The log file path is automatically configured by the install script

### Validation

The app performs simple validations on user input from config.json. This is to avoid external programs changing the user input to something potentially dangerous and then having it executed via powout with user (or admin) privileges.


## Requirements

- Swift compiler
- Internet for notifications (it will require UPS for the router or having the router connected to another grid)

## Logs

You can check `power_events.log` to see what's happening even if you don't have a UPS device. This way, you will know that your power went out, even if you don't get the messages on your phone.

## Service Management

### Install as Service
```bash
./install_service.sh
```

### Uninstall Service
```bash
./uninstall_service.sh
```

### Unified Service Manager

Use the unified `service.sh` script for all service operations:

```bash
# Show status
./service.sh status

# Start service
./service.sh start

# Stop service
./service.sh stop

# Restart service
./service.sh restart

# Show help
./service.sh help
```

### Direct launchctl commands (if needed)

```bash
# Start service
launchctl start com.user.powoutmonitor

# Stop service
launchctl stop com.user.powoutmonitor

# Check status
launchctl list | grep powoutmonitor
```

### View logs
```bash
tail -f power_events.log
```

## Project Structure

```
powout/
├── powout.swift          # Main Swift source code
├── config.json.example   # Example configuration file (rename and edit values)
├── service.sh            # Unified service manager script
├── install_service.sh    # Service installation script
├── uninstall_service.sh  # Service removal script
├── compile.sh            # Compilation script for Swift
├── power_events.log      # Log file (created automatically)
├── .gitignore            # Git ignore rules
└── README.md             # This file
```

## Troubleshooting

### Path Resolution Issues
- The install script now automatically resolves all paths to absolute paths
- If you encounter path errors, run the install script from the project directory
- Check that all file paths in the generated launch agent plist are correct

### If notifications aren't working:
1. **Check logs**: `tail -f power_events.log` for error messages
2. **Verify config**: Ensure `config.json` has correct iCloud email addresses
3. **Test manually**: Run `./powout` directly to isolate service issues
4. **Check iMessage**: Verify Messages app is signed in and working

### If service won't start:
1. **Check Swift**: Verify `swiftc` is installed: `which swiftc`
2. **File permissions**: Ensure scripts are executable: `chmod +x *.sh`
3. **Console errors**: Check Console.app for launchd errors
4. **Load manually**: Try `launchctl load Library/LaunchAgents/com.user.powoutmonitor.plist`

### Common Issues
- **Permission denied**: Run install script with appropriate privileges
- **Path not found**: Ensure all files are in the same directory
- **Compilation fails**: Check Swift version compatibility
- **No notifications**: Verify iMessage settings and internet connection

## Notes

- **iMessage Setup**: Requires AppleScript setup and working Messages app
- **Service Management**: Uses macOS launchd for reliable background operation
- **Path Handling**: Install script automatically resolves relative and absolute paths
- **Logging**: All events are logged to `power_events.log` for debugging
- **Continuous Operation**: Program runs indefinitely until manually stopped (or until the service is stopped)

## License

This project is open source and available under the MIT License.
