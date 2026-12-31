#!/usr/bin/env bash
# Sets the macOS project up to be signed ad hoc. The Release workflow builds
# that way, and CI does the same to build what it will.
#
# The project signs with the author's development certificate. There is none on
# a runner (and no paid Apple account), so every target is signed ad hoc
# instead: no team, the "-" identity.
#
# It edits the project and the release entitlements in place, so it is for a
# checkout that is thrown away. Run it from the repository root, on macOS:
#
#     tool/release/sign_macos_ad_hoc.sh
set -euo pipefail

# The hardened runtime goes too. Xcode adds the flag to every signature, and
# a current macOS then enforces library validation: every library the process
# loads must carry the process's team ID. An ad hoc bundle has no team ID, so
# dyld refuses the app's own frameworks ("mapping process and mapped file
# (non-platform) have different Team IDs") and the app dies at launch. The
# runtime only matters for Developer ID and store builds; re-enable it when
# those arrive.
sed -i '' \
  -e '/DEVELOPMENT_TEAM = /d' \
  -e '/DevelopmentTeam = /d' \
  -e 's/ProvisioningStyle = Automatic;/ProvisioningStyle = Manual;/' \
  -e 's/CODE_SIGN_IDENTITY = "Apple Development";/CODE_SIGN_IDENTITY = "-";/' \
  -e 's/CODE_SIGN_STYLE = Automatic;/CODE_SIGN_STYLE = Manual;/' \
  -e 's/ENABLE_HARDENED_RUNTIME = YES;/ENABLE_HARDENED_RUNTIME = NO;/' \
  macos/Runner.xcodeproj/project.pbxproj
# An ad hoc signature can't carry restricted entitlements: macOS
# refuses to launch the app ("can't be opened"). Drop the keychain
# group (the app falls back to the login keychain) and stop Xcode
# adding get-task-allow.
/usr/libexec/PlistBuddy -c 'Delete :keychain-access-groups' \
  macos/Runner/Release.entitlements
sed -i '' \
  -e 's/CODE_SIGN_STYLE = Manual;/CODE_SIGN_STYLE = Manual; CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO;/' \
  macos/Runner.xcodeproj/project.pbxproj
if grep -q 'Apple Development\|DEVELOPMENT_TEAM\|DevelopmentTeam' macos/Runner.xcodeproj/project.pbxproj; then
  echo "::error::The Xcode project still names a signing team."
  exit 1
fi
if grep -q 'ENABLE_HARDENED_RUNTIME = YES' macos/Runner.xcodeproj/project.pbxproj; then
  echo "::error::The Xcode project still enables the hardened runtime."
  exit 1
fi
