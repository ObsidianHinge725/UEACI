#!/usr/bin/env bash

# Logo generated using https://patorjk.com/software/taag/
# shellcheck disable=SC2028
echo '
__/\\\________/\\\__/\\\\\\\\\\\\\\\_____/\\\\\\\\\___________/\\\\\\\\\__/\\\\\\\\\\\_        
 _\/\\\_______\/\\\_\/\\\///////////____/\\\\\\\\\\\\\______/\\\////////__\/////\\\///__       
  _\/\\\_______\/\\\_\/\\\______________/\\\/////////\\\___/\\\/_______________\/\\\_____      
   _\/\\\_______\/\\\_\/\\\\\\\\\\\_____\/\\\_______\/\\\__/\\\_________________\/\\\_____     
    _\/\\\_______\/\\\_\/\\\///////______\/\\\\\\\\\\\\\\\_\/\\\_________________\/\\\_____    
     _\/\\\_______\/\\\_\/\\\_____________\/\\\/////////\\\_\//\\\________________\/\\\_____   
      _\//\\\______/\\\__\/\\\_____________\/\\\_______\/\\\__\///\\\______________\/\\\_____  
       __\///\\\\\\\\\/___\/\\\\\\\\\\\\\\\_\/\\\_______\/\\\____\////\\\\\\\\\__/\\\\\\\\\\\_ 
        ____\/////////_____\///////////////__\///________\///________\/////////__\///////////__
'
read -r -p "ℹ️ This script installs Exact Audio Copy to your PC, proceed?[Y/n]: " response
    if [[ "$response" =~ [Nn]|[Nn][Oo] ]]; then 
        echo "Exiting..."
        exit
    fi
# Detect privilege elevation command
# Reverse order for preference  <---
sucandidates=(pkexec sudo doas)
for candidate in "${sucandidates[@]}"; do 
    which "$candidate" &> /dev/null && su=$candidate
done
# Check if the variable has been set
if [ -z ${su+x} ]; then 
    echo "❌️ Unable to detect privilege elevation command, exiting..."
    exit 1
fi

echo "Using $su for privilege elevation"
### Detect distro and select wine instalation method ###
function unsuported {
    echo "⚠️ $distro is not currently supported, if wine with 32 bit support and winetricks are installed the script may still work"
    echo "You may also try the experimental installation using flatpaks by setting USE_FLATPAK=1"
    read -r -p "Continue?[Y/n]: "
    if [[ "$response" =~ [Nn]|[Nn][Oo] ]]; then 
        echo "Exiting..."
        exit
    fi
}
if [[ -f /etc/os-release ]]; then
    distro=$(source /etc/os-release && echo "$NAME")
else
    distro="*Unknown*"
fi
echo "Detected distro: $distro"
case "$distro" in
    "Ubuntu"  | "Linux Mint" | "Debian GNU/Linux" | "MX Linux")
        if [[ $USE_FLATPAK == 1 ]]; then echo
            if which flatpak &> /dev/null; then
                $su apt-get install flatpak
            fi
        else
            $su dpkg --add-architecture i386
            echo "ℹ️ The contrib repository is necesary to install winetricks, if you use alternative repositories that already offer it you may skip this step."
            read -r -p "Add contrib repository to /etc/apt/sources.list?[Y/n]: " 
            if ! [[ "$response" =~ [Nn]|[Nn][Oo] ]]; then 
                [ "$(grep -c 'contrib' /etc/apt/sources.list)" -gt 2 ] || sudo sed -i 's/main/main contrib/gm' /etc/apt/sources.list
            fi
            $su apt-get update
            $su apt-get -y install wine wine32:i386 libwine:i386 winetricks
        fi
        ;;
    "Fedora Linux")
        if [[ $USE_FLATPAK == 1 ]]; then echo
            if which flatpak &> /dev/null; then
                $su dnf install flatpak
            fi
        else
        $su dnf install -y wine wine32 winetricks
        fi
        ;;
    "CentOS"*  | "Red Hat"*)
    # Drive management in wine fails with the flatpak workaround
        unsuported
        ;;
    "Arch Linux" | "Manjaro Linux")
        echo "⚠️ $distro is known to ship by default a version of wine that won't work."
        USE_FLATPAK=${USE_FLATPAK:-1}
        if [[ $USE_FLATPAK == 1 && $(which flatpak &> /dev/null) ]]; then
            echo "ℹ️ Installing flatpak for the USE_FLATPAK workaround"
            $su pacman -S flatpak
        fi
        ;;
    "openSUSE")
        echo "⚠️ $distro is known to ship by default a version of wine that won't work."
        USE_FLATPAK=${USE_FLATPAK:-1}
        ;;
    *)
        unsuported
        ;;
esac
USE_FLATPAK=${USE_FLATPAK:-0}
if [[ $USE_FLATPAK == 1 ]]; then
    echo "ℹ️ Using the org.winehq.Wine flatpak as a workaround, ⚠️ This is currently IN BETA"
    if [[ "$(uname -m)" != "x86_64" ]]; then
        echo "❌️ This machine is using the $(uname -m) architecture, this is currently not compatible with the org.winehq.Wine flatpak, exiting..."
        exit 1
    fi
    $su flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install org.winehq.Wine/x86_64/stable-25.08
    wine="flatpak run org.winehq.Wine/x86_64/stable-25.08"
    winetricks="flatpak run --command=winetricks org.winehq.Wine/x86_64/stable-25.08"
else
    wine=wine
    winetricks=winetricks
fi

### Mount optical drives ###
shopt -s nullglob
drives=(/dev/sr*)
shopt -u nullglob
# Check if there are any drives
if [[ ${drives[0]} == "" ]]; then
    echo "❌️ No drives detected! Exiting..."
    exit 1
fi
echo "ℹ️ Detected the following drives:"
for drive in "${drives[@]}"; do
    echo "- $drive"
done
mountpoint=/media/cdrom
read -r -p "Mounting drives under $mountpoint# (# will be replaced by drive number), is this ok?[Y/n]: " response
if [[ "$response" =~ [Nn]|[Nn][Oo] ]]; then 
    echo "Please input the path you wish to use, the drive number will be appended" 
    echo "and the directory created if it doesn't already exist."
    read -r -p "path: " mountpoint
fi
echo "ℹ️ Adding entries to /etc/fstab"
for drive in "${drives[@]}"; do
    i=$(echo "$drive" | grep -Eo '[0-9+$]')
    mounts[i]="$mountpoint$i"
    $su mkdir -p "${mounts[i]}"
    entry="$drive ${mounts[i]} auto ro,user,noauto,unhide 0 0"
    if ! grep -q "$entry" /etc/fstab; then
        echo "$entry" | $su tee -a /etc/fstab
    fi
done
# Mount what is in the fstab
mount -a
# Add user the disk drive access group
# Assuming that all /dev/sr# are owned by the same group
$su usermod -aG "$(stat -c "%G" "${drives[0]}")" "$USER"

# WINE
# Prefix
echo "ℹ️ Starting wine configuration..."
[ "$DEBUG" == 1 ] || export WINEDEBUG=-all
export WINEARCH=win32
export WINEPREFIX="${XDG_DATA_HOME:-$HOME/.local/share}/EAC/prefix"
read -r -p "ℹ️ Creating exclusive wine prefix for EAC at $WINEPREFIX, is this ok?[Y/n]: " response
if [[ "$response" =~ [Nn]|[Nn][Oo] ]]; then 
    echo "Please input the path you wish to use," 
    echo "the directory will be created if it doesn't already exist."
    read -r -p "path: " WINEPREFIX
fi
if ! mkdir -p "$WINEPREFIX"; then
    echo "❌️ Failed to create prefix, exiting..."
    exit 1 
fi
if [[ $USE_FLATPAK == 1 ]]; then
    # TODO: Find out what access is actually needed
    $su flatpak override org.winehq.Wine --filesystem=host --env=WINEPREFIX="$WINEPREFIX" --env=WINEARCH="$WINEARCH"
    # Create eac.desktop since the one created by wine won't work
    mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/applications/wine/Exact Audio Copy"
    cat << EOF > "${XDG_DATA_HOME:-$HOME/.local/share}/applications/wine/Exact Audio Copy/eac.desktop"
[Desktop Entry]
Name=Exact Audio Copy
Exec=env WINEPREFIX="$WINEPREFIX" flatpak run org.winehq.Wine/x86_64/stable-25.08 C:\\\\ProgramData\\\\Microsoft\\\\Windows\\\\Start\\ Menu\\\\Programs\\\\Exact\\ Audio\\ Copy\\\\Exact\\ Audio\\ Copy.lnk
Type=Application
StartupNotify=true
Path=$WINEPREFIX/drive_c/Program Files (x86)/Exact Audio Copy/Microsoft.VC80.CRT
Icon=14A2_EAC.0
StartupWMClass=eac.exe

EOF
fi
# Initialize the prefix:
$wine nonexistent.exe &> /dev/null
# Configure wine
$winetricks win7
# TODO: Automate drive configuration
echo "ℹ️ Please add the following mappings in the \"Drives\" tab:"
driveletters=({D..X})
i=0
for mapping in "${mounts[@]}"; do
    echo "${driveletters[i]}: -> $mapping"
    ((i++))
done
$wine winecfg
# Install dependencies
$winetricks dotnet20 || failed=true
$winetricks dotnet40 || failed=true
$winetricks vcrun2008 || failed=true
if $failed; then
    # Don't exit on failure since it may output a non-zero status on a successful install
    echo "⚠️ One or more of the dependencies may have failed to install correctly"
fi
# Install EAC
VERSION=1.8
CHECKSUM=24A110BA57928084283A944C7709FE06
installdir="$WINEPREFIX/drive_c/install"
mkdir -p "$installdir"
wget https://www.exactaudiocopy.de/eac-$VERSION.exe -O "$installdir"/eac.exe

echo "$CHECKSUM $installdir/eac.exe" | md5sum --check

$wine "$installdir/eac.exe"
echo "ℹ️ To launch EAC please use the .desktop file at: \"${XDG_DATA_HOME:-$HOME/.local/share}/applications/wine/Exact Audio Copy/eac.desktop\", your desktop environment should have also recognized it as an application"
echo 'Instalation finished! 🎉'
