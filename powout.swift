import Foundation
import IOKit.ps  // For power source APIs

// MARK: - Constants
private let kDefaultConfigPath = "config.json"
private let kConfigArgument = "--config"

// MARK: - Command Line Argument Parsing
/// Safely parses command line arguments with validation
func parseCommandLineArguments() -> String? {
    let arguments = CommandLine.arguments

    // Find the config argument
    guard let configIndex = arguments.firstIndex(of: kConfigArgument) else {
        return nil
    }

    // Ensure there's a value after the argument
    let valueIndex = configIndex + 1
    guard valueIndex < arguments.count else {
        print("Error: --config requires a file path")
        return nil
    }

    let configPath = arguments[valueIndex]

    // Basic path validation
    guard !configPath.isEmpty else {
        print("Error: --config path cannot be empty")
        return nil
    }

    // Prevent directory traversal attacks
    guard !configPath.contains("..") else {
        print("Error: Invalid config path - directory traversal not allowed")
        return nil
    }

    return configPath
}

// Configuration structure
struct Config: Codable {
    let logFilePath: String
    let enableMessaging: Bool
    let messagingMethod: String
    let imessage: IMessageConfig
    let messages: Messages

    struct IMessageConfig: Codable {
        let contacts: [String]
    }

    struct Messages: Codable {
        let powerOutage: String
        let powerRestored: String
    }
}

// Global configuration variable
var config: Config!

// MARK: - Configuration Loading
/// Safely loads configuration from JSON file with comprehensive validation
func loadConfig(from path: String? = nil) -> Config? {
    let configPath = path ?? "\(FileManager.default.currentDirectoryPath)/\(kDefaultConfigPath)"

    // Validate file exists and is readable
    let fileManager = FileManager.default
    guard fileManager.fileExists(atPath: configPath) else {
        print("Error: Configuration file not found at: \(configPath)")
        return nil
    }

    guard fileManager.isReadableFile(atPath: configPath) else {
        print("Error: Configuration file is not readable: \(configPath)")
        return nil
    }

    // Load and validate JSON
    do {
        let data = try Data(contentsOf: URL(fileURLWithPath: configPath))
        let decoder = JSONDecoder()

        // Validate JSON structure
        guard let config = try? decoder.decode(Config.self, from: data) else {
            print("Error: Invalid JSON format in configuration file")
            return nil
        }

        // Validate configuration values
        guard validateConfig(config) else {
            print("Error: Invalid configuration values")
            return nil
        }

        return config
    } catch {
        print("Error loading configuration file: \(error.localizedDescription)")
        return nil
    }
}

/// Validates configuration values for security and correctness
private func validateConfig(_ config: Config) -> Bool {
    // Validate log file path
    guard !config.logFilePath.isEmpty else {
        print("Error: logFilePath cannot be empty")
        return false
    }

    // Prevent log file path traversal
    guard !config.logFilePath.contains("..") else {
        print("Error: Invalid log file path - directory traversal not allowed")
        return false
    }

    // Validate messaging method
    guard config.messagingMethod.lowercased() == "imessage" else {
        print("Error: Unsupported messaging method: \(config.messagingMethod)")
        return false
    }

    // Validate contacts
    guard !config.imessage.contacts.isEmpty else {
        print("Error: No contacts specified for iMessage")
        return false
    }

    // Validate each contact email format
    for contact in config.imessage.contacts {
        guard isValidEmail(contact) else {
            print("Error: Invalid email format: \(contact)")
            return false
        }
    }

    // Validate messages are not empty
    guard !config.messages.powerOutage.isEmpty && !config.messages.powerRestored.isEmpty else {
        print("Error: Message templates cannot be empty")
        return false
    }

    return true
}

/// Basic email validation
private func isValidEmail(_ email: String) -> Bool {
    let emailRegex = "^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$"
    let predicate = NSPredicate(format: "SELF MATCHES %@", emailRegex)
    return predicate.evaluate(with: email)
}

// MARK: - AppleScript Integration
/// Safely sends iMessage with proper input sanitization
func sendiMessage(_ message: String, to recipient: String) -> String {
    // Sanitize inputs to prevent AppleScript injection
    guard let sanitizedMessage = sanitizeForAppleScript(message),
          let sanitizedRecipient = sanitizeForAppleScript(recipient) else {
        return "Error: Invalid characters in message or recipient"
    }

    let script = """
    tell application "Messages"
        set iMessageAccount to 1st account whose service type is iMessage
        tell iMessageAccount
            set targetBuddy to buddy "\(sanitizedRecipient)"
            send "\(sanitizedMessage)" to targetBuddy
        end tell
    end tell
    """

    return runAppleScript(script)
}

/// Safely executes AppleScript with proper process isolation
func runAppleScript(_ script: String) -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")

    // Use -e for inline script execution (safer than file-based)
    process.arguments = ["-e", script]

    // Set up pipes for output capture
    let outputPipe = Pipe()
    let errorPipe = Pipe()
    process.standardOutput = outputPipe
    process.standardError = errorPipe

    // Security: Disable environment variable inheritance
    process.environment = [:]

    do {
        try process.run()
        process.waitUntilExit()

        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()

        let output = String(data: outputData, encoding: .utf8) ?? ""
        let errorOutput = String(data: errorData, encoding: .utf8) ?? ""

        // Check exit code for success
        if process.terminationStatus == 0 {
            return output.isEmpty ? "Success" : output
        } else {
            return "AppleScript Error: \(errorOutput)"
        }
    } catch {
        return "Process Error: \(error.localizedDescription)"
    }
}

/// Sanitizes strings for safe AppleScript execution
private func sanitizeForAppleScript(_ input: String) -> String? {
    // Remove or escape potentially dangerous characters
    var sanitized = input

    // Remove null bytes
    sanitized = sanitized.replacingOccurrences(of: "\0", with: "")

    // Escape quotes that could break AppleScript string literals
    sanitized = sanitized.replacingOccurrences(of: "\"", with: "\\\"")
    sanitized = sanitized.replacingOccurrences(of: "\\", with: "\\\\")

    // Limit length to prevent extremely long messages
    guard sanitized.count <= 60 else {
        return nil
    }

    return sanitized
}

// Send notification based on configuration
func sendNotification(_ message: String, isPowerOutage: Bool) {
    guard config.enableMessaging else { return }

    let method = config.messagingMethod.lowercased()

    switch method {
    case "imessage":
        for contact in config.imessage.contacts {
            let result = sendiMessage(message, to: contact)
            if result.contains("Error") {
                appendToLog("iMessage failed for \(contact): \(result)", logPath: config.logFilePath)
            }
        }
        appendToLog("iMessage notifications processed for \(config.imessage.contacts.count) contacts", logPath: config.logFilePath)
    default:
        appendToLog("Unknown messaging method: \(method)", logPath: config.logFilePath)
    }
}

// Helper to get current power source type ("AC Power" or "Battery Power")
func getPowerSourceType() -> String {
    let snapshot = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    guard let cfType = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() else {
        return "Unknown"
    }
    let type = String(cfType)
    return type
}

// MARK: - Logging
/// Safely appends messages to log file with proper error handling
func appendToLog(_ message: String, logPath: String?) {
    guard let safeMessage = sanitizeLogMessage(message) else {
        print("Warning: Invalid log message, skipping")
        return
    }

    let path = logPath ?? "power_events.log"
    let expandedPath = NSString(string: path).expandingTildeInPath

    // Validate log path
    guard validateLogPath(expandedPath) else {
        print("Warning: Invalid log path: \(expandedPath)")
        return
    }

    let timestamp = ISO8601DateFormatter().string(from: Date())
    let fullMessage = "\(timestamp): \(safeMessage)\n"

    do {
        let data = Data(fullMessage.utf8)

        if FileManager.default.fileExists(atPath: expandedPath) {
            // Append to existing file
            let fileHandle = try FileHandle(forUpdating: URL(fileURLWithPath: expandedPath))
            defer { fileHandle.closeFile() }
            fileHandle.seekToEndOfFile()
            try fileHandle.write(contentsOf: data)
        } else {
            // Create new file atomically
            try data.write(to: URL(fileURLWithPath: expandedPath), options: .atomic)
        }
    } catch {
        print("Warning: Failed to write to log file \(expandedPath): \(error.localizedDescription)")
    }
}

/// Validates log file path for security
private func validateLogPath(_ path: String) -> Bool {
    guard !path.isEmpty else { return false }

    // Prevent directory traversal
    guard !path.contains("..") else { return false }

    // Ensure path is within safe directories (home or current directory)
    let expandedPath = NSString(string: path).expandingTildeInPath
    let absolutePath = URL(fileURLWithPath: expandedPath).standardized.path

    // Only allow paths within home directory or current working directory
    let homePath = NSString(string: "~/").expandingTildeInPath
    let currentPath = FileManager.default.currentDirectoryPath

    return absolutePath.hasPrefix(homePath) || absolutePath.hasPrefix(currentPath)
}

/// Sanitizes log messages to prevent log injection attacks
private func sanitizeLogMessage(_ message: String) -> String? {
    guard message.count <= 150 else { return nil }

    // Check for invalid control characters
    let allowedControlChars = CharacterSet.newlines.union(.whitespaces)
    for scalar in message.unicodeScalars {
        if scalar.isASCII && (CharacterSet.controlCharacters.contains(scalar) && !allowedControlChars.contains(scalar)) {
            return nil // Invalid control character found
        }
    }

    return message
}

// MARK: - Power Monitoring
/// Global callback function for power source changes (C-compatible)
private func powerSourceChangedCallback(_ context: UnsafeMutableRawPointer?) {
    let currentPowerState = getPowerSourceType()

    // Only send alerts if the state has actually changed
    if previousPowerState != currentPowerState {
        let logMessage = "Power source changed to \(currentPowerState)"
        appendToLog(logMessage, logPath: config.logFilePath)
        print("\(logMessage)")

        if currentPowerState == "Battery Power" {
            sendNotification(config.messages.powerOutage, isPowerOutage: true)
        } else if currentPowerState == "AC Power" {
            sendNotification(config.messages.powerRestored, isPowerOutage: false)
        }
        previousPowerState = currentPowerState
    }
}

// Track previous power state to avoid duplicate notifications
var previousPowerState: String?

// MARK: - Main Application
/// Main entry point with proper error handling and cleanup
func main() {
    // Set up signal handlers for graceful shutdown
    setupSignalHandlers()

    // Load configuration with command line argument support
    let configPath = parseCommandLineArguments()
    guard let loadedConfig = loadConfig(from: configPath) else {
        print("Failed to load configuration. Exiting.")
        exit(1)
    }
    config = loadedConfig

    // Log startup information
    print("Power Outage Monitor starting...")
    print("Configuration loaded from: \(configPath ?? kDefaultConfigPath)")
    print("Messaging method: \(config.messagingMethod)")
    print("Log file: \(config.logFilePath)")

    if config.messagingMethod.lowercased() == "imessage" {
        print("iMessage contacts: \(config.imessage.contacts.joined(separator: ", "))")
    }

    // Create run loop source for power change notifications
    var context = 0  // Dummy context for the callback
    let runLoopSource = IOPSNotificationCreateRunLoopSource(powerSourceChangedCallback, &context).takeRetainedValue() as CFRunLoopSource

    // Add to current run loop
    CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .defaultMode)

    // Log initial status
    let initialType = getPowerSourceType()
    previousPowerState = initialType
    let initialMessage = "Initial power source: \(initialType)"
    appendToLog(initialMessage, logPath: config.logFilePath)
    print("\(initialMessage)")

    print("Monitor is now running. Press Ctrl+C to exit.")
    print("Check logs: tail -f \(config.logFilePath)")

    // Run the loop (keeps the process alive)
    RunLoop.main.run()
}

/// Sets up signal handlers for graceful shutdown
func setupSignalHandlers() {
    signal(SIGINT) { _ in
        print("\nReceived SIGINT, shutting down gracefully...")
        appendToLog("Shutdown requested by user (SIGINT)", logPath: config?.logFilePath)
        exit(0)
    }

    signal(SIGTERM) { _ in
        print("\nReceived SIGTERM, shutting down gracefully...")
        appendToLog("Shutdown requested by system (SIGTERM)", logPath: config?.logFilePath)
        exit(0)
    }
}

// Run the application
main()
