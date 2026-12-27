#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/flutter_coaching_management"
flutter doctor
flutter clean
flutter pub get
cd ios
pod install
cd ..
open -a Simulator || true
flutter devices
flutter run -d ios
