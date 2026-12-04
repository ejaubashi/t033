#!/usr/bin/env bash
set -euo pipefail

if [[ $(uname -sm) != 'Linux x86_64' ]]; then
    echo 'This bootstrap targets the Debian x86_64 Cloud machine. Use Xcode on macOS.' >&2
    exit 1
fi

toolchains_dir=${LAYER_TOOLCHAINS_DIR:-/workspace/toolchains}
swift_release=swift-6.2.1-RELEASE-ubuntu24.04
swift_url=https://download.swift.org/swift-6.2.1-release/ubuntu2404/swift-6.2.1-RELEASE/$swift_release.tar.gz
keys_commit=4b320b160ee2267452b7b3629cf3c3bbc021417d
expected_fingerprint=52BB7E3DE28A71BE22EC05FFEF80A866B47A981F
mkdir -p "$toolchains_dir/gnupg"
chmod 700 "$toolchains_dir/gnupg"

if [[ ! -x "$toolchains_dir/$swift_release/usr/bin/swift" || ! -f "$toolchains_dir/$swift_release/.layer-verified" ]]; then
    curl -fsSL --retry 2 --max-time 60 \
        "https://raw.githubusercontent.com/swiftlang/swift-org-website/$keys_commit/keys/release-key-swift-6.x.asc" \
        -o "$toolchains_dir/swift-release-key.asc"
    signing_fingerprint=$(gpg --homedir "$toolchains_dir/gnupg" --batch --with-colons \
        --show-keys "$toolchains_dir/swift-release-key.asc" | awk -F: '$1 == "fpr" { print $10; exit }')
    [[ "$signing_fingerprint" == "$expected_fingerprint" ]]
    gpg --homedir "$toolchains_dir/gnupg" --batch --import "$toolchains_dir/swift-release-key.asc"
    if [[ ! -f "$toolchains_dir/swift-6.2.1.tar.gz" ]]; then
        curl -fsSL --retry 2 --max-time 900 "$swift_url" -o "$toolchains_dir/swift-6.2.1.tar.gz"
    fi
    curl -fsSL --retry 2 --max-time 60 "$swift_url.sig" -o "$toolchains_dir/swift-6.2.1.tar.gz.sig"
    gpg --homedir "$toolchains_dir/gnupg" --batch --verify \
        "$toolchains_dir/swift-6.2.1.tar.gz.sig" "$toolchains_dir/swift-6.2.1.tar.gz"
    tar -xzf "$toolchains_dir/swift-6.2.1.tar.gz" -C "$toolchains_dir"
    "$toolchains_dir/$swift_release/usr/bin/swift" --version
    printf '%s\n' "$expected_fingerprint" > "$toolchains_dir/$swift_release/.layer-verified"
fi

# Use Debian's signed package index in user-owned directories. System APT settings stay intact.
apt_root="$toolchains_dir/apt"
mkdir -p "$apt_root"/{lists/partial,cache/archives/partial,parts,sourceparts} "$toolchains_dir/sysroot"
touch "$apt_root/empty.conf"
cat > "$apt_root/sources.list" <<'EOF'
deb [signed-by=/usr/share/keyrings/debian-archive-keyring.gpg] https://deb.debian.org/debian trixie main
EOF
cat > "$apt_root/apt.conf" <<EOF
Dir::Etc::parts "$apt_root/parts";
Dir::Etc::main "$apt_root/empty.conf";
Dir::Etc::sourcelist "$apt_root/sources.list";
Dir::Etc::sourceparts "$apt_root/sourceparts";
Dir::State::lists "$apt_root/lists";
Dir::Cache "$apt_root/cache";
EOF
APT_CONFIG="$apt_root/apt.conf" /usr/bin/apt-get update
download_dir=$(mktemp -d "$apt_root/download.XXXXXX")
trap 'rm -rf "$download_dir"' EXIT
(
    cd "$download_dir"
    APT_CONFIG="$apt_root/apt.conf" /usr/bin/apt-get download libsqlite3-dev libsqlite3-0
    for package in ./*.deb; do dpkg-deb -x "$package" "$toolchains_dir/sysroot"; done
)
echo 'Swift and SQLite are prepared. Run Scripts/test.sh from the repository.'
