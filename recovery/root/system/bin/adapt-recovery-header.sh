#!/system/bin/sh

encode_header() {
    release=${1%%.*}
    patch=$2
    year=${patch%%-*}
    month=${patch#*-}
    month=${month%%-*}

    case "$release:$year:$month" in
        16:*:*|17:*:*) ;;
        *) return 1 ;;
    esac
    case "$year$month" in
        *[!0-9]*|'') return 1 ;;
    esac
    [ "$year" -ge 2000 ] && [ "$year" -le 2127 ] || return 1
    [ "$month" -ge 1 ] && [ "$month" -le 12 ] || return 1

    value=$((release << 25 | (year - 2000) << 4 | month))
    printf "\\$(printf '%03o' $((value & 255)))"\
"\\$(printf '%03o' $(((value >> 8) & 255)))"\
"\\$(printf '%03o' $(((value >> 16) & 255)))"\
"\\$(printf '%03o' $(((value >> 24) & 255)))"
}

if [ "$1" = "--encode" ]; then
    encode_header "$2" "$3"
    exit $?
fi

partition=/dev/block/bootdevice/by-name/recovery
desired=/tmp/recovery-header.desired
current=/tmp/recovery-header.current

resume_keymaster() {
    setprop keymaster_ver 3.0
}

fail() {
    log -p e -t recovery-header "$1"
    rm -f "$desired" "$current"
    resume_keymaster
    exit 1
}

[ -b "$partition" ] || fail "Recovery partition is unavailable"
[ "$(dd if="$partition" bs=1 count=8 2>/dev/null)" = "ANDROID!" ] ||
    fail "Recovery boot magic is invalid"
[ "$(dd if="$partition" bs=1 skip=40 count=4 2>/dev/null | od -An -tx1 | tr -d ' \n')" = "00000000" ] ||
    fail "Recovery boot header is not version 0"

release=$(getprop ro.build.version.release)
patch=$(getprop ro.build.version.security_patch)
encode_header "$release" "$patch" > "$desired" ||
    fail "Unsupported installed ROM version: $release ($patch)"
dd if="$partition" of="$current" bs=1 skip=44 count=4 2>/dev/null ||
    fail "Cannot read the recovery OS version"

if cmp -s "$desired" "$current"; then
    rm -f "$desired" "$current"
    resume_keymaster
    exit 0
fi

log -p i -t recovery-header "Adapting recovery for Android $release ($patch)"
dd if="$desired" of="$partition" bs=1 seek=44 count=4 conv=notrunc 2>/dev/null ||
    fail "Cannot update the recovery OS version"
sync
dd if="$partition" of="$current" bs=1 skip=44 count=4 2>/dev/null ||
    fail "Cannot verify the recovery OS version"
cmp -s "$desired" "$current" || fail "Recovery OS version verification failed"
rm -f "$desired" "$current"
setprop sys.powerctl reboot,recovery
