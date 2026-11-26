#!/usr/bin/env bash
#
# macOS preferences for a new Mac. Run once, no sudo needed.
#
# Only settings with no System Settings UI, outside the UI range, or tedious
# to repeat by hand. Values (and types) verified on macOS 26.7: running this
# on an already-configured Mac must change nothing.

set -euo pipefail

###############################################################################
# Keyboard                                                                    #
###############################################################################

# Fast key repeat, below the minimum System Settings allows
defaults write NSGlobalDomain KeyRepeat -int 1
defaults write NSGlobalDomain InitialKeyRepeat -int 10

# Repeat keys instead of showing the accent popup (needed for vim motions)
defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false

# No automatic text substitutions: they break code and commands
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false

# Tab moves focus through all controls in dialogs
defaults write NSGlobalDomain AppleKeyboardUIMode -int 2

###############################################################################
# Finder                                                                      #
###############################################################################

# Show hidden files and every extension
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write NSGlobalDomain AppleShowAllExtensions -bool true

# Path bar, status bar and full POSIX path in the window title
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
defaults write com.apple.finder _FXShowPosixPathInTitle -bool true

# Folders first; search the current folder; list view
defaults write com.apple.finder _FXSortFoldersFirst -bool true
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

# New windows open in the home folder
defaults write com.apple.finder NewWindowTarget -string "PfDe"
defaults write com.apple.finder NewWindowTargetPath -string "file://${HOME}/"

# No confirmation prompts for extension changes or emptying the Trash
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false
defaults write com.apple.finder WarnOnEmptyTrash -bool false

# Allow quitting Finder with ⌘Q
defaults write com.apple.finder QuitMenuItem -bool true

# No .DS_Store files on network or USB volumes
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true

# Show ~/Library
chflags nohidden ~/Library

###############################################################################
# Dock, Mission Control and hot corners                                       #
###############################################################################

defaults write com.apple.dock orientation -string "left"
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock tilesize -float 38
defaults write com.apple.dock minimize-to-application -bool true
defaults write com.apple.dock mineffect -string "scale"
defaults write com.apple.dock launchanim -bool false

# Group windows by app in Mission Control (required by AeroSpace)
defaults write com.apple.dock expose-group-apps -bool true

# Hot corners, all behind ⌘ (modifier 1048576) to avoid accidental triggers:
#
#   ┌──────────────┬──────────────┐
#   │ desktop      │ desktop      │
#   │              │              │
#   │ screen saver │ display sleep│
#   └──────────────┴──────────────┘
readonly CMD_MODIFIER=1048576
readonly CORNER_DESKTOP=4
readonly CORNER_SCREEN_SAVER=5
readonly CORNER_DISPLAY_SLEEP=10
defaults write com.apple.dock wvous-tl-corner -int "${CORNER_DESKTOP}"
defaults write com.apple.dock wvous-tl-modifier -int "${CMD_MODIFIER}"
defaults write com.apple.dock wvous-tr-corner -int "${CORNER_DESKTOP}"
defaults write com.apple.dock wvous-tr-modifier -int "${CMD_MODIFIER}"
defaults write com.apple.dock wvous-bl-corner -int "${CORNER_SCREEN_SAVER}"
defaults write com.apple.dock wvous-bl-modifier -int "${CMD_MODIFIER}"
defaults write com.apple.dock wvous-br-corner -int "${CORNER_DISPLAY_SLEEP}"
defaults write com.apple.dock wvous-br-modifier -int "${CMD_MODIFIER}"

###############################################################################
# Global and apps                                                             #
###############################################################################

# Expanded save and print dialogs
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode2 -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint -bool true
defaults write NSGlobalDomain PMPrintingExpandedStateForPrint2 -bool true

# Save new documents to disk, not iCloud
defaults write NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false

# Chrome: no back/forward on horizontal trackpad or mouse swipe
defaults write com.google.Chrome AppleEnableSwipeNavigateWithScrolls -bool false
defaults write com.google.Chrome AppleEnableMouseSwipeNavigateWithScrolls -bool false

# Don't open Photos when a device is plugged in
defaults -currentHost write com.apple.ImageCapture disableHotPlug -bool true

###############################################################################
# Screensaver                                                                 #
###############################################################################

# Start the screensaver after 5 minutes, before the 10-minute display sleep.
# The saver itself is picked in System Settings (stored in a binary plist).
readonly SCREENSAVER_IDLE_SECONDS=300
defaults -currentHost write com.apple.screensaver idleTime -int "${SCREENSAVER_IDLE_SECONDS}"

# Show the clock on the screensaver
defaults -currentHost write com.apple.screensaver showClock -bool true

killall Dock Finder SystemUIServer &>/dev/null || true
echo "macOS defaults applied. Some changes need a logout to take effect."
