#!/bin/bash

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

if ! command_exists swiftc; then
    echo "Swift compiler not found. Please install Xcode or Swift toolchain."
    exit 1
fi

# Compile the Swift program
echo -e "\nCompiling Swift program..."
if swiftc powout.swift -o powout 2>/dev/null; then
    echo "Compilation successful"
else
    echo "Compilation failed"
    exit 1
fi

# Set proper permissions
chmod +x powout
