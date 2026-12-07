#!/bin/sh
# YALNIZ Debug: derlenmiş Info.plist'e ATS yerel ağ istisnası ekler
# (NSAllowsLocalNetworking → http://127.0.0.1, *.local, yerel IP). Release/Profile'a
# hiçbir şey eklenmez; kaynak Runner/Info.plist değişmez.
# Xcode "Debug local http (ATS)" derleme aşaması çağırır (Runner hedefi, Thin Binary'den sonra).
#
# Not: Supabase istemcisi dart:io soketleriyle bağlanır, ATS'ye tabi değildir; bu istisna
# sistem ağ katmanını (URLSession, WKWebView, AVPlayer) kullanan eklentiler için önlemdir.
set -eu
[ "${CONFIGURATION:-}" = "Debug" ] || exit 0
PLIST="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
PB=/usr/libexec/PlistBuddy
"$PB" -c "Print :NSAppTransportSecurity" "$PLIST" >/dev/null 2>&1 || "$PB" -c "Add :NSAppTransportSecurity dict" "$PLIST"
"$PB" -c "Delete :NSAppTransportSecurity:NSAllowsLocalNetworking" "$PLIST" >/dev/null 2>&1 || true
"$PB" -c "Add :NSAppTransportSecurity:NSAllowsLocalNetworking bool true" "$PLIST"
echo "debug_local_http: NSAllowsLocalNetworking eklendi ($PLIST)"
