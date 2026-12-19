#!/bin/sh
# build-packages.sh — Build tar.gz, deb, rpm, AppImage for Dynamic Island
# Usage: ./scripts/build-packages.sh [outdir]
set -eu

SRC_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-/tmp/opencode/pkg-out}"

APP_HTML="$SRC_DIR/index.html"
APP_TODO="$SRC_DIR/TODO.md"
VER="1.0.0"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

STAGE="/tmp/opencode/di-pkg"
APPDIR="/tmp/opencode/AppDir"
rm -rf "$STAGE" "$APPDIR"
mkdir -p "$STAGE"/{opt/dynamic-island,usr/bin,usr/share/applications,usr/share/icons/hicolor/scalable/apps,DEBIAN}
mkdir -p "$APPDIR"/{opt/dynamic-island,usr}

# --- copy app files ---
cp "$APP_HTML" "$STAGE/opt/dynamic-island/index.html"
cp "$APP_TODO" "$STAGE/opt/dynamic-island/TODO.md"
cp "$APP_HTML" "$APPDIR/opt/dynamic-island/index.html"
cp "$APP_TODO" "$APPDIR/opt/dynamic-island/TODO.md"

# --- launcher script ---
cat > "$STAGE/usr/bin/dynamic-island" <<'EOF'
#!/bin/sh
APP_HTML="/opt/dynamic-island/index.html"
if [ -n "$BROWSER" ]; then exec "$BROWSER" "$APP_HTML"; fi
if command -v xdg-open >/dev/null 2>&1; then exec xdg-open "$APP_HTML"; fi
if command -v google-chrome >/dev/null 2>&1; then exec google-chrome "$APP_HTML"; fi
if command -v chromium >/dev/null 2>&1; then exec chromium "$APP_HTML"; fi
if command -v firefox >/dev/null 2>&1; then exec firefox "$APP_HTML"; fi
echo "No supported browser found. Open $APP_HTML manually." >&2
exit 1
EOF
chmod +x "$STAGE/usr/bin/dynamic-island"
cp "$STAGE/usr/bin/dynamic-island" "$APPDIR/AppRun"
chmod +x "$APPDIR/AppRun"

# --- desktop entry ---
cat > "$STAGE/usr/share/applications/dynamic-island.desktop" <<'EOF'
[Desktop Entry]
Name=Dynamic Island
GenericName=System Status Island
Comment=Apple-inspired Dynamic Island interface
Exec=dynamic-island
Icon=dynamic-island
Type=Application
Categories=Utility;System;
StartupNotify=true
EOF
cp "$STAGE/usr/share/applications/dynamic-island.desktop" "$APPDIR/dynamic-island.desktop"

# --- icon ---
cat > "$STAGE/usr/share/icons/hicolor/scalable/apps/dynamic-island.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect x="6" y="20" width="52" height="24" rx="12" fill="#0a0a0a" stroke="#2a2a2a" stroke-width="1.5"/>
  <path d="M6 20h52v24H6z" fill="none" stroke="rgba(255,255,255,0.12)" stroke-width="1" rx="12"/>
  <circle cx="14" cy="32" r="3" fill="#10b981"/>
  <circle cx="50" cy="32" r="2.5" fill="#4f46e5"/>
</svg>
EOF
cp "$STAGE/usr/share/icons/hicolor/scalable/apps/dynamic-island.svg" "$APPDIR/dynamic-island.svg"

# --- debian control ---
cat > "$STAGE/DEBIAN/control" <<'EOF'
Package: dynamic-island
Version: 1.0.0
Section: utils
Priority: optional
Architecture: amd64
Maintainer: Dynamic Island <dynamic-island@example.com>
Description: Apple-inspired Dynamic Island interface
 A premium, glassmorphism Dynamic Island at the top center of the screen
 with spring-based morphing animations. Includes music playback, battery,
 timer, incoming call, volume/brightness, AirDrop, notifications and
 live status.
Homepage: https://example.com/dynamic-island
EOF
chmod 755 "$STAGE/DEBIAN"

echo "== staging done =="

# ============================
# 1. tar.gz
# ============================
echo "== building tar.gz =="
tar czf "$OUT_DIR/dynamic-island-$VER.tar.gz" -C /tmp/opencode di-pkg --transform "s,^di-pkg,dynamic-island-$VER,"

# ============================
# 2. deb
# ============================
echo "== building deb =="
dpkg-deb --root-owner-group -b "$STAGE" "$OUT_DIR/dynamic-island_${VER}_amd64.deb"

# ============================
# 3. rpm
# ============================
echo "== building rpm =="
RPMBUILD="/tmp/opencode/rpmbuild"
rm -rf "$RPMBUILD"
mkdir -p "$RPMBUILD"/{BUILD,RPMS,SRPMS,SPECS,SOURCES}
cp "$OUT_DIR/dynamic-island-$VER.tar.gz" "$RPMBUILD/SOURCES/"
cat > "$RPMBUILD/SPECS/dynamic-island.spec" <<'SPECEOF'
Name:           dynamic-island
Version:        1.0.0
Release:        1%{?dist}
Summary:        Apple-inspired Dynamic Island interface
License:        MIT
URL:            https://example.com/dynamic-island
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch
%description
A premium, glassmorphism Dynamic Island interface.
%prep
%setup -q
%build
%install
mkdir -p %{buildroot}/opt/%{name}
mkdir -p %{buildroot}/usr/bin
mkdir -p %{buildroot}/usr/share/applications
mkdir -p %{buildroot}/usr/share/icons/hicolor/scalable/apps
install -m 0644 opt/dynamic-island/index.html %{buildroot}/opt/%{name}/index.html
install -m 0644 opt/dynamic-island/TODO.md %{buildroot}/opt/%{name}/TODO.md
install -m 0755 usr/bin/dynamic-island %{buildroot}/usr/bin/dynamic-island
install -m 0644 usr/share/applications/dynamic-island.desktop %{buildroot}/usr/share/applications/
install -m 0644 usr/share/icons/hicolor/scalable/apps/dynamic-island.svg %{buildroot}/usr/share/icons/hicolor/scalable/apps/
%files
%defattr(-,root,root,-)
/opt/%{name}/index.html
/opt/%{name}/TODO.md
/usr/bin/dynamic-island
/usr/share/applications/dynamic-island.desktop
/usr/share/icons/hicolor/scalable/apps/dynamic-island.svg
SPECEOF
rpmbuild --define "_topdir $RPMBUILD" -bb "$RPMBUILD/SPECS/dynamic-island.spec"
cp "$RPMBUILD"/RPMS/noarch/*.rpm "$OUT_DIR/dynamic-island-${VER}-1.fc45.noarch.rpm"

# ============================
# 4. AppImage
# ============================
echo "== building appimage =="
AI_TOOL="/tmp/opencode/appimagetool-x86_64.AppImage"
if [ ! -x "$AI_TOOL" ]; then
  echo "Downloading appimagetool..."
  wget -q https://github.com/AppImage/AppImageKit/releases/download/12/appimagetool-x86_64.AppImage -O "$AI_TOOL"
  chmod +x "$AI_TOOL"
fi
ARCH=x86_64 "$AI_TOOL" "$APPDIR" "$OUT_DIR/dynamic-island-${VER}-x86_64.AppImage"

echo "== done =="
ls -lh "$OUT_DIR"
