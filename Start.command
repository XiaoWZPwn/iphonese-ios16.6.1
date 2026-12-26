#!/bin/bash
# iPhone SE iOS 16.6.1 Launcher

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo ""
echo "====================================="
echo "iPhone SE 1st Gen - iOS 16.6.1"
echo "====================================="
echo ""

# Check if device-specific boot scripts exist
DEVICE_BOOTS=(boot-iPhone8,4-*.command)
if [[ -f "${DEVICE_BOOTS[0]}" ]]; then
    echo "Device-specific boot scripts found!"
    echo ""
    echo "Available boot scripts:"
    ls -1 boot-iPhone8,4-*.command 2>/dev/null | nl
    echo ""
    echo "0. Main Menu (Build/Flash)"
    echo ""
    read -p "Select boot script (or 0 for menu): " boot_choice
    
    if [[ "$boot_choice" != "0" ]]; then
        SELECTED_SCRIPT=$(ls -1 boot-iPhone8,4-*.command 2>/dev/null | sed -n "${boot_choice}p")
        if [[ -n "$SELECTED_SCRIPT" && -f "$SELECTED_SCRIPT" ]]; then
            echo ""
            echo -e "${GREEN}Running: $SELECTED_SCRIPT${NC}"
            exec ./"$SELECTED_SCRIPT"
        else
            echo -e "${RED}Invalid selection${NC}"
            exit 1
        fi
    fi
fi

# Main menu
while true; do
    echo ""
    echo "Main Menu:"
    echo "1. Build custom IPSW"
    echo "2. Flash device (generates boot scripts)"
    echo "3. Boot device (normal)"
    echo "4. Boot device (rootless jailbreak)"
    echo "5. Boot device (rootful jailbreak)"
    echo "6. Get PTE block"
    echo "0. Exit"
    echo ""
    read -p "Select option: " choice
    
    case $choice in
        1)
            echo ""
            echo -e "${GREEN}Building custom IPSW...${NC}"
            chmod +x tools/build.sh
            ./tools/build.sh
            ;;
        2)
            echo ""
            echo -e "${YELLOW}Warning: This will erase all device data!${NC}"
            read -p "Continue? (yes/no): " confirm
            if [[ "$confirm" == "yes" ]]; then
                chmod +x tools/flash.sh
                ./tools/flash.sh
            else
                echo "Cancelled."
            fi
            ;;
        3)
            echo ""
            echo -e "${GREEN}Booting device (normal mode)...${NC}"
            chmod +x tools/boot-normal.sh
            ./tools/boot-normal.sh
            ;;
        4)
            echo ""
            echo -e "${GREEN}Booting device (rootless jailbreak)...${NC}"
            chmod +x tools/boot-rootless.sh
            ./tools/boot-rootless.sh
            ;;
        5)
            echo ""
            echo -e "${GREEN}Booting device (rootful jailbreak)...${NC}"
            chmod +x tools/boot-rootful.sh
            ./tools/boot-rootful.sh
            ;;
        6)
            echo ""
            echo -e "${GREEN}Getting PTE block...${NC}"
            chmod +x tools/get-pteblock.sh
            ./tools/get-pteblock.sh
            ;;
        0)
            echo "Goodbye!"
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid option${NC}"
            ;;
    esac
    
    echo ""
    read -p "Press Enter to continue..."
done
